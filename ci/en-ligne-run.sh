#!/usr/bin/env bash
# Exécute, sur un runner GitHub, les phases demandées par .github/workflows/a-la-demande.yml.
# Usage (variables d'environnement) : CD_EL_SUITES="a b" CD_EL_CAPTURES=true|false [CD_EL_CAPTURES_QUOI="intro,finitions,..."] CD_EL_MESURES=true|false
#   bash ci/en-ligne-run.sh <dossier-de-sortie>
# À lancer sous xvfb, avec CD_GODOT_EXECUTABLE défini. Écrit resume.md, echecs.txt et les journaux
# dans le dossier de sortie ; sort en erreur si une phase échoue. Mode Monde uniquement.
set -uo pipefail
out="$(mkdir -p "${1:?Usage : ci/en-ligne-run.sh <dossier>}" && cd "$1" && pwd)"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
export CD_GODOT_REQUIRED=1 CD_GODOT_SELF_TEST=0
unset CD_MODES_HERITES
failed=0
: > "$out/echecs.txt"
{ echo "## Tests en ligne : ${GITHUB_REF_NAME:-?} @ $(git rev-parse --short HEAD)"; echo; } > "$out/resume.md"

phase() { # phase <nom> <journal> <commande...>
  local name="$1" log="$out/$2"; shift 2
  local t=$SECONDS
  # Délai par phase (CD_EL_PHASE_MIN, 40 min) : un blocage laisse un diagnostic au lieu d'un job tué sans trace.
  timeout --kill-after=30s "${CD_EL_PHASE_MIN:-40}m" "$@" > "$log" 2>&1; local code=$?
  [[ $code -eq 124 ]] && echo "ARRET : phase interrompue après ${CD_EL_PHASE_MIN:-40} min" >> "$log"
  if [[ $code -eq 0 ]]; then echo "- OK : $name ($((SECONDS-t)) s)" >> "$out/resume.md"
  else
    failed=1; echo "- ECHEC ($code) : $name ($((SECONDS-t)) s), journal $2" >> "$out/resume.md"
    echo "$2" >> "$out/journaux-echec.txt"
    { echo "== $name (code $code)"; grep -E 'FAIL|ECHEC|Error|ERROR|not ok' "$log" | head -15; } >> "$out/echecs.txt"
  fi
}

# 1. Suites demandées (noms de tests/*.cjs, ou godot-xxx sans chemin ni extension).
if [[ -n "${CD_EL_SUITES// /}" ]]; then
  list="$out/suites.txt"; : > "$list"
  for s in $CD_EL_SUITES; do
    s="${s#tests/}"; s="${s%.cjs}"
    [[ "$s" =~ ^[A-Za-z0-9._-]+$ && -f "tests/$s.cjs" ]] || { echo "Suite inconnue : $s" >> "$out/echecs.txt"; echo "- ECHEC : suite inconnue $s" >> "$out/resume.md"; failed=1; continue; }
    echo "tests/$s.cjs" >> "$list"
  done
  # Une suite demandée par son nom mais exclue (ancien mode de carrière) n'est pas une réussite : elle est signalée et
  # rend le lancement rouge. Refus ici seulement : les listes des shards gardent leur exclusion à code 0 dans les lanceurs.
  # Filtre en panne : la liste reste entière et ci/run-godot-suites.sh échoue.
  if [[ -s "$list" ]]; then
    if node "$root/ci/legacy-modes.cjs" filter "$list" > "$out/suites-gardees.txt"; then
      while IFS= read -r f; do
        grep -qxF -- "$f" "$out/suites-gardees.txt" && continue
        s="${f#tests/}"; s="${s%.cjs}"; failed=1
        echo "Suite $s EXCLUE, non exécutée (ancien mode de carrière)" >> "$out/echecs.txt"
        echo "- ECHEC : suite $s EXCLUE, non exécutée (ancien mode de carrière)" >> "$out/resume.md"
      done < "$list"
      mv "$out/suites-gardees.txt" "$list"
    else
      rm -f "$out/suites-gardees.txt"
    fi
  fi
  if [[ -s "$list" ]]; then
    GITHUB_STEP_SUMMARY="$out/suites-resume.md" phase "suites ($(wc -l < "$list"))" suites.log bash ci/run-godot-suites.sh "$list" "Suites demandées"
    [[ -f "$out/suites-resume.md" ]] && cat "$out/suites-resume.md" >> "$out/resume.md"
  fi
fi

# 2. Captures : suites existantes qui savent écrire des PNG sous un affichage réel (carrière Monde).
#    Pas de séquence d'intro dédiée dans le dépôt : l'écran d'entrée n'a pas de suite de capture.
if [[ "${CD_EL_CAPTURES:-false}" == "true" ]]; then
  # CD_EL_CAPTURES_QUOI : liste séparée par des virgules ou espaces parmi intro, finitions, fiche-club,
  # feuille-espoir, match-rendu, comparateur, audio, reception, reception-medicale, creation, derby, equipe ; vide ou « toutes » = intro, finitions, fiche-club, feuille-espoir ; match-rendu (40 passes, 57 min sous llvmpipe :
  # à demander explicitement ; sans GPU, Forward+ n'existe pas, donc seules les passes « actuel » en 1280x720). comparateur et audio : aussi à demander explicitement.
  quoi=" $(echo "${CD_EL_CAPTURES_QUOI:-}" | tr ',' ' ') "
  [[ "$quoi" =~ ^[[:space:]]*$ ]] && quoi=" intro finitions fiche-club feuille-espoir "
  # « toutes » = vraiment toutes, sauf match-rendu (57 min sous llvmpipe : à demander à part).
  [[ "$quoi" == *" toutes "* ]] && quoi=" intro finitions fiche-club feuille-espoir reception reception-medicale presse meteo pilotage equipe vestiaire banque-images avis-staff prolongations-staff investissements sante proprietaire regles-financieres dilemmes comparateur creation centre derby audio "
  for q in $quoi; do
    case "$q" in gabi-signe|attributs|negociation|decor-match|decor-joueurs|intro|finitions|fiche-club|feuille-espoir|match-rendu|comparateur|audio|reception|reception-medicale|creation|derby|avis-staff|meteo|presse|banque-images|prolongations-staff|investissements|sante|proprietaire|regles-financieres|equipe|pilotage|vestiaire|dilemmes|centre|centres|mobilite|retour-club|menu-selection|groupe-selection|direct-seul|direct-fin|renvoi|frise-selections|plancher-pot|strategie-finances|mots-finances|precedemment|filet|coque|sauvegardes|ecrans|finances-recrutement|recrutement-vides|espacements|genes|presaison|oublies|contacts|contacts-maul|vente|salaires-saison|promu|banc-contacts|saison-deux|bilan-seance|fin-saison|medical-encadrement|revue-e-lancement|revue-e-match|revue-e-saison|revue-e-resultats|revue-e-mitemps) ;;
      *) echo "Capture inconnue : $q" >> "$out/echecs.txt"; echo "- ECHEC : capture inconnue $q" >> "$out/resume.md"; failed=1 ;; esac
  done
  veut() { [[ "$quoi" == *" $1 "* ]]; }
  cap="$out/captures"; mkdir -p "$cap"
  # Jetable : revue des écrans, agent E.
  revue_e() { local nom="$1" s="$2"; shift 2; phase "revue E $nom" "revue-$nom.log" bash -c '. ci/suite-tmp.sh >/dev/null 2>&1; cd_feuille_harnais "tests/godot-$0.cjs"; env "$@" node "tests/godot-$0.cjs"' "$s" "$@"; }
  e="$cap/revue-e"
  if veut revue-e-lancement; then
    mkdir -p "$e/gabi" "$e/credits" "$e/identite" "$e/intro"
    d="$(mktemp -d)/PrototypeGodot"
    phase "revue E accueil de Gabi" revue-gabi.log env CD_ACCUEIL_PHASE=premier CD_ACCUEIL_CAPTURES="$e/gabi" CD_HARNAIS_ACCUEIL_GABI=1 CD_GODOT_DATA_DIR="$d" CD_NODE_EXECUTABLE="$(command -v node)" timeout 600 "$CD_GODOT_EXECUTABLE" --rendering-method gl_compatibility --windowed --resolution 1920x1080 --audio-driver Dummy --path native/godot --script "$root/tests/godot-accueil-gabi.gd"
    phase "revue E création et packs" revue-creation.log env CD_REVUEE_PARTIE=creation CD_REVUEE_OUTPUT="$e/creation" node scripts/captures-revue-e.cjs
    revue_e identite creation-identite CD_CREATION_IDENTITE_CAPTURES="$e/identite"
    revue_e credits credits CD_CREDITS_CAPTURES="$e/credits"
    revue_e intro intro CD_INTRO_GRAPHICS=1 CD_INTRO_CAPTURES="$e/intro"
  fi
  if veut revue-e-match; then
    mkdir -p "$e/stats" "$e/pause" "$e/multiplex" "$e/cris" "$e/selection"
    revue_e stats match-stats-capture CD_STATS_PNG_ENTRACTE="$e/stats/entracte.png" CD_STATS_PNG_FIN="$e/stats/fin.png"
    revue_e cris cris-banc CD_PLANCHE_DIRECT_2D="$e/cris"
    revue_e pause match-pause-barre CD_CAPTURES_PAUSE="$e/pause"
    revue_e multiplex multiplex-b CD_MULTIPLEX_B_CAPTURES="$e/multiplex"
    revue_e selection selection-direct CD_SELECTION_DIRECT_CAPTURES="$e/selection"
  fi
  if veut revue-e-saison; then
    mkdir -p "$e/renvoi" "$e/tirage" "$e/recap" "$e/reprise"
    phase "revue E reprise" revue-reprise.log env CD_REVUEE_PARTIE=reprise CD_REVUEE_OUTPUT="$e/reprise" node scripts/captures-revue-e.cjs
    revue_e tirage tirage-ceremonie CD_TIRAGE_CAPTURES="$e/tirage"
    revue_e renvoi renvoi-parcours CD_RENVOI_CAPTURES="$e/renvoi"
    revue_e recap recap-saison CD_RECAP_CAPTURES="$e/recap"
  fi
  if veut revue-e-mitemps; then
    mkdir -p "$e/stats"
    CD_EL_PHASE_MIN=50 phase "revue E mi-temps et fin" revue-mitemps.log bash -c '. ci/suite-tmp.sh >/dev/null 2>&1; cd_feuille_harnais tests/godot-match-stats-capture.cjs; env CD_STATS_PNG_ENTRACTE="$0/entracte.png" CD_STATS_PNG_FIN="$0/fin.png" node scripts/captures-revue-e-stats.cjs' "$e/stats"
  fi
  if veut revue-e-resultats; then
    phase "revue E après-match gagné et perdu" revue-resultats.log env CD_REVUEE_PARTIE=resultats CD_REVUEE_OUTPUT="$e/resultats" node scripts/captures-revue-e.cjs
  fi
  if veut attributs; then
    phase "captures attributs du staff (720p, 1080p, 1440p)" captures-attributs.log \
      env CD_ATTRIBUTS_CAPTURES="$cap/attributs" node tests/godot-attributs-staff.cjs
  fi
  if veut intro; then
    mkdir -p "$cap/intro"
    if [[ -f tests/godot-intro.cjs ]]; then
      phase "captures intro (prologue, stade, titre)" captures-intro.log \
        env CD_INTRO_GRAPHICS=1 CD_INTRO_CAPTURES="$cap/intro" node tests/godot-intro.cjs
    else
      echo "- IGNORE : captures intro (tests/godot-intro.cjs absent de la branche testée)" >> "$out/resume.md"
    fi
  fi
  if veut finitions; then
    mkdir -p "$cap/finitions"
    phase "captures finitions (fiche joueur, Gabi, Continuer, calendrier)" captures-finitions.log \
      env CD_FINITIONS_CAPTURE="$cap/finitions/ecran-" CD_FINITIONS_OUTPUT="$cap/finitions" node tests/godot-finitions.cjs
  fi
  if veut fiche-club; then
    mkdir -p "$cap/fiche-club"
    phase "captures fiche club (1080p)" captures-fiche-club.log \
      env CD_FICHE_CAPTURES=1 CD_FICHE_OUTPUT="$cap/fiche-club" node tests/godot-fiche-club.cjs
  fi
  if veut contacts; then
    # Match filmé, quatre graines : sonde des contacts et planches de gestes (scripts/match-filme.sh). À demander à part.
    CD_EL_PHASE_MIN=70 phase "contacts du match 3D (quatre films)" captures-contacts.log bash scripts/match-filme.sh "$cap/contacts"
  fi
  if veut contacts-maul; then
    # Mêmes films, match entier en 3D (les ballons portés sont rares dans les temps forts) : liaisons seules.
    CD_EL_PHASE_MIN=75 phase "ballons portés et mêlées du match 3D (quatre films entiers)" captures-contacts-maul.log \
      env CD_FILM_NIVEAU=integral CD_FILM_DUREE=3000 CD_CONTACTS_PHASES=maul,melee CD_FILM_GENRES=maul,melee bash scripts/match-filme.sh "$cap/contacts-maul"
  fi
  if veut banc-contacts; then
    # Mêlées et ballons portés posés exprès, sonde des contacts, sans affichage (tools/match-filme/banc_contacts.gd) : une minute.
    phase "banc des contacts du match 3D" captures-banc-contacts.log bash scripts/banc-contacts.sh "$cap/banc-contacts"
  fi
  if veut feuille-espoir; then
    mkdir -p "$cap/feuille-espoir"
    phase "captures feuille espoir" captures-feuille-espoir.log \
      env CD_ESPOIR_CAPTURE="$cap/feuille-espoir/ecran-" node tests/godot-feuille-espoir.cjs
    phase "captures feuille incomplète (jeunes puis renforts)" captures-jeunes-feuille.log \
      env CD_ESPOIR_CAPTURE="$cap/feuille-espoir/" node tests/godot-jeunes-feuille.cjs
  fi
  if veut sauvegardes; then
    mkdir -p "$cap/sauvegardes"
    phase "captures Mes carrières et Sauvegarder sous (720p, 1080p, 1440p)" captures-sauvegardes.log \
      env CD_SLOTS_CAPTURES="$cap/sauvegardes" node tests/godot-career-slots.cjs
    phase "captures menu de la carrière (Échap)" captures-menu-pause.log \
      env CD_MENU_PAUSE_CAPTURES="$cap/sauvegardes" node tests/godot-menu-pause.cjs
  fi
  if veut gabi-signe; then
    mkdir -p "$cap/gabi-signe"
    phase "captures signe « Gabi a un conseil » (Bureau, Effectif ; 720p, 1080p, 1440p)" captures-gabi-signe.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_SIGNE_CAPTURES="$cap/gabi-signe" node tests/godot-gabi-signe.cjs
  fi
  if veut precedemment; then
    mkdir -p "$cap/precedemment"
    phase "captures Précédemment (ligne du Bureau ; 720p, 1080p, 1440p)" captures-precedemment.log \
      env CD_PREC_CAPTURES="$cap/precedemment" node tests/godot-precedemment.cjs
  fi
  if veut direct-fin; then
    mkdir -p "$cap/direct-fin/amical" "$cap/direct-fin/championnat"
    phase "captures direct d'un amical jusqu'à la fin (dernier fait, colonne de droite ; 720p, 1080p, 1440p)" captures-direct-amical.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_AMICAUX_DIRECT_GRAPHICS=1 CD_AMICAUX_DIRECT_FIN=1 CD_AMICAUX_DIRECT_CAPTURES="$cap/direct-fin/amical" node tests/godot-amicaux-direct.cjs
    phase "captures direct de championnat en fin de match (720p, 1080p, 1440p)" captures-direct-championnat.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PLANCHE_MINUTE=77 CD_PLANCHE_JEU=1280x720 CD_PLANCHE_TAILLES=1280x720,1920x1080,2560x1440 CD_PLANCHE_DIRECT_2D="$cap/direct-fin/championnat" node tests/godot-planche-direct-2d.cjs
  fi
  if veut ecrans; then
    # Écrans principaux : au-delà d'une centaine d'images, la publication dépasse son quart d'heure.
    vues=bureau,reception,effectif-ensemble,effectif-contrats,compo-composition,compo-consignes,compo-phases,compo-vue-feuille,preparation-dossier,avant-match,recrutement-base,recrutement-plan,recrutement-xv,recrutement-recherches,recrutement-base-releve,recrutement-encours,negociation,finances-summary,finances-cash,finances-wages,finances-transfers,finances-budget,finances-clubs,calendrier-liste,calendrier-mois,club-overview,club-staff,centre,formation,classements,fiche-joueur-0,noms-longs-effectif-ensemble,plus-preferences,plus-menu-pause,plus-prolongation
    for t in 900 1200; do
      mkdir -p "$cap/ecrans"
      phase "captures des écrans principaux en 16:10 (hauteur $t)" "captures-ecrans-$t.log" \
        env CD_ECRANS_TAILLE="$t" CD_ECRANS_VUES="$vues" CD_ECRANS_OUTPUT="$cap/ecrans" node scripts/captures-ecrans.cjs
    done
    phase "capture Contrats (1920x1080, témoin 16:9)" captures-ecrans-1080.log \
      env CD_ECRANS_TAILLE=1080 CD_ECRANS_VUES=effectif-contrats,preparation-dossier CD_ECRANS_OUTPUT="$cap/ecrans" node scripts/captures-ecrans.cjs
    phase "captures direct en 16:10 (1440x900, 1920x1200)" captures-ecrans-direct.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PLANCHE_MINUTE=77 CD_PLANCHE_JEU=1280x720 CD_PLANCHE_TAILLES=1440x900,1920x1200 CD_PLANCHE_DIRECT_2D="$cap/ecrans" node tests/godot-planche-direct-2d.cjs
    phase "captures après-match (16:10 compris)" captures-ecrans-apres-match.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_APRES_MATCH_BILAN_CAPTURES="$cap/ecrans" node --test tests/godot-apres-match-bilan.cjs
  fi
  if veut finances-recrutement; then
    for t in 720 900 1080 1440; do
      mkdir -p "$cap/finances-recrutement"
      phase "captures Finances et Recrutement (hauteur $t)" "captures-finances-recrutement-$t.log" \
        env CD_ECRANS_TAILLE="$t" CD_ECRANS_OUTPUT="$cap/finances-recrutement" \
        CD_ECRANS_VUES=finances-summary,finances-cash,finances-wages,finances-transfers,finances-budget,finances-clubs,recrutement-base,recrutement-plan,recrutement-xv,recrutement-recherches,recrutement-encours,recrutement-base-filtres,recrutement-base-vuedetaillee,recrutement-plein-filtres,recrutement-plein-puces,recrutement-plein-recherches \
        node scripts/captures-ecrans.cjs
    done
  fi
  if veut recrutement-vides; then
    # Recrutement sans affaire, sans offre, sans rapport, sans recherche, puis une recherche lancée d'un clic.
    for t in 720 900 1080; do
      mkdir -p "$cap/recrutement-vides"
      phase "captures Recrutement sans rien en cours (hauteur $t)" "captures-recrutement-vides-$t.log" \
        env CD_ECRANS_TAILLE="$t" CD_ECRANS_OUTPUT="$cap/recrutement-vides" \
        CD_ECRANS_VUES=recrutement-encours,recrutement-recherches,recrutement-vide-offres,recrutement-vide-rapports,recrutement-vide-attente \
        node scripts/captures-ecrans.cjs
    done
  fi
  if veut espacements; then
    # Tous les écrans, le direct et l'après-match : planche avant/après des écarts.
    for t in 720 900 1080; do
      mkdir -p "$cap/espacements" "$out/positions"
      phase "captures de tous les écrans (hauteur $t)" "captures-espacements-$t.log" \
        env CD_ECRANS_TAILLE="$t" CD_ECRANS_OUTPUT="$cap/espacements" CD_PLANCHER_DUMP="$out/positions" node scripts/captures-ecrans.cjs
      gzip -q "$out"/positions/*-"$t".json
    done
    mkdir -p "$cap/espacements-match"
    phase "captures direct (1280x720, 1440x900, 1920x1080)" captures-espacements-direct.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PLANCHE_MINUTE=77 CD_PLANCHE_JEU=1280x720 CD_PLANCHE_TAILLES=1280x720,1440x900,1920x1080 CD_PLANCHE_DIRECT_2D="$cap/espacements-match" node tests/godot-planche-direct-2d.cjs
    phase "captures après-match" captures-espacements-apres-match.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_APRES_MATCH_BILAN_CAPTURES="$cap/espacements-match" node --test tests/godot-apres-match-bilan.cjs
  fi
  if veut promu; then
    mkdir -p "$cap/promu"
    phase "captures été de la montée (1280×720, 1920×1080)" captures-promu.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_PROMU_GRAPHICS=1 CD_PROMU_OUTPUT="$cap/promu" node tests/godot-fenetre-promu.cjs
  fi
  if veut vente; then
    # Page de vente, caisse sous la réserve : un peu (offre qui la repasse), puis très (rien à dépenser).
    for m in .75 4; do
      mkdir -p "$cap/vente-$m"
      phase "captures vente ($m)" "captures-vente-$m.log" \
        env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_VENTE_SOUS_RESERVE="$m" CD_VENTE_GRAPHICS=1 CD_VENTE_OUTPUT="$cap/vente-$m" node tests/godot-vente-joueurs.cjs
    done
  fi
  if veut negociation; then
    mkdir -p "$cap/negociation"
    phase "captures négociation avec l'agent (1280×720, 1920×1080, 2560×1440)" captures-negociation.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_NEGO_DONNANT_GRAPHICS=1 CD_NEGO_DONNANT_OUTPUT="$cap/negociation" node tests/godot-nego-donnant.cjs
  fi
  if veut salaires-saison; then
    mkdir -p "$cap/salaires-saison"
    phase "captures budget salaires de la saison suivante (1280×720, 1920×1080)" captures-salaires-saison.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_SALAIRES_SAISON_GRAPHICS=1 CD_SALAIRES_SAISON_OUTPUT="$cap/salaires-saison" node tests/godot-salaires-saison.cjs
  fi
  if veut presaison; then
    mkdir -p "$cap/presaison"
    phase "captures pré-saison (Entraînement, La reprise ; 1280×720, 1440×900, 1920×1080)" captures-presaison.log \
      env CD_REPRISE_UI_GRAPHICS=1 CD_REPRISE_UI_OUTPUT="$cap/presaison" node --test --test-name-pattern="Pré-saison" tests/godot-reprise.cjs
  fi
  if veut genes; then
    # Gênes d'une saison jouée (25/12/2026) : écrans corrigés, 1280×720, 1440×900 et 1920×1080 quand la suite les parcourt.
    mkdir -p "$cap/genes" "$cap/genes-recap"
    phase "captures direct (conseils longs de Gabi, petits terrains)" captures-genes-direct.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PLANCHE_MINUTE=77 CD_PLANCHE_JEU=1280x720 CD_PLANCHE_TAILLES=1280x720,1440x900,1920x1080,1280x720 CD_PLANCHE_DIRECT_2D="$cap/genes" node tests/godot-planche-direct-2d.cjs
    phase "captures objectifs publics" captures-genes-presse.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PRESSE_CAPTURES="$cap/genes" node tests/godot-presse-promesses.cjs
    phase "captures Gabi et la feuille" captures-genes-feuille.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_PREMIERE_HEURE_CAPTURES="$cap/genes" node tests/godot-premiere-heure.cjs
    phase "captures création et stage" captures-genes-reprise.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_REPRISE_UI_GRAPHICS=1 CD_REPRISE_UI_OUTPUT="$cap/genes" node --test --test-name-pattern="reprise|Reprise" tests/godot-reprise.cjs
    phase "captures récap de saison" captures-genes-recap.log \
      env CD_RECAP_CAPTURES="$cap/genes-recap" node tests/godot-recap-saison.cjs
    find "$cap/genes-recap" -name '*.png' ! -name 'recap-synthetique-*' -delete 2>/dev/null
  fi
  if veut oublies; then
    # Écrans peu revus (27/12/2026) : 1280×720, 1440×900, 1920×1080 et 2560×1440 ; deux phases pour tenir le délai.
    for p in accueil,nation,club selectionneur,presse; do
      phase "captures écrans oubliés ($p)" "captures-oublies-${p%%,*}.log" \
        env CD_OUBLIES_PARTIES="$p" CD_OUBLIES_OUTPUT="$cap/oublies" node scripts/captures-ecrans-oublies.cjs
    done
  fi
  if veut medical-encadrement; then
    phase "captures Cellule médicale et Encadrement (720p, 900p, 1080p)" captures-medical-encadrement.log \
      env CD_MEDENC_OUTPUT="$cap/medical-encadrement" node scripts/captures-medical-encadrement.cjs
  fi
  if veut fin-saison; then
    phase "captures fin de saison (page 1) et Mes carrières (1280×720, 1440×900, 1920×1080)" captures-fin-saison.log \
      env CD_SAISON_OUTPUT="$cap/fin-saison" node scripts/captures-saison.cjs
  fi
  if veut coque; then
    mkdir -p "$cap/coque"
    phase "captures coque (barre du haut, menu de gauche ; cinq écrans, noms vrais puis longs ; 720p, 768p, 1080p)" captures-coque.log \
      env CD_COQUE_CAPTURES="$cap/coque" node --test tests/godot-coque-commune.cjs
  fi
  if veut reception; then
    mkdir -p "$cap/reception"
    phase "captures Réception (1920x1080, 1280x720)" captures-reception.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_FEUILLE_HISTORIQUE=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_HARNAIS_ACCUEIL_GABI=0 CD_COURRIER_CAPTURES="$cap/reception" node tests/godot-courrier-club.cjs
    phase "captures courrier du matin et note d’arrivée (3 tailles)" captures-courrier-matin.log \
      env CD_MATIN_CAPTURES="$cap/reception" node --test tests/godot-courrier-matin.cjs
    phase "captures lettres souvenir et Club › Histoire › Souvenirs (720p, 1080p, 1440p)" captures-souvenirs.log \
      env CD_HARNAIS_COURRIER_LU=1 CD_HARNAIS_PRESSE_ARRIVEE=0 CD_SOUVENIR_CAPTURES="$cap/reception" node tests/godot-memoire-longue.cjs
  fi
  if veut reception-medicale; then
    mkdir -p "$cap/reception-medicale"
    phase "captures Réception médicale (vraie carrière, vrai courrier de blessure ; 1920x1080, 1280x720)" captures-reception-medicale.log \
      env CD_RECEPTION_MEDICALE_OUTPUT="$cap/reception-medicale" node --test tests/godot-reception-medicale.cjs
  fi
  if veut match-rendu; then
    mkdir -p "$cap/match-rendu"
    phase "captures rendu de match" captures-match-rendu.log \
      env CD_MATCH_RENDU_CAPTURES="$cap/match-rendu" CD_MATCH_RENDU_PASSES=actuel CD_MATCH_RENDU_TAILLES=1280x720 node tests/godot-match-rendu-capture.cjs
  fi
  if veut decor-match; then
    # Décor du match 3D dans le vrai match : main puis branche, mêmes vues ; FETCH_HEAD = main (étape « Outils en ligne »).
    for cas in avant apres; do
      mkdir -p "$cap/decor-match/$cas"
      phase "décor du match 3D ($cas)" "captures-decor-match-$cas.log" bash tools/match-filme/photos-decor.sh "$cas" "$cap/decor-match/$cas"
    done
  fi
  if veut decor-joueurs; then
    mkdir -p "$cap/decor-joueurs"
    phase "joueurs au bord du terrain (match 3D)" captures-decor-joueurs.log bash tools/match-filme/photos-decor.sh joueurs "$cap/decor-joueurs"
  fi
  if veut saison-deux; then
    # Carrière Monde jouée jusqu'en saison 2, puis ses écrans dans le vrai jeu (1280×720, 1920×1080). À demander à part.
    mkdir -p "$cap/saison2"
    CD_EL_PHASE_MIN=75 phase "captures de la deuxième saison" captures-saison2.log env CD_S2_OUTPUT="$cap/saison2" node scripts/captures-saison2.cjs
  fi
  if veut presse; then
    mkdir -p "$cap/presse"
    phase "captures salle de presse (rentrée, bilan, après-match, adjoint ; 1080p)" captures-presse.log \
      env CD_PRESSE_CAPTURES="$cap/presse" node tests/godot-presse-rapide.cjs
  fi
  if veut meteo; then
    mkdir -p "$cap/meteo"
    phase "captures météo et vent (écran Match avant-match, vestiaire, bandeau, mi-temps, 1080p)" captures-meteo.log \
      env CD_METEO_GRAPHICS=1 CD_METEO_OUTPUT="$cap/meteo" node tests/godot-meteo-vent.cjs
  fi
  if veut pilotage; then
    mkdir -p "$cap/pilotage"
    phase "captures pilotage du match (écran 2D : faits marquants, états des joueurs, 720p/1080p/1440p)" captures-pilotage.log \
      env CD_MATCH_TEMPS_FORTS_CAPTURES="$cap/pilotage" CD_MATCH_TEMPS_FORTS_MODES=terrain2d node tests/godot-match-temps-forts.cjs
  fi
  if veut equipe; then
    mkdir -p "$cap/equipe"
    phase "captures fenêtre Équipe du match (Composition et Consignes ; 1080p et 720p, contrôles en 1440p)" captures-equipe.log \
      env CD_EQUIPE_GRAPHICS=1 CD_EQUIPE_OUTPUT="$cap/equipe" node --test tests/godot-fenetre-equipe.cjs
  fi
  if veut vestiaire; then
    mkdir -p "$cap/vestiaire"
    phase "captures vestiaire (causerie avant la décision, six tons ; après, réactions colorées ; 1080p et 720p)" captures-vestiaire.log \
      env CD_CONTEXTUAL_GRAPHICS=1 CD_CONTEXTUAL_ONLY=ui CD_CONTEXTUAL_ARTIFACTS="$cap/vestiaire/artefacts" CD_VESTIAIRE_OUTPUT="$cap/vestiaire" node tests/godot-contextual.cjs
  fi
  if veut banque-images; then
    mkdir -p "$cap/banque-images"
    phase "captures banque d'images (faits marquants, fin de match, stades, maillots recolorés, 1080p)" captures-banque-images.log \
      env CD_BANQUE_GRAPHICS=1 CD_BANQUE_OUTPUT="$cap/banque-images" node tests/godot-banque-images.cjs
  fi
  if veut avis-staff; then
    mkdir -p "$cap/avis-staff"
    phase "captures avis du staff (Composition, 1080p)" captures-avis-staff.log \
      env CD_AVIS_GRAPHICS=1 CD_AVIS_OUTPUT="$cap/avis-staff" node tests/godot-avis-staff.cjs
  fi
  if veut bilan-seance; then
    mkdir -p "$cap/bilan-seance"
    phase "captures du bilan des séances (fil de Continuer ; 720p, 1080p, 1440p)" captures-bilan-seance.log \
      env CD_BILAN_CAPTURES="$cap/bilan-seance" node --test --test-name-pattern=bilan tests/godot-traitement-fil-vide.cjs
  fi
  if veut prolongations-staff; then
    mkdir -p "$cap/prolongations-staff"
    phase "capture prolongations au staff (vraie carrière, Effectif > Contrats, 1080p)" captures-prolongations-staff.log \
      env CD_PROLONGATIONS_GRAPHICS=1 CD_PROLONGATIONS_OUTPUT="$cap/prolongations-staff" node --test tests/godot-prolongations-staff-carriere.cjs
  fi
  if veut investissements; then
    mkdir -p "$cap/investissements"
    phase "captures excédents réinvestis (Club > Infrastructures, Finances ; 1080p)" captures-investissements.log \
      env CD_INVEST_GRAPHICS=1 CD_INVEST_OUTPUT="$cap/investissements" node --test tests/godot-investissements-excedents.cjs
  fi
  if veut sante; then
    mkdir -p "$cap/sante"
    phase "captures santé financière (Finances > Classement, fiche club ; 1080p)" captures-sante.log \
      env CD_SANTE_GRAPHICS=1 CD_SANTE_OUTPUT="$cap/sante" node --test tests/godot-sante-financiere.cjs
  fi
  if veut proprietaire; then
    mkdir -p "$cap/proprietaire"
    phase "captures argent du propriétaire (Réception : prêt, nouveau propriétaire ; Finances ; 1080p)" captures-proprietaire.log \
      env CD_PROPRIO_GRAPHICS=1 CD_PROPRIO_OUTPUT="$cap/proprietaire" node --test tests/godot-argent-proprietaire.cjs
  fi
  if veut regles-financieres; then
    mkdir -p "$cap/regles-financieres"
    phase "captures A2R et président (courriers en Réception ; 1080p)" captures-regles-financieres.log \
      env CD_A2R_GRAPHICS=1 CD_A2R_OUTPUT="$cap/regles-financieres" node --test tests/godot-a2r-president.cjs
  fi
  if veut dilemmes; then
    mkdir -p "$cap/dilemmes"
    phase "captures dilemmes (entracte 2D à la 70e avec tuile Bonus, feuille de match JIFF et liste des 33, infirmerie HIA ; 1280x720)" captures-dilemmes.log \
      env CD_DILEMMES_CAPTURE="$cap/dilemmes" node tests/godot-dilemmes.cjs
  fi
  if veut comparateur; then
    mkdir -p "$cap/comparateur"
    phase "captures comparateur de joueurs (Effectif, fiche joueur, marché ; 1440p et 720p)" captures-comparateur.log \
      env CD_COMPARATEUR_CAPTURE="$cap/comparateur" node --test tests/godot-comparateur-joueurs.cjs
  fi
  if veut plancher-pot; then
    mkdir -p "$cap/plancher-pot"
    phase "capture recherche ciblée, POT sous plancher (1080p)" captures-plancher-pot.log \
      env CD_PLANCHER_POT_CAPTURES="$cap/plancher-pot" node --test tests/godot-recherche-ciblee-plancher-pot.cjs
  fi
  if veut creation; then
    mkdir -p "$cap/creation"
    phase "captures création (choix du club, options de carrière ; 1080p)" captures-creation.log \
      env CD_REPRISE_UI_GRAPHICS=1 CD_REPRISE_UI_OUTPUT="$cap/creation" node --test tests/godot-reprise.cjs
    phase "captures création du manager (720p, 1080p, 1440p)" captures-creation-manager.log \
      env CD_CREATION_PASSE_CAPTURES="$cap/creation" node tests/godot-creation-passe.cjs
    phase "captures fiche du manager et diplôme (720p, 1080p, 1440p)" captures-carriere-fiche.log \
      env CD_CARRIERE_CAPTURES="$cap/creation" node tests/godot-carriere-fiche.cjs
  fi
  if veut centre; then
    mkdir -p "$cap/centre"
    phase "captures Centre de formation (pastilles et Saison junior ; 1440p, 1080p, 1280x720)" captures-centre.log \
      env CD_CENTRE_GRAPHICS=1 CD_CENTRE_OUTPUT="$cap/centre" node tests/godot-centre-720.cjs
  fi
  if veut centres; then
    mkdir -p "$cap/centres"
    phase "captures Centre › Centres (carte du monde et registre ; 1440p, 1080p, 1280x720)" captures-centres.log \
      env CD_CENTRES_GRAPHICS=1 CD_CENTRES_OUTPUT="$cap/centres" node tests/godot-centre-centres.cjs
  fi
  if veut filieres; then
    mkdir -p "$cap/filieres"
    phase "captures Centre › Filières (carte du monde et région ; 1440p, 1080p, 1280x720)" captures-filieres.log \
      env CD_FILIERES_GRAPHICS=1 CD_FILIERES_OUTPUT="$cap/filieres" node tests/godot-centre-filieres.cjs
  fi
  if veut mobilite; then
    mkdir -p "$cap/mobilite"
    phase "captures Carrière › Mobilité (carte du monde et postes ouverts ; 1440p, 1080p, 1280x720)" captures-mobilite.log       env CD_MOBILITE_GRAPHICS=1 CD_MOBILITE_OUTPUT="$cap/mobilite" node tests/godot-carriere-mobilite.cjs
  fi
  if veut retour-club; then
    mkdir -p "$cap/retour-club"
    phase "captures retour en club du sélectionneur seul (Carrière, postes de club, offre ; 1080p, 720p)" captures-retour-club.log \
      env CD_RETOUR_CLUB_OUTPUT="$cap/retour-club" node --test --test-concurrency=1 tests/godot-retour-club-1.cjs tests/godot-retour-club-2.cjs
  fi
  if veut menu-selection; then
    mkdir -p "$cap/menu-selection"
    phase "captures menu du sélectionneur sans club (sept écrans ; 720p, 1080p)" captures-menu-selection.log \
      env CD_MENU_SELECTION_OUTPUT="$cap/menu-selection" node --test tests/godot-menu-selection.cjs
  fi
  if veut groupe-selection; then
    mkdir -p "$cap/groupe-selection"
    phase "captures groupe du sélectionneur (feuille de match, fenêtre Groupe ; 720p, 1440p, 1080p)" captures-groupe-selection.log \
      env CD_GROUPE_SELECTION_OUTPUT="$cap/groupe-selection" node --test tests/godot-selections-groupe.cjs
  fi
  if veut frise-selections; then
    mkdir -p "$cap/frise-selections"
    phase "captures Sélections (convocations, disponibilités, frise des fenêtres ; 720p, 1440p, 1080p)" captures-frise-selections.log \
      env CD_CONVOC_CAPTURES="$cap/frise-selections" node --test tests/godot-convocations-groupees.cjs
  fi
  if veut direct-seul; then
    mkdir -p "$cap/direct-seul"
    phase "captures match en direct du sélectionneur sans club (feuille, avant-match, direct, après-match)" captures-direct-seul.log \
      env CD_SELECTION_DIRECT_CAPTURES="$cap/direct-seul" node --test tests/godot-selection-direct-seul.cjs
  fi
  if veut renvoi; then
    mkdir -p "$cap/renvoi"
    phase "captures manager renvoyé (lettres du conseil, sans club, nouveau poste ; 720p, 1080p, 1440p)" captures-renvoi.log \
      env CD_RENVOI_CAPTURES="$cap/renvoi" node --test tests/godot-renvoi-parcours.cjs
  fi
  if veut derby; then
    mkdir -p "$cap/derby"
    phase "captures étiquette Derby (Bureau, Composition, Préparation ; 1080p)" captures-derby.log \
      env CD_DERBY_GRAPHICS=1 CD_DERBY_OUTPUT="$cap/derby" node tests/godot-derby-etiquette.cjs
  fi
  if veut strategie-finances; then
    mkdir -p "$cap/strategie-finances"
    phase "captures Stratégie Finances (1280, 2560, 1920)" captures-strategie-finances.log \
      env CD_BUREAU_FINANCIER_GRAPHICS=1 CD_BUREAU_FINANCIER_OUTPUT="$cap/strategie-finances" node --test tests/godot-strategie-finances.cjs
  fi
  if veut filet; then
    mkdir -p "$cap/filet"
    phase "captures filet anti-blocage (journée rejouée, journée bloquée, décision annulée ; 1280, 1920)" captures-filet.log \
      env CD_FILET_GRAPHICS=1 CD_FILET_OUTPUT="$cap/filet" node --test scripts/captures-filet.cjs
  fi
  if veut mots-finances; then
    mkdir -p "$cap/mots-finances"
    phase "captures mots des finances (Finances, Recrutement, Négociation, conseil ; 1920, 1280)" captures-mots-finances.log \
      env CD_MOTS_GRAPHICS=1 CD_MOTS_OUTPUT="$cap/mots-finances" node --test scripts/captures-mots-finances.cjs
  fi
  if veut audio; then
    mkdir -p "$cap/audio"
    phase "captures paramètres (onglets Son et Raccourcis clavier)" captures-audio.log \
      env CD_AMBIANCE_CAPTURE="$cap/audio" node --test tests/godot-ambiance.cjs
  fi
  echo "- Captures PNG :$(echo "$quoi" | tr -s ' ') $(find "$cap" -name '*.png' | wc -l) fichier(s)" >> "$out/resume.md"
fi

# 3. Mesures : parcours des écrans principaux (CD_MESURE en JSON) et portraits progressifs.
if [[ "${CD_EL_MESURES:-false}" == "true" ]]; then
  export CD_NODE_EXECUTABLE="$(command -v node)"
  data="$(mktemp -d)"
  trap '[[ "${CD_KEEP_TMP:-0}" == 1 ]] || rm -rf "$data"' EXIT
  phase "mesure du parcours des écrans (tests/godot-chargement-mesure.gd)" mesures-parcours.log \
    env CD_GODOT_TIMING=1 CD_GODOT_DATA_DIR="$data/PrototypeGodot" "$CD_GODOT_EXECUTABLE" --headless --audio-driver Dummy --path native/godot --script "$root/tests/godot-chargement-mesure.gd"
  [[ "${CD_KEEP_TMP:-0}" == 1 ]] || rm -rf "$data"
  phase "portraits progressifs" mesures-portraits.log node tests/godot-portraits-progressifs.cjs
  if grep -h '^CD_MESURE ' "$out/mesures-parcours.log" 2>/dev/null | head -1 | sed 's/^CD_MESURE //' > "$out/mesure.json" && [[ -s "$out/mesure.json" ]]; then
    node -e '
      const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
      const nav = {}; for (const n of m.navigation || []) (nav[n.route] ||= []).push(n.rendu_ms);
      console.log("\n| Ecran | Ouverture moyenne (ms) | Max (ms) |\n| --- | --- | --- |");
      for (const [r, v] of Object.entries(nav)) console.log("| " + r + " | " + (v.reduce((a, b) => a + b, 0) / v.length).toFixed(1) + " | " + Math.max(...v).toFixed(1) + " |");
    ' "$out/mesure.json" >> "$out/resume.md"
  fi
fi

[[ -s "$out/echecs.txt" ]] || rm -f "$out/echecs.txt"
exit $failed
