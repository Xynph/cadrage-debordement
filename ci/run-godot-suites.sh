#!/usr/bin/env bash
# Lance des suites natives Godot avec le SDK obligatoire.
# Usage : bash ci/run-godot-suites.sh <fichier-liste-des-suites> [titre]
#   - CD_GODOT_EXECUTABLE ou CD_GODOT_EXE : exécutable Godot 4.7.2 (les deux sont
#     renseignés pour chaque suite par ci/godot-env.cjs, préchargé via NODE_OPTIONS) ;
#   - une suite qui se saute faute de moteur (« SDK Godot requis », etc.) ÉCHOUE ;
#   - à lancer sous un serveur X virtuel pour les rendus fenêtrés, par exemple :
#     xvfb-run -a -s "-screen 0 1920x1080x24" bash ci/run-godot-suites.sh liste.txt
# Sortie : une ligne PASS/ECHEC par suite, CD_CPU_PROFILE (poids des shards), et un
# tableau Markdown dans $GITHUB_STEP_SUMMARY (ou sur la sortie standard hors CI).
# Places (CD_GODOT_PARALLEL, défaut 1 = la série d'avant ; 2 dans les jobs « Godot i/10 », ci/ci-jobs.cjs GODOT_PARALLEL) :
#   - les suites démarrent dans l'ordre de la liste (poids décroissant) ; une suite qui ne peut pas démarrer laisse passer
#     la suivante ;
#   - les suites de GODOT_EXCLUSIVES (ci/ci-jobs.cjs) tournent seules ;
#   - budget mémoire : somme des réservations (ci/shard-tests.cjs godotMemoryOf) ≤ budget_mb de ci/suite-weights.json ;
#   - à deux places et plus, chaque suite reçoit son propre XDG_DATA_HOME (dossier user:// de Godot : profil par défaut,
#     préférences, journaux) et LP_NUM_THREADS=2 (fils de rendu llvmpipe) ;
#   - journal de chaque suite affiché d'un bloc (::group::/::endgroup::, verrou flock) à sa fin ; résumé dans l'ordre de la liste.
#   Les délais par suite sont les mêmes quel que soit le nombre de places.
set -uo pipefail
list="${1:?Usage : ci/run-godot-suites.sh <liste> [titre]}"
title="${2:-Suites Godot}"
parallel="${CD_GODOT_PARALLEL:-1}"
[[ "$parallel" =~ ^[1-4]$ ]] || { echo "CD_GODOT_PARALLEL invalide : $parallel (1 à 4)" >&2; exit 2; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
# Mode Monde uniquement : les suites à ancien mode de carrière (CD_MODES_HERITES) ne tournent jamais.
# Sortie dans un fichier : « < <(…) » perdrait le code du filtre, et un filtre en panne passerait pour « toutes exclues ».
kept="$(mktemp)"
node "$root/ci/legacy-modes.cjs" filter "$list" > "$kept" ||
  { rm -f "$kept"; echo "Filtre des anciens modes en échec sur $list : aucune suite exécutée." >&2; exit 1; }
mapfile -t suites < "$kept"
rm -f "$kept"
if [[ "${#suites[@]}" -eq 0 ]]; then
  [[ -s "$list" ]] || { echo "Aucune suite dans $list" >&2; exit 1; }
  echo "Toutes les suites de $list sont exclues (ancien mode de carrière) : rien à exécuter." >&2
  exit 0
fi
export CD_GODOT_REQUIRED=1
# Aucun export de CD_MODES_HERITES : les suites tournent en mode Monde ; celles qui portent le drapeau sont exclues.
unset CD_MODES_HERITES
export NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--require=$root/ci/godot-env.cjs"
node "$root/ci/godot-env.cjs" --check || exit 1
source "$root/ci/suite-tmp.sh"
work="$(mktemp -d)"
mkdir -p "$work/logs" "$work/running" "$work/rows" "$work/status"
# Nettoyage en toutes circonstances (fin normale, échec, SIGINT/SIGTERM) : les dossiers temporaires des suites sont sous
# $work ; CD_KEEP_TMP=1 conserve les dossiers.
cleanup() { [[ "${CD_KEEP_TMP:-0}" == 1 ]] || rm -rf "$work"; }
trap cleanup EXIT
# Interruption : les suites en cours (pid de leur « timeout », qui relaie le signal à node) sont arrêtées, puis le
# lanceur sort (le trap EXIT nettoie).
interrupted() {
  local f
  for f in "$work"/running/*.pid; do [[ -e "$f" ]] && kill -TERM "$(cat "$f")" 2>/dev/null; done
  exit "$1"
}
trap 'interrupted 130' INT
trap 'interrupted 143' TERM
summary="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
# Motifs des sauts « faute de moteur » écrits par les suites (node:test TAP ou console).
engine_skip='SDK Godot (requis|absent)|Godot SDK required|SKIP [^ ]+ : SDK absent|SDK et worker knowledge requis|Set CD_GODOT_EXECUTABLE|NON EXÉCUTÉ \(CD_GODOT'
# Suites de rendu volontairement longues (parcours complets en rendu logiciel llvmpipe) : plafond relevé
# au cas par cas, jamais pour l'ensemble. Les assertions elles-mêmes ne changent pas.
# (Les plafonds et suites informatives ci-dessous des suites exclues — CD_MODES_HERITES — sont conservés pour leur retour.)
declare -A suite_limits=(
  # Semaine de doublon : la carrière de test avance jusqu’au retour des internationaux (≈ 6 min sur PC) avant Godot.
  [tests/godot-doublon-ecran.cjs]=1200
  # Mesure du chrono des arrêts (à la demande en ligne seulement, sautée en CI) : ≈ 15 min sur runner.
  [tests/mesure-chrono-arrets.cjs]=2100
  # Remesure 1 200 matchs (large, bonus défensif à la 72e) : estimée 25 à 40 min sur runner.
  [tests/mesure-chrono-1200.cjs]=4200
  # Fins de match à la 72e (−8, −6, −4), 1 200 rejeux par consigne : estimées 15 à 25 min.
  [tests/mesure-bonus-1200.cjs]=3600
  [tests/match-rating-curve.cjs]=600
  [tests/godot-art-direction.cjs]=600
  [tests/godot-match-temps-forts.cjs]=900
  # Annonces synchronisées avec le terrain 2D : carrière Monde côté Node puis une mi-temps de vrai match ;
  # 192 s sur le PC de Léo chargé (07/12), marge pour un runner lent.
  [tests/godot-match-annonces-synchro.cjs]=600
  # Écran 2D du direct : carrière Monde côté Node jusqu au jour du match, puis le match en rendu logiciel (minute 12, 3 tailles dont 1280 × 720, 7 fenêtres).
  [tests/godot-planche-direct-2d.cjs]=1200
  # Multiplex B plein écran : même préparation que la planche du direct 2D, puis 3 tailles et vrais clics.
  [tests/godot-multiplex-b.cjs]=1200
  # Carte joueur au survol dans le direct : même préparation (carrière Monde jusqu au jour du match) puis match en rendu logiciel, 2 tailles ; dépassait 300 s sur runner.
  [tests/godot-planche-carte-joueur.cjs]=1200
  # Évolution par période et parts du direct : même préparation (carrière Monde jusqu au jour du match) ; dépassait 300 s sur runner (22/11).
  [tests/godot-planche-direct-stat-periodes.cjs]=1200
  [tests/godot-planche-direct-tableau.cjs]=1200
  # Fenêtre d'un joueur en match (idée 32) : carrière Monde jusqu au jour du match, puis le match jusqu à la 50e à vitesse max.
  [tests/godot-menu-joueur-match.cjs]=1200
  # Conseils de Gabi en bulles (idée 35) : carrière Monde jusqu au jour du match, puis le match jusqu à un avis en 2e mi-temps.
  [tests/godot-conseil-adjoint.cjs]=1200
  # Barre du banc en direct (idée 34) : même préparation, puis le match jusqu à la 22e à vitesse max et la file du prochain arrêt.
  [tests/godot-cris-banc.cjs]=1200
  # Consignes en petite fenêtre (idée 33) : même préparation, match jusqu'à la 52e à vitesse max, 2 tailles.
  [tests/godot-consignes-match.cjs]=1200
  # Consignes en un clic (bouton « Express ») : un seul jour de match préparé, direct surtout en pause jusqu'à la mi-temps, puis une relance.
  [tests/godot-consignes-express.cjs]=1200
  # Statistiques détaillées en direct : un jour de match préparé, puis le direct jusqu'à la 36e à vitesse max, 3 tailles.
  [tests/godot-match-stats-direct.cjs]=1200
  # Trois carrières Monde préparées (la polémique seule : 154 s en local) : coupée à 300 s sur le runner (08/12).
  [tests/godot-imprevu-fenetre.cjs]=900
  # Un match en direct joué en entier (vagues, bulle, après-match) à deux tailles.
  [tests/godot-finisseurs.cjs]=1500
  # Barre de pause du match (Échap) : un jour de match préparé, puis le direct jusqu'à la 4e et les sept boutons, 3 tailles.
  [tests/godot-match-pause-barre.cjs]=1200
  [tests/godot-immersive08.cjs]=600
  # Tirage au sort : vraie carrière Monde jouée côté Node jusqu'au début de la saison 2 (≈ 6 à 7 min en local), puis Godot.
  [tests/godot-tirage-ceremonie.cjs]=1800
  # Rivalités : carrière Monde préparée côté Node puis 3 tailles et une carrière neuve ; ≈ 195 s en local (08/12/2026).
  [tests/godot-rivalites.cjs]=600
  # Grands moments : préparation Node (carrière Monde jusqu'au jour du match), puis le match ENTIER en rendu logiciel
  # (premier essai, sorties de mi-temps et de fin). Depuis le 24/11 (phases arrêtées #1199, arrêts de jeu #1216-#1219),
  # le moteur joue un autre match : 13 temps forts 3D au lieu de 9 (gestes et essais tenus en temps réel), minute du
  # moteur ~1,8 fois plus chère ; mesuré en local, match 207 s au lieu de 108 s, préparation 64 s au lieu de 45 s.
  # Runner : verts à 282, 293 et 295 s, 5 coupures à 300 s (23-26/11) ; ×1,6 sur un runner lent. Accord de Léo, 26/11.
  [tests/godot-match-grands-moments.cjs]=600
  # Continuer dans le vrai jeu (#1416) : le parcours réel joue 8 clubs jusqu'au premier match, ~2000 contrôles ; la suite passe de 33 s à 727-1004 s
  # en local (sans blocage : verte, 6 tests ; seule la limite par défaut de 300 s la coupait, 01/12). Limite ≈ 2 fois la mesure, assertions inchangées.
  [tests/godot-continuer.cjs]=2000
  # Panneaux de l'Effectif : une carrière Monde préparée jusqu'au jour de match (~60 s en local) puis le vrai jeu (~25 s).
  [tests/godot-panneaux-effectif.cjs]=600
  # Planificateur : carrière Monde créée côté Node (sans match), puis le vrai jeu (~30 s).
  [tests/godot-planificateur.cjs]=600
  [tests/godot-prets.cjs]=600
  # Avant-match « Dernière rencontre » : carrière Monde jusqu'au 1er match, match délégué, match suivant, 3 tailles.
  [tests/godot-avant-match-bilan.cjs]=900
  # Après-match « Bilan en chiffres » : carrière Monde jusqu'au 1er match, match délégué, vrais clics, 3 tailles.
  [tests/godot-apres-match-bilan.cjs]=900
  # Notes de match : préparation Node de la carrière Monde (~68 jours jusqu'au premier match, 3 matchs), puis Godot.
  # Mesuré sur runner le 13/11 (run 43474285948) : 311 s, suite verte ; plafond 600 s = marge d'environ deux fois.
  [tests/godot-notes-match.cjs]=600
  # Fiche club : préparation Node de la carrière Monde (3 journées) puis deux passages Godot (1080p, 720p).
  [tests/godot-fiche-club.cjs]=1200
  # Préparation Node de la carrière Monde (~46 jours) puis Godot : 126 à 221 s mesurés selon le runner.
  [tests/godot-reader-history.cjs]=600
  # Page d'une rencontre : carrière Monde préparée jusqu'au premier match joué, puis six affiches aux trois tailles.
  [tests/godot-rencontre.cjs]=900
  [tests/godot-analysis-club-graphics.cjs]=600
  # Préparation Node de la carrière Monde jusqu'au premier match (~60 jours simulés, sauvegarde de ~50 Mo) puis Godot : ~2 à 5 min.
  [tests/native-club-support-ui.cjs]=600
  # Délégation de la composition : carrière Monde hebdomadaire jouée côté Node jusqu'à l'alerte de fatigue (feuille gardée), puis le vrai jeu.
  [tests/godot-delegue-composition.cjs]=900
  # Case des prolongations au staff : modèle factice, aucune carrière ; quelques secondes.
  [tests/godot-prolongations-staff.cjs]=120
  # Même case dans le vrai jeu : carrière Monde côté Node (Toulouse), puis Godot avec le vrai moteur.
  [tests/godot-prolongations-staff-carriere.cjs]=900
  # Excédents réinvestis : carrière Monde côté Node (Toulouse, trois matchs), puis Godot (Club > Infrastructures, Finances).
  [tests/godot-investissements-excedents.cjs]=1200
  [tests/godot-sante-financiere.cjs]=1200
  # Budget de transferts : carrière Monde côté Node, puis Godot (Recrutement, Finances, offre hors budget).
  [tests/godot-budget-transferts.cjs]=1200
  # Vente de joueurs : carrière Monde côté Node (offres, accord en attente, courrier), puis Godot 1280×720 (Recrutement, offres, confirmation, fiche, Effectif).
  [tests/godot-vente-joueurs.cjs]=1200
  # Calendrier du recrutement : carrière Monde côté Node (pré-contrat signé, approche, courrier), puis Godot 1280×720 (Recrutement, marché entre clubs, pré-contrat, fiche, courrier).
  [tests/godot-calendrier-mutations.cjs]=1200
  # Dernier jour des transferts : carrière Monde côté Node menée au 30 juin, puis Godot (courrier, page, trois tailles, clôture).
  [tests/godot-dernier-jour-transferts.cjs]=1200
  # Bureau C2 : 17 000 contrôles aux trois tailles (~6 min sur un PC rapide, davantage sous xvfb).
  [tests/godot-bureau-c2.cjs]=1800
  [tests/godot-argent-proprietaire.cjs]=1200
  # Archives (08/12/2026) : deux saisons Monde closes côté Node (~2 min), import, puis Godot aux trois tailles.
  [tests/godot-archives.cjs]=900
  # Pelouse vide : verte à 288 s sur 300 (28/11), coupée à 300 s la nuit suivante ; ×1,6 comme les autres (accord du 26/11).
  [tests/godot-match-pelouse-vide.cjs]=480
  # A2R et président : carrière Monde côté Node (Toulouse, comptes simulés), puis Godot (deux courriers en Réception).
  [tests/godot-a2r-president.cjs]=900
  # Finitions critiques : carrière Monde (création, un match, jour de match suivant) côté Node puis un passage Godot ; ~4 min en local.
  [tests/godot-finitions.cjs]=900
  # Mesure de la jauge de vitesse : deux carrières Monde (~4 min chacune), informative.
  [tests/mesure-vitesse-jeu.cjs]=1200
  # Pont natif en carrière Monde (deux workers jumeaux, un match délégué, exports de ~20 Mo) puis le vrai pont Godot ;
  # 151 s mesurées sur le PC de Léo le 16/11/2026 (Windows, Godot 4.7.2).
  [tests/godot-engine.cjs]=600
  # Histoire du club : carrière Monde côté Node puis Godot à trois résolutions ; Records verts à 286 s sur 300 sur runner,
  # puis coupés à 300 s (08/12). Limite ≈ 2 à 3 fois la mesure, assertions inchangées.
  [tests/godot-club-records.cjs]=900
  [tests/godot-club-legendes.cjs]=900
  [tests/godot-club-devenus.cjs]=900
  [tests/godot-succes-page.cjs]=900
  # Phases finales : carrière Monde (8 semaines) côté Node puis le vrai écran sur 11 compétitions ; 108 s en local (07/12).
  # Joker médical et amicaux jouent aussi une carrière.
  [tests/godot-joker-medical.cjs]=900
  [tests/godot-amicaux-choix.cjs]=900
  [tests/godot-amicaux-direct.cjs]=1200
  # Sélection en direct (11/12/2026) : jour double côté Node (~70 s), puis deux passages Godot (direct, puis staff).
  [tests/godot-selection-direct.cjs]=1800
  [tests/godot-phases.cjs]=600
)
# Suites INFORMATIVES : exécutées et journalisées, mais un échec n'empêche pas le job (avertissement + ligne
# « informatif » dans le résumé). Une suite n'y reste que tant qu'elle est instable ; à retirer dès qu'elle est stabilisée.
# Aucune pour l'instant : native-club-support-ui, informative le 14/11 (rouge par intermittence), est stabilisée et
# bloquante comme les autres (causes : tests/native-club-support-ui.cjs, en tête de fichier de préparation
# tests/helpers/support-ui-prepare.cjs).
informative_suites=()
# Suite sans mesure : le résumé affiche l’estimation que le planificateur compte pour elle.
poids_defaut="$(node -p 'require(process.argv[1]).GODOT_DEFAULT_WEIGHT' "$root/ci/shard-tests.cjs" 2>/dev/null || echo —)"
# Colonne 2 : profil GitHub pour le délai. Colonne 3 : estimation de répartition du lot.
node -e '
  const profil = require(process.argv[1]).godot.weights;
  const { GODOT_WEIGHTS_SECONDS } = require(process.argv[2]);
  for (const [suite, estimation] of Object.entries(GODOT_WEIGHTS_SECONDS))
    console.log(suite + "\t" + Math.ceil(profil[suite] ?? 0) + "\t" + estimation);
' "$root/ci/suite-weights.json" "$root/ci/shard-tests.cjs" > "$work/poids-godot.tsv" 2>/dev/null || : > "$work/poids-godot.tsv"
# Une suite, du lancement à l'affichage. Lancée dans un sous-shell (variables propres à la suite) ; ses comptes vont dans
# $work/status/<rang> et sa ligne de résumé dans $work/rows/<rang> (résumé dans l'ordre de la liste).
run_one() {
  local idx="$1" test="$2" start limit poids poids_repartition log suite_tmp t0 t1 code verdict skips etat timer=()
  start=$SECONDS
  limit="${CD_GODOT_SUITE_LIMIT:-${suite_limits[$test]:-900}}s"
  IFS=$'\t' read -r poids poids_repartition < <(awk -F'\t' -v f="$test" '$1==f{print $2 "\t" $3; exit}' "$work/poids-godot.tsv")
  # Plancher : deux fois le poids mesuré (section godot de ci/suite-weights.json), comme run-shard-suites.sh (28/11) ;
  # match-pelouse-vide coupée à 300 s le 29/11 pour un poids de 332 s.
  if [[ -z "${CD_GODOT_SUITE_LIMIT:-}" ]]; then
    (( ${poids:-0} * 2 > ${limit%s} )) && limit="$(( poids * 2 ))s"
  fi
  log="$work/logs/$(basename "$test").log"
  suite_tmp="$(cd_suite_tmp_new "$work")"
  export TMPDIR="$suite_tmp"
  if (( parallel > 1 )); then
    # Deux suites à la fois : dossier user:// de Godot propre à chacune (profil par défaut, préférences, journaux), rendu
    # llvmpipe borné à deux fils. Une suite qui pose son propre XDG_DATA_HOME garde le sien.
    export XDG_DATA_HOME="$suite_tmp/xdg-data"
    mkdir -p "$XDG_DATA_HOME"
    export LP_NUM_THREADS="${LP_NUM_THREADS:-2}"
  fi
  cd_feuille_harnais "$test"
  t0="$(date +%s%N)"
  # À plusieurs places, la mesure porte « places=N » : la durée est gonflée par la voisine, ci/suite-weights.cjs l'écarte
  # (sinon le poids, donc la limite « 2 × poids », monterait sans décision). En série, ligne identique à avant.
  local places_champ=""
  (( parallel > 1 )) && places_champ=" places=$parallel"
  [[ -x /usr/bin/time ]] && timer=(/usr/bin/time -f "CD_CPU_PROFILE suite=$test$places_champ user_s=%U system_s=%S wall_s=%e cpu_pct=%P max_rss_kb=%M")
  timeout --signal=TERM --kill-after=10s "$limit" "${timer[@]}" node "$test" > "$log" 2>&1 &
  echo $! > "$work/running/$idx.pid"
  wait $!
  code=$?
  rm -f "$work/running/$idx.pid"
  if [[ ${#timer[@]} -eq 0 ]]; then
    t1="$(date +%s%N)"
    printf 'CD_CPU_PROFILE suite=%s%s wall_s=%d.%02d\n' "$test" "$places_champ" $(( (t1-t0)/1000000000 )) $(( (t1-t0)/10000000%100 )) >> "$log"
  fi
  cd_suite_tmp_drop "$suite_tmp"
  verdict=OK
  if [[ $code -ne 0 ]]; then
    verdict="ECHEC ($code)"
  elif grep -Eq "$engine_skip" "$log"; then
    verdict='ECHEC (saut faute de moteur)'
  fi
  skips="$(grep -Ec '^ *ok [0-9]+ .*# SKIP' "$log" || true)"
  {
    flock 9
    echo "::group::$test"
    cat "$log"
    [[ "$verdict" == 'ECHEC (saut faute de moteur)' ]] && grep -E "$engine_skip" "$log" | head -3
    if [[ "$verdict" == OK ]]; then
      etat=ok
      echo "PASS $test ($((SECONDS-start)) s)"
    elif [[ " ${informative_suites[*]} " == *" $test "* ]]; then
      etat=informatif
      verdict="$verdict, informatif"
      echo "::warning file=$test::Godot : $verdict, durée $((SECONDS-start)) s, limite $limit (suite informative, non bloquante)"
    else
      etat=echec
      echo "::error file=$test::Godot : $verdict, durée $((SECONDS-start)) s, limite $limit"
    fi
    echo "::endgroup::"
  } 9> "$work/print.lock"
  [[ "$etat" == ok && "$skips" -gt 0 ]] || skips=0
  echo "| $test | $verdict | $((SECONDS-start)) s | ${poids_repartition:-$poids_defaut} |" > "$work/rows/$idx"
  echo "$etat $skips" > "$work/status/$idx"
  rm -f "$log"
}

# Réservation mémoire (Mo) et exclusivité (1/0) par suite, dans l'ordre de la liste ; en série, rien à réserver.
mems=(); excl=()
mem_budget=0
if (( parallel > 1 )); then
  mapfile -t plan < <(node -e '
    const { godotMemoryOf, isGodotExclusive } = require(process.argv[1] + "/ci/shard-tests.cjs");
    for (const f of process.argv.slice(2)) console.log(godotMemoryOf(f) + " " + (isGodotExclusive(f) ? 1 : 0));
  ' "$root" "${suites[@]}")
  for line in "${plan[@]}"; do mems+=("${line% *}"); excl+=("${line#* }"); done
  mem_budget="$(node -p 'require(process.argv[1]).memory?.budget_mb || 12288' "$root/ci/suite-weights.json")"
  [[ "$mem_budget" =~ ^[1-9][0-9]*$ && "${#mems[@]}" -eq "${#suites[@]}" ]] ||
    { echo "Budget mémoire ou réservations Godot invalides" >&2; exit 2; }
else
  for i in "${!suites[@]}"; do mems+=(0); excl+=(0); done
fi

# Ordonnanceur : au plus $parallel suites ; une exclusive tourne seule ; somme des réservations ≤ $mem_budget (une suite
# plus grosse que le budget tourne seule). En série (1 place), les suites passent une à une dans l'ordre de la liste.
declare -A pid_mem=() pid_excl=()
declare -a pending=("${!suites[@]}")
used=0
while (( ${#pending[@]} > 0 || ${#pid_mem[@]} > 0 )); do
  while (( ${#pending[@]} > 0 && ${#pid_mem[@]} < parallel )); do
    pick=-1
    running_excl=0
    for p in "${!pid_excl[@]}"; do (( pid_excl[$p] )) && running_excl=1; done
    for k in "${!pending[@]}"; do
      i="${pending[$k]}"
      if (( (excl[i] || running_excl) && ${#pid_mem[@]} > 0 )); then continue; fi
      if (( used + mems[i] <= mem_budget || ${#pid_mem[@]} == 0 )); then pick=$k; break; fi
    done
    (( pick >= 0 )) || break
    i="${pending[$pick]}"
    unset 'pending[pick]'
    pending=("${pending[@]}")
    run_one "$i" "${suites[$i]}" &
    pid_mem[$!]="${mems[$i]}"
    pid_excl[$!]="${excl[$i]}"
    used=$(( used + mems[i] ))
  done
  (( ${#pid_mem[@]} > 0 )) || break
  done_pid=''
  wait -n -p done_pid "${!pid_mem[@]}" || true
  if [[ -n "$done_pid" && -n "${pid_mem[$done_pid]:-}" ]]; then
    used=$(( used - pid_mem[$done_pid] ))
    unset "pid_mem[$done_pid]" "pid_excl[$done_pid]"
  else
    # Sécurité : retirer toute suite déjà terminée.
    for p in "${!pid_mem[@]}"; do
      kill -0 "$p" 2>/dev/null || { used=$(( used - pid_mem[$p] )); unset "pid_mem[$p]" "pid_excl[$p]"; }
    done
  fi
done

failures=0; informative_failures=0; executed="${#suites[@]}"; other_skips=0
: > "$work/results.md"
for i in "${!suites[@]}"; do
  if [[ -s "$work/status/$i" && -s "$work/rows/$i" ]]; then
    read -r etat skips < "$work/status/$i"
    cat "$work/rows/$i" >> "$work/results.md"
    case "$etat" in
      ok) other_skips=$((other_skips+skips)) ;;
      informatif) informative_failures=$((informative_failures+1)) ;;
      *) failures=$((failures+1)) ;;
    esac
  else
    # Suite sans verdict (lanceur interrompu ou en panne) : jamais comptée verte.
    failures=$((failures+1))
    echo "::error file=${suites[$i]}::Godot : aucun verdict (suite interrompue ou lanceur en panne)"
    echo "| ${suites[$i]} | ECHEC (aucun verdict) | — | — |" >> "$work/results.md"
  fi
done
places=""
(( parallel > 1 )) && places=" ($parallel en parallèle, exclusives seules, mémoire réservée ≤ $mem_budget Mo)"
{
  echo "### $title : $executed suites, $failures échec(s), $informative_failures échec(s) informatif(s)$places"
  echo "| Suite | Résultat | Durée | Poids planifié (s) |"
  echo "| --- | --- | --- | --- |"
  cat "$work/results.md"
  echo ""
  echo "Sauts déclarés pour d'autres raisons (plateforme, outil manuel) : $other_skips"
} >> "$summary"
[[ "$failures" -eq 0 ]]
