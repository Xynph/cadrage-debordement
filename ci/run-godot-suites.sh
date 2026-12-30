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
set -uo pipefail
list="${1:?Usage : ci/run-godot-suites.sh <liste> [titre]}"
title="${2:-Suites Godot}"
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
suite_tmp=""
# Nettoyage en toutes circonstances (fin normale, échec, SIGINT/SIGTERM) ; CD_KEEP_TMP=1 conserve les dossiers.
cleanup() { cd_suite_tmp_drop "$suite_tmp"; [[ "${CD_KEEP_TMP:-0}" == 1 ]] || rm -rf "$work"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
summary="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
# Motifs des sauts « faute de moteur » écrits par les suites (node:test TAP ou console).
engine_skip='SDK Godot (requis|absent)|Godot SDK required|SKIP [^ ]+ : SDK absent|SDK et worker knowledge requis|Set CD_GODOT_EXECUTABLE|NON EXÉCUTÉ \(CD_GODOT'
# Suites de rendu volontairement longues (parcours complets en rendu logiciel llvmpipe) : plafond relevé
# au cas par cas, jamais pour l'ensemble. Les assertions elles-mêmes ne changent pas.
# (Les plafonds et suites informatives ci-dessous des suites exclues — CD_MODES_HERITES — sont conservés pour leur retour.)
declare -A suite_limits=(
  # Sélectionneur sans club : carrières Monde longues (une saison jusqu’à la tournée d’été ; reprises), plus de 15 min sur runner.
  [tests/selection-direct-seul-ete.cjs]=2100
  [tests/reprise-selectionneur-seul.cjs]=2100
  # Manager renvoyé : quatre carrières ouvertes l'une après l'autre dans le jeu, chacune aux trois tailles.
  [tests/godot-mesure-courrier-temp.cjs]=2200
  [tests/godot-renvoi-parcours.cjs]=1500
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
# Carrières Monde partagées (25/12/2026, tests/helpers/carrieres-godot.cjs) : préparées une fois pour le lot, avant les suites et
# hors de leur délai, deux à la fois, sous la règle de composition des suites qui les lisent. Dossier propre à ce lancement.
# Un échec n'arrête rien : la suite refait alors sa carrière elle-même.
export CD_CARRIERES_GODOT="$work/carrieres"
preparer_carriere() { # <groupe> <une suite du groupe>
  local t="$SECONDS"
  cd_feuille_harnais "$2"
  if timeout --kill-after=10s 900s node "$root/tests/helpers/carrieres-godot.cjs" --preparer "$1" "$CD_CARRIERES_GODOT"; then
    echo "CD_PREPARATION groupe=$1 wall_s=$((SECONDS-t))"
  else echo "::warning::Carrière partagée « $1 » non préparée : les suites la referont."; fi
}
printf '%s\n' "${suites[@]}" > "$work/suites.txt"
debut_preparation=$SECONDS; en_cours=0
while IFS=$'\t' read -r groupe temoin; do
  (( en_cours >= 2 )) && { wait -n || true; en_cours=$((en_cours-1)); }
  preparer_carriere "$groupe" "$temoin" < /dev/null & en_cours=$((en_cours+1))
done < <(node "$root/tests/helpers/carrieres-godot.cjs" --liste "$work/suites.txt")
wait
[[ ! -d "$CD_CARRIERES_GODOT" ]] || echo "Carrières partagées du lot : $((SECONDS-debut_preparation)) s"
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
failures=0; informative_failures=0; executed=0; other_skips=0
: > "$work/results.md"
for test in "${suites[@]}"; do
  executed=$((executed+1))
  echo "::group::$test"
  start=$SECONDS
  limit="${CD_GODOT_SUITE_LIMIT:-${suite_limits[$test]:-900}}s"
  IFS=$'\t' read -r poids poids_repartition < <(awk -F'\t' -v f="$test" '$1==f{print $2 "\t" $3; exit}' "$work/poids-godot.tsv")
  # Plancher : deux fois le poids mesuré (section godot de ci/suite-weights.json), comme run-shard-suites.sh (28/11) ;
  # match-pelouse-vide coupée à 300 s le 29/11 pour un poids de 332 s.
  if [[ -z "${CD_GODOT_SUITE_LIMIT:-}" ]]; then
    (( ${poids:-0} * 2 > ${limit%s} )) && limit="$(( poids * 2 ))s"
  fi
  log="$work/$(basename "$test").log"
  suite_tmp="$(cd_suite_tmp_new "$work")"
  export TMPDIR="$suite_tmp"
  cd_feuille_harnais "$test"
  t0="$(date +%s%N)"
  if [[ -x /usr/bin/time ]]; then
    timeout --signal=TERM --kill-after=10s "$limit" /usr/bin/time -f "CD_CPU_PROFILE suite=$test user_s=%U system_s=%S wall_s=%e cpu_pct=%P max_rss_kb=%M" \
      node "$test" > "$log" 2>&1
    code=$?
  else
    timeout --signal=TERM --kill-after=10s "$limit" node "$test" > "$log" 2>&1
    code=$?
    t1="$(date +%s%N)"
    printf 'CD_CPU_PROFILE suite=%s wall_s=%d.%02d\n' "$test" $(( (t1-t0)/1000000000 )) $(( (t1-t0)/10000000%100 )) >> "$log"
  fi
  cd_suite_tmp_drop "$suite_tmp"; suite_tmp=""
  cat "$log"
  verdict=OK
  if [[ $code -ne 0 ]]; then
    verdict="ECHEC ($code)"
  elif grep -Eq "$engine_skip" "$log"; then
    verdict='ECHEC (saut faute de moteur)'
    grep -E "$engine_skip" "$log" | head -3
  fi
  skips="$(grep -Ec '^ *ok [0-9]+ .*# SKIP' "$log" || true)"
  [[ "$skips" -gt 0 && "$verdict" == OK ]] && other_skips=$((other_skips+skips))
  if [[ "$verdict" == OK ]]; then
    echo "PASS $test ($((SECONDS-start)) s)"
  elif [[ " ${informative_suites[*]} " == *" $test "* ]]; then
    informative_failures=$((informative_failures+1))
    verdict="$verdict, informatif"
    echo "::warning file=$test::Godot : $verdict, durée $((SECONDS-start)) s, limite $limit (suite informative, non bloquante)"
  else
    failures=$((failures+1))
    echo "::error file=$test::Godot : $verdict, durée $((SECONDS-start)) s, limite $limit"
  fi
  echo "| $test | $verdict | $((SECONDS-start)) s | ${poids_repartition:-$poids_defaut} |" >> "$work/results.md"
  echo "::endgroup::"
done
{
  echo "### $title : $executed suites, $failures échec(s), $informative_failures échec(s) informatif(s)"
  echo "| Suite | Résultat | Durée | Poids planifié (s) |"
  echo "| --- | --- | --- | --- |"
  cat "$work/results.md"
  echo ""
  echo "Sauts déclarés pour d'autres raisons (plateforme, outil manuel) : $other_skips"
} >> "$summary"
[[ "$failures" -eq 0 ]]
