#!/usr/bin/env bash
# Dossier temporaire dédié à chaque suite (à « source » depuis les lanceurs).
# Les suites créent leurs dossiers de travail avec fs.mkdtempSync(os.tmpdir()) ou mktemp : sous TMPDIR
# propre à la suite, tout ce qu'elles laissent (échec, délai 124, SIGKILL) est supprimé d'un bloc après la suite.
#   cd_suite_tmp_new <base>  -> crée <base>/suite.XXXXXX et affiche son chemin
#   cd_suite_tmp_drop <dir>  -> supprime ce dossier, sauf CD_KEEP_TMP=1 (débogage : le chemin est affiché)
cd_suite_tmp_new() { mktemp -d "${1:?base requise}/suite.XXXXXX"; }
cd_suite_tmp_drop() {
  local dir="${1:-}"
  [[ -n "$dir" && -d "$dir" ]] || return 0
  if [[ "${CD_KEEP_TMP:-0}" == 1 ]]; then
    echo "CD_KEEP_TMP=1 : dossiers temporaires conservés dans $dir" >&2
    return 0
  fi
  rm -rf "$dir"
}
# Composition « comme FM » (03/12/2026) : CD_HARNAIS_FEUILLE_HISTORIQUE=1 rétablit la feuille « historique » des carrières
# créées sans réglage de feuille (le staff compose comme avant), pour les suites écrites avant ce réglage ; le jeu livré,
# lancé sans la variable, applique la vraie règle (« Je fais moi-même » par défaut). Seul endroit de la CI où elle est
# posée : appelé pour chaque suite par run-shard-suites.sh (lots JS) et run-godot-suites.sh (jobs Godot).
# Suites de la vraie règle : 0, que ni le harnais (worker.cjs chargé comme bibliothèque) ni le jeu qu'elles lancent ne
# remplacent. Lancement local d'une ancienne suite : CLAUDE.md, « Commandes réelles ».
cd_feuille_harnais() {
  case "${1:?suite requise}" in
    tests/feuille-fm.cjs|tests/feuille-fm-[0-9]*.cjs|tests/feuille-reprise-ancienne.cjs|tests/feuille-reprise-ancienne-[0-9]*.cjs|\
    tests/feuille-selection.cjs|tests/feuille-selection-[0-9]*.cjs|tests/godot-feuille-selection.cjs|tests/godot-selection-direct.cjs|\
    tests/godot-feuille-fm.cjs|tests/godot-feuille-continuer.cjs|\
    tests/godot-delegue-composition.cjs|tests/godot-premiere-heure.cjs|tests/godot-doublon-ecran.cjs|tests/godot-presse-arrivee.cjs) export CD_HARNAIS_FEUILLE_HISTORIQUE=0 ;;
    *) export CD_HARNAIS_FEUILLE_HISTORIQUE=1 ;;
  esac
  # Négociation salariale « donnant-donnant » (10/12/2026) : les suites écrites pour l'ancienne fenêtre de prolongation et
  # l'ancien « Contrat avec l'agent » les gardent (CD_HARNAIS_NEGO_CLASSIQUE=1, lu par ui/immersive08/nego_donnant.gd) ;
  # le jeu livré et les autres suites ouvrent la nouvelle négociation.
  case "$1" in
    tests/godot-budget-transferts.cjs|tests/godot-comparateur-joueurs.cjs|tests/godot-contract-negotiation.cjs|tests/godot-contract-review.cjs|    tests/godot-finances-ecran.cjs|tests/godot-gestion-carnet.cjs|tests/godot-guide-integration.cjs|tests/godot-interface-layout.cjs|    tests/godot-jauges-reglement.cjs|tests/godot-joker-medical.cjs|tests/godot-nuit10-gestion.cjs|tests/godot-prolongation-attente.cjs|    tests/godot-prolongations-staff-carriere.cjs|tests/godot-rapport-recruteur.cjs|tests/godot-readability06.cjs|tests/godot-recrutement-da.cjs|    tests/godot-salaires-affichage.cjs|tests/godot-salary-preference-live.cjs|tests/godot-transferts-ecrans.cjs|tests/godot-transferts-rival.cjs|    tests/godot-youth-scout-ui.cjs|tests/small-window-contracts.cjs|tests/godot-small-window*.cjs) export CD_HARNAIS_NEGO_CLASSIQUE=1 ;;
    *) export CD_HARNAIS_NEGO_CLASSIQUE=0 ;;
  esac
  # Règle du courrier (10/12/2026) : on n'avance pas avec du courrier non lu ou à trancher. Les suites écrites avant la
  # règle le tiennent pour lu et tranché (ui/regle_courrier.gd) ; la suite de la règle y reçoit 0.
  case "$1" in
    tests/godot-regle-courrier.cjs|tests/godot-renvoi-parcours.cjs|tests/godot-presse-arrivee.cjs) export CD_HARNAIS_COURRIER_LU=0 ;;
    *) export CD_HARNAIS_COURRIER_LU=1 ;;
  esac
  # Conférence d'arrivée le premier jour (28/12/2026) : les suites écrites avant la règle créent leur carrière sans elle.
  case "$1" in
    tests/godot-presse-arrivee.cjs|tests/presse-arrivee.cjs) unset CD_HARNAIS_PRESSE_ARRIVEE ;;
    *) export CD_HARNAIS_PRESSE_ARRIVEE=0 ;;
  esac
  # Lettres d'arrivée dans un club (02/01/2027) : les suites écrites avant gardent leur boîte de réception.
  case "$1" in
    tests/arrivee-club.cjs|tests/arrivee-club-[a-z]*.cjs|tests/godot-arrivee-*.cjs) unset CD_HARNAIS_ARRIVEE_CLUB ;;
    *) export CD_HARNAIS_ARRIVEE_CLUB=0 ;;
  esac
  # Accueil de Gabi (20/12/2026) : jamais sur une suite qui ne le teste pas (il ne doit pas masquer le menu).
  case "$1" in
    tests/godot-accueil-gabi.cjs) export CD_HARNAIS_ACCUEIL_GABI=1 ;;
    *) export CD_HARNAIS_ACCUEIL_GABI=0 ;;
  esac
}