#!/usr/bin/env bash
# Exécute les suites d'un shard « Suites i/N » (liste produite par ci/shard-tests.cjs).
# Usage : bash ci/run-shard-suites.sh <liste> <titre> [suites-en-parallèle]
#   - suites-en-parallèle (défaut 1) : les suites sont quasi mono-cœur (cpu_pct ≈ 110-120 %)
#     et les 4 vCPU d'un runner GitHub sont 2 cœurs physiques (SMT) ; la CI en lance au plus 3
#     (ci/ci-jobs.cjs SHARD_PARALLEL). Suites « exclusives » (ci/shard-tests.cjs isExclusive :
#     longues ou machine virtuelle node:vm à délai interne) : tant qu'une d'elles tourne, au
#     plus EXCLUSIVE_CAP (2) suites au total, pour qu'elle garde un cœur physique entier.
#     La liste arrive par poids décroissant : les plus longues démarrent en premier.
#   - budget mémoire : chaque suite réserve sa mémoire de pointe mesurée (ci/suite-weights.json,
#     section « memory », défaut default_mb) et une suite ne démarre que si la somme des
#     réservations en cours reste sous budget_mb (12 Go sur un runner de 16 Go ; surcharge
#     possible par CD_SHARD_MEMORY_MB). Les suites lourdes (≈ 3,5-4 Go) ne tournent donc
#     jamais à quatre ensemble ; une suite plus grosse que le budget tourne seule. Si la
#     suivante ne tient pas, une plus légère de la liste passe devant.
#   - chaque suite garde son délai maximal propre (budgets ci-dessous, 100 % ; surcharge
#     possible par CD_SHARD_BUDGET_PCT, jamais transmise aux suites) ;
#   - journal groupé par suite, ligne CD_CPU_PROFILE (poids des shards, ci/suite-weights.cjs),
#     ligne « PASS tests/x.cjs (N s) » (ci/ci-run-metrics.cjs), tableau Markdown dans
#     $GITHUB_STEP_SUMMARY (sortie standard hors CI). Code de sortie 1 si une suite échoue.
set -uo pipefail
list="${1:?Usage : bash ci/run-shard-suites.sh <liste> <titre> [parallèle]}"
title="${2:?titre requis}"
parallel="${3:-1}"
[[ "$parallel" =~ ^[1-8]$ ]] || { echo "Parallélisme invalide : $parallel (1 à 8)" >&2; exit 2; }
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
# La liste filtrée devient la liste de référence (réservations mémoire, ordre d'exécution).
filtered_list="$(mktemp)"
printf '%s\n' "${suites[@]}" > "$filtered_list"
list="$filtered_list"
source "$root/ci/suite-tmp.sh"
work="$(mktemp -d)"
cleanup() { [[ "${CD_KEEP_TMP:-0}" == 1 ]] || rm -rf "$work" "$filtered_list"; }
trap cleanup EXIT
mkdir -p "$work/logs" "$work/running"
: > "$work/results.md"
export CD_SHARD_WORK="$work"
# Composition « comme FM » (03/12/2026) : carrières coûteuses de ses suites (semaines jouées avant le premier match,
# saison entière) préparées une fois pour le lot, avant les suites et hors de leur délai, puis rouvertes par chacune
# (tests/helpers/carrieres-preparees.cjs). Rien à faire si le lot n'en contient pas ; un échec n'arrête rien.
export CD_FEUILLE_PREP="$work/feuille-prep"
node "$root/scripts/preparer-carrieres-feuille.cjs" "$list" || echo "::warning::Préparation des carrières de la composition en échec : les suites la referont."

# Délais : budgets ci-dessous tels quels (surcharge : CD_SHARD_BUDGET_PCT). Variable non
# exportée : les suites lancées (dont tests/ci-godot-runner.cjs) n'en héritent pas.
budget_pct="${CD_SHARD_BUDGET_PCT:-100}"
[[ "$budget_pct" =~ ^[1-9][0-9]{1,2}$ ]] || { echo "Pourcentage de délai invalide : $budget_pct" >&2; exit 2; }
unset CD_SHARD_BUDGET_PCT
# Plancher des délais : deux fois le poids mesuré de la suite (médiane +15 %, ci/suite-weights.json). Un budget égal
# au poids coupait la moitié des passages lents (28/11 : vente-joueurs 1200 s pour 1119, calendrier-mutations 540 pour 552,
# world-zones-classement 360 pour 295) ; une vraie boucle sans fin reste coupée, deux fois plus tard au plus.
node -e "const w=require(process.argv[1]).js.weights;for(const [f,v] of Object.entries(w))console.log(f+'\t'+Math.ceil(v))" "$root/ci/suite-weights.json" > "$work/poids.tsv"

budget() {
  # Budgets ciblés de réception cumulative, distincts des poids de planification.
  # Support a terminé en 883/941 s avant optimisation ; Nationale22 en 237,6 s.
  # Les autres réserves longues sont provisoires après les timeouts observés sur
  # 42891746395, sans retirer de contrôle.
  case "$1" in
    # Carrières Monde sur plusieurs passages (train du 08/12/2026) : coupées au délai par défaut de 180 s sur le runner.
    tests/devenus-passages.cjs|tests/imprevus-carriere.cjs|tests/devenus-club.cjs) echo 900s ;;
    # Carrières coupées au délai par défaut de 180 s, ou trop proches de lui (trains du 08/12/2026).
    tests/prets-pros-carriere.cjs|tests/joker-medical.cjs|tests/joker-medical-saison.cjs|tests/staff-negociation.cjs) echo 900s ;;
    tests/world-worker-season.cjs) echo 1200s ;;
    tests/native-manager-career-worker.cjs) echo 900s ;;
    # Mobilité du manager (ex-tests/manuel) : saison lue dans la sauvegarde générée avant les suites (étape « Générer la sauvegarde de fin de saison »,
    # hors budget ci-contre) : 63 s et 170 s sur runner GitHub (génération : 723 et 943 s), pics 3,25 Go.
    tests/native-manager-career-reverse-offre.cjs|tests/native-manager-career-reverse-saison.cjs) echo 300s ;;
    # Lot 03 (Monde) : saison de 46 semaines jouée jusqu'à la fenêtre de mobilité, puis saison suivante : 1250 s en local sous charge.
    tests/native-academy-integrated-long.cjs) echo 1800s ;;
    # Centre en carrière Monde : trois carrières (Champ, Nationale, Top 14), activation et décisions, plus un jeune des
    # filières recruté de bout en bout (sauvegarde, réouverture) : 55 s puis ~4 min en local sous charge.
    tests/world-academy-centre.cjs) echo 1200s ;; # 25/11/2026 : 223 s en local à vide, dépassé en CI chargée (600 s) ; budget ≈ 5 fois
    tests/native-delegate-transaction06.cjs|tests/native-contextual-integration.cjs) echo 600s ;;
    # Décisions natives et sauvegardes du direct en carrière Monde (une carrière pèse ~20 Mo de sauvegarde) : 314 s et 152 s en local sous charge.
    tests/native-decisions.cjs) echo 600s ;;
    tests/native-presentation-persistence.cjs) echo 420s ;;
    # Candidatures de sélectionneur (07/12/2026) : six carrières courtes, rejeu de journal et 150 graines × 2 saisons
    # de tirages d'offres spontanées : 140 s en local.
    # 24/12/2026 : 303 à 519 s vertes en CI du 20 au 22/12, coupée à 600 s le 24 ; 527 s en local sous charge. Budget ≈ 2 fois, contrôles inchangés.
    tests/selections-candidature.cjs) echo 1200s ;;
    # Amicaux confiés au staff (07/12/2026) : carrière jusqu'à fin août, trois amicaux et reprise du journal coupé : 97 s en
    # local, coupé au délai par défaut (180 s) sur runner chargé.
    tests/amicaux-staff.cjs) echo 600s ;;
    # Choix des adversaires amicaux (08/12/2026) : trois carrières et deux reprises de journal, 115 s en local.
    tests/amicaux-choix.cjs) echo 600s ;;
    # Amicaux au calendrier (07/12/2026) : carrière jusqu'au 15 août, 30 s en local.
    tests/amicaux-calendrier.cjs) echo 420s ;;
    # Direct du match de la sélection (11/12/2026) : carrière jusqu'au jour double, match du club joué une fois puis repris : 196 s en local sous charge.
    tests/selection-direct.cjs) echo 900s ;;
    # Infirmerie de la saison 2 (11/12/2026) : une saison Monde jouée par le moteur puis « Nouvelle saison » : 165 à 203 s en local sous charge.
    tests/infirmerie-saison-suivante.cjs) echo 900s ;;
    # Reprise sans décision (12/12/2026) : une carrière Monde à la semaine, deux rejeux du journal : 107 s en local sous charge.
    tests/infirmerie-reprise-sans-decision.cjs) echo 300s ;;
    # Fenêtre d'achat du promu (30/12/2026) : fin de saison, été vécu deux fois jusqu'à la fermeture puis au premier match, été délégué : 4 min 40 en local.
    tests/fenetre-promu.cjs) echo 900s ;;
    # Archives détaillées (08/12/2026) : six fins de saison Monde (scores posés) et un journal court : 231 s en local.
    tests/archives.cjs) echo 900s ;;
    # Réputation du sélectionneur sans club (07/12/2026) : trois carrières jusqu'à début septembre, 170 s en local.
    tests/selections-reputation.cjs) echo 600s ;;
    # Club > Histoire (07/12/2026) : une saison Monde menée jusqu'au passage de saison (matchs des autres clubs
    # remplacés par des scores fixes), puis deux rejeux du journal ; voir la mesure locale dans la PR.
    tests/histoire-club.cjs) echo 600s ;;
    tests/native-nationale-reduced-bench.cjs|tests/godot-roster-foundation.cjs) echo 300s ;;
    # Lot 01 (Monde) : native-match-talks 779 s sous forte charge locale (deux carrières, plusieurs semaines).
    tests/native-match-talks.cjs) echo 900s ;;
    tests/native-club-support-season.cjs) echo 1200s ;;
    # Lecture pure du modèle : 3 graines × 2 carrières de 14 semaines (avec et sans snapshots) + programme jour par jour :
    # 379 s en local sous charge (30/11/2026).
    tests/model-lecture-pure.cjs) echo 1200s ;;
    tests/native-club-world-worker.cjs) echo 900s ;;
    # Saison Monde complète dans le harnais VM puis next_season par le worker (borne 20 s) : 327 s en local sous charge.
    tests/world-nouvelle-saison-rapide.cjs) echo 900s ;;
    tests/native-club-strategy.cjs) echo 2400s ;; # Monde : saison de 46 semaines jouée jusqu'à next_season (1512 à 1581 s sous charge locale, 1062 à 1456 s en CI sur main ; le job Suites a 50 min)
    # Horloge du direct, prolongations d'une vraie phase finale : presque tout le temps est la saison Monde jouée jusqu'à
    # l'élimination directe (non découpable). CI : 150 s (PR #1536), 176 s (#1531), 181 s coupée (#1534) pour 180 s ;
    # limite de CETTE suite portée à 300 s (03/12/2026), puis à 540 s (06/12/2026) : 188 s sur un runner normal, 282 s de préparation des témoins Monde et coupée
    # à 300 s sur un runner 1,7 fois plus lent (main 47694710293, lot 4) ; contrôles inchangés.
    tests/career-final-fixes-clock-2.cjs) echo 540s ;;
    # 04/12/2026 (accord directeur, PR #1498) : suite neuve, deux carrières Monde préparées (saison en Pro D2 après la descente) puis deux rejeux ;
    # 91 s en local à vide, coupée à 180 s sur le runner (Suites 13/13, run 47334065477) ; limite portée à 300 s, contrôles inchangés.
    tests/aide-relegation-rejeu-main.cjs) echo 300s ;;
    # Version Monde (migration du 13/11) : ~180-200 s en local, aussi sur main ; 180 s par défaut ne suffit plus.
    tests/performance-analysis.cjs) echo 600s ;;
    # Bulletin médical en vraie carrière Monde (coupe d'Europe + entraînement, jour par jour) : ~160 s en local ; 180 s dépassées en CI.
    # 08/12/2026 : coupée à 686 s sur main (run 48138311517, runner lent), 272 s en local ; limite 900 s, contrôles inchangés.
    tests/blessure-bulletin-coupe-monde.cjs) echo 900s ;;
    # 169 s en CI sur 180 (Suites 2/7, run de #947) : au ras du cap.
    tests/club-mail.cjs|tests/presse-rapide-monde.cjs) echo 400s ;;
    # Notes de match + XV type (carrière Monde) : une seule carrière jouée par le pont (4 journées) + deux comparaisons
    # dans le harnais VM, au lieu de 7 carrières et 16 journées : 17 min en CI avant (1031 s, 1074 s de CPU), ~385 s de CPU
    # en local après (2,2 fois moins) donc ~8 min estimées en CI ; budget ≈ 3 fois.
    tests/match-notes.cjs) echo 1400s ;;
    # Règles japonaises (une carrière Monde partagée, six cas) : 81 à 102 s en CI sur 4 runs verts (mesures CD_CPU_PROFILE) ;
    # la limite par défaut de 180 s a déjà été frôlée sous charge ; budget ≈ 3 fois.
    tests/japan-match.cjs) echo 300s ;;
    # Intensité automatique (coup d'envoi, trois carrières Monde) : 47 s en local, 106 s sur le runner (PR #1200) et 180 s dépassées sur la PR #1192 (suite non touchée, runner plus lent) ; budget ≈ 3 fois.
    tests/intensite-auto.cjs) echo 420s ;;
    # Continuer jusqu'au prochain événement et retouches de cohérence : carrières Monde, plus de 180 s sur le runner (délai dépassé en CI sur main, Suites 6/7 et 7/7, après #720 et #722) ; assertions inchangées.
    tests/continuer-evenement-monde.cjs|tests/retouches-coherence.cjs) echo 600s ;;
    # Dilemmes de presse (#727) : carrière Monde, 146 s sur le runner avant la conférence obligatoire (budget ≈ 3 fois : 420 s). Depuis la cadence de 3 à 5 semaines
    # (PR #1421, 30/11/2026), les cinq conférences de l'échantillon demandent ~26 semaines de saison au lieu de ~8 : 171 s -> 690 s en local, même code
    # de test, même charge (4 fois), soit ~590 s sur le runner ; 420 s dépassées deux fois en CI (Suites 10/10). Budget ≈ 2 fois la mesure, les contrôles
    # et les seuils sont inchangés (l'échantillon de cinq conférences est le contrôle).
    # 01/12/2026 : la coupure vue à 1360 s (runner 1,6 fois plus lent) venait du POIDS (680 s), pas du budget : la limite effective est max(budget, 2 × poids).
    # Mesure runner : 925 à 1233 s sur 7 runs de main, médiane 984 s ; poids = médiane + 15 % = 1132 s (ci/suite-weights.json), donc limite 2264 s. Budget inchangé.
    tests/presse-dilemmes-monde.cjs) echo 1200s ;;
    # Récap de la saison passée (30/11/2026) : 5 sous-tests (clubs réussi / raté, deux processus), carrière Monde ; 214 s en local (meilleur de 2 passes : 214 s et 258 s), délai de 180 s dépassé en CI (PR #1423). Délai relevé après mesure : 214 s ; budget ≈ 2,8 fois (runner plus lent), contrôles et seuils inchangés.
    # 01/12/2026 : poids relevé à la mesure runner (403 à 520 s sur 6 runs de main, médiane 415 s, +15 % = 477 s), donc limite effective 954 s (2 × poids) ; une coupure à 600 s avait été vue sur un runner lent.
    tests/season-recap.cjs) echo 600s ;;
    # Noms de compétitions du pack dans les textes générés : carrière Monde, 64 s en local mais 181 s sur le runner (délai de 180 s dépassé sur la PR #1191, suite non touchée) ; budget ≈ 3 fois.
    tests/pack-noms-competitions-textes.cjs) echo 420s ;;
    # Rubrique talents du pack : création de carrières, 179 s sur le runner (délai de 180 s atteint sur la PR #1217, suite non touchée) ; budget ≈ 2 fois.
    tests/pack-talents.cjs) echo 900s ;;
    # Presse rapide (#928) : carrière Monde, 192 s en local sur main (19/11) et délai de 180 s dépassé dans le train 20261118-2307 ; budget ≈ 2 fois.
    tests/presse-rapide-monde.cjs) echo 420s ;;
    # Homme du match par poste : carrière Monde hebdomadaire jusqu'à 150 matchs notés, 135 s en local sous charge.
    tests/homme-du-match-postes.cjs) echo 600s ;;
    # Fiche club : carrière Monde hebdomadaire, 3 journées (293 s en local sous forte charge).
    tests/fiche-club-monde.cjs) echo 600s ;;
    # Rapport adverse : carrière Monde hebdomadaire, 3 + 1 journées et deux réouvertures (65 s en local, 23/11/2026).
    tests/rapport-adverse-monde.cjs) echo 600s ;;
    # Compte rendu en carte : carrière Monde hebdomadaire, 3 + 1 journées et deux réouvertures (67 s en local, 23/11/2026).
    tests/compte-rendu-monde.cjs) echo 600s ;;
    # Humeur des supporters : carrière Monde jouée jusqu'au premier bilan du conseil (3 matchs), 49 s en local (23/11/2026).
    tests/supporters-humeur.cjs) echo 400s ;;
    # Avis du conseil sur le jeu : carrière Monde hebdomadaire jusqu'au premier bilan avec la note du jeu, export et import d'une ancienne sauvegarde (94 s en local, 23/11/2026).
    tests/conseil-jeu.cjs) echo 600s ;;
    # Délégation de la composition au staff : trois carrières Monde hebdomadaires (10 journées déléguées, feuille gardée jusqu'à l'alerte de fatigue, refus), ~5 min en local sous charge.
    tests/delegue-composition-staff.cjs) echo 900s ;;
    # Courbe de niveau (lot 0 notes réalistes) : carrière Monde, 720 matchs complets et 4 000 résultats rapides, 69 s seul en local, 112 s en CI (PR #712, poids 129 = mesure +15 %).
    # 334 s sur main (Tests JavaScript 44443910094) et 420 s dépassées sur la PR #943 (Suites 1/7, run 44447171817) : la phase « rapide » seule
    # (4 x 3 000 matchs) prend 273 s sur le runner lent ; moteur JS seul, sans lien avec le lot. Budget ≈ 2,7 fois main.
    tests/match-rating-curve.cjs) echo 900s ;;
    # Résultats calés sur les vrais championnats (25/11/2026) : banc de courbe dans 6 championnats, 2 400 matchs complets et
    # 6 000 rapides, 181 s en local ; 180 s dépassées en CI (PR #1298, Suites 10/10). Budget ≈ 5 fois.
    tests/match-realite-championnats.cjs) echo 900s ;;
    # Niveau au poste (K2, PR #1351) : titulaires à -15 au poste sur le club 102, ~200 s en local sous charge, 180 s dépassées en CI (Suites 2/10) ; budget ≈ 3 fois, assertions inchangées.
    tests/match-niveau-poste.cjs) echo 600s ;;
    # Pilier faible, 2 000 matchs appariés sortis de match-niveau-poste (27/12/2026) ; budget ≈ 2 fois la mesure en ligne.
    tests/match-niveau-poste-melee.cjs) echo 1200s ;;
    # Outil Monde en fin de saison (#1058) : saison 1 entière validée par le moteur, puis premier match de la saison 2 ;
    # 117 s en local, 180 s dépassées en CI (Suites 6/10). Budget ≈ 3,5 fois.
    # 23/11/2026 : 214 s en local sous charge et 420 s dépassées en CI (PR #1199, Suites 6/10, suite et moteur non touchés) ; budget ≈ 4 fois.
    tests/carriere-monde-fin-de-saison.cjs) echo 900s ;;
    # Analyste vidéo : carrière Monde, 107 s en local sous charge et 180 s dépassées en CI (PR #1199, suite non touchée) ; budget ≈ 4 fois.
    tests/analyste-video.cjs) echo 480s ;;
    # Audit des flux financiers migré en carrière Monde : 13 semaines tracées + contre-épreuve dans un second worker,
    # 85 s en local (20/11/2026) ; budget ≈ 5 fois, comme les autres carrières Monde sans poids mesuré.
    tests/world-finance-flow-audit.cjs) echo 900s ;; # 25/11/2026 : 152 s en local à vide, dépassé en CI chargée (420 s) ; budget ≈ 6 fois
    # Audit des flux sur une saison Monde entière + « Saison suivante » + 3 semaines (intersaison) : 6 min 40 en local sous charge (20/11/2026).
    tests/world-finance-flow-audit-intersaison.cjs) echo 1500s ;;
    # Même suite au rechargement (une graine par suite) : deux carrières Monde hebdomadaires sur 1,5 saison en parallèle (d'une traite et
    # rechargée cinq fois), mémoires du budget vérifiées : 1518 s en local (partie d'une traite 1524 s, rechargée 1108 s ; 8 parties
    # en même temps sur 16 cœurs, 24/11/2026) ; à 1,5 fois plus lent sur un runner, ~2300 s ; le job Suites a 50 min.
    tests/budget-rechargement-2026.cjs|tests/budget-rechargement-7.cjs) echo 2700s ;;
    # Suites Monde de 76 à 131 s (main 44443910094 et PR #943 44447171817), sans limite propre donc à 180 s : même ralentissement du runner ; budget ≈ 2,5-3 fois.
    tests/ai-roster-cycle.cjs|tests/continuer-arrets-saison.cjs|tests/essais-realistes.cjs|tests/reactivite-projection-rapide-semaines.cjs|tests/reactivite-projection-verification-direct.cjs|tests/sauvegarde-journal-plantage-monde.cjs) echo 300s ;;
    tests/avant-match-donnees.cjs|tests/rencontre.cjs|tests/reactivite-projection-verification-semaines.cjs) echo 360s ;;
    # Chorégraphe (#591, 15/11) : sous-test natif passé au Monde, deux carrières world-champ jouées minute par minute (drapeau éteint puis allumé), 580 s en local sous charge.
    tests/match-choregraphe.cjs) echo 1200s ;;
    # Pont natif en carrière Monde (#828) : deux workers jumeaux, un match délégué, exports de ~20 Mo, sept workers successifs ; 151 s en local avec Godot, 180 s dépassées en CI.
    tests/godot-engine.cjs) echo 600s ;;
    # Pilotage du match (#912) : carrière Monde + 11 séries de 160 matchs rejoués, 125-150 s en local ; 180 s dépassées en CI.
    # Arrêts de jeu (PR #1216) : carrière Monde + séries de matchs, 86 s en local, 180 s dépassées en CI (Suites 9/10) ; budget ≈ 5 fois.
    # 480 matchs par réglage au lieu de 160 (remplaçants K3, 28/11) : 168 s en CI pour 160 (run 46127960110), ≈ 500 s attendues ;
    # budget ≈ 2,4 fois, assertions et seuils inchangés.
    tests/match-arrets.cjs) echo 1200s ;;
    # 192 matchs × 25 variantes (élargi de 24 matchs, accord de Léo du 27/11) : 85 s pour 24 matchs en CI (run 46128180494),
    # soit ≈ 680 s attendues ; budget ≈ 2,2 fois, assertions et seuils inchangés.
    tests/match-consignes-direct.cjs) echo 1500s ;;
    # 23/11/2026 : 323 s en local sur main, 352 s avec les arrêts de jeu (PR #1216) ; 480 s dépassées en CI (Suites 1/10) ; budget ≈ 2,5 fois.
    # 27/11/2026 : aile faible sur 1000 matchs (accord de Léo) : 520 s en local à vide ; 900 s ne laissaient plus que 1,7 fois ; budget ≈ 3 fois.
    tests/match-pilotage.cjs) echo 1500s ;;
    # Équilibre des consignes (07/12/2026) : carrière Monde + 8 séries de 48 matchs, ~150 s en local ; budget ≈ 3 fois.
    tests/match-equilibre-consignes.cjs) echo 480s ;;
    # Qualités des joueurs dans le match (08/12/2026) : carrière Monde + 7 séries de 40 matchs, ~120 s en local ; budget ≈ 3 fois.
    tests/match-notes-effets.cjs) echo 480s ;;
    # Cris à un joueur et permutation des ailes (idée FM27 n° 34) : carrière Monde + 5 séries de 300 matchs, ~150 s en local.
    tests/match-cris-joueur.cjs) echo 480s ;;
    # Dilemmes rugby (#925, 18/11/2026) : la presse rapide en carrière Monde passe de 149 à 172 s en local (commotions, doublons, relâchement
    # calculés chaque jour) ; 180 s dépassées en CI. Même cause pour le test de charge natif (71 s en local, 180 s dépassées sur le runner).
    tests/presse-rapide-monde.cjs|tests/v63-2-stress-native.cjs) echo 420s ;;
    # Zones de classement (montées, maintiens, Japon) : 179 s en CI sur main (Tests JavaScript 44770921709, 20/11/2026), 100 s en local ;
    # 180 s dépassées sur la PR #1057 (102 s en local). Au ras du cap par défaut ; budget ≈ 2 fois.
    tests/world-zones-classement.cjs) echo 360s ;;
    # Phases finales (tableau projeté) : saison Monde entière jouée semaine par semaine, tableau comparé aux affiches ; 385 s en local.
    tests/phases.cjs) echo 1200s ;;
    # Fautes par poste (#2017) : deux carrières Monde, 200 matchs chacune remis au même état avant chaque match ; environ 3 min en local.
    tests/fautes-par-poste.cjs) echo 900s ;;
    # Cartons réalistes (#912) : carrière Monde + 80 matchs rejoués, ~90 s en local.
    tests/cartons-realistes.cjs) echo 420s ;;
    # Pénalité jouée à la main : 148 s de poids, au ras du cap de 180 s ; le crochet du pilotage dans skill() coûte ~5-10 % (#912).
    tests/match-penalite-main.cjs) echo 300s ;;
    # Fluidité des commandes (#711) : six carrières Monde au worker, 129 s de sous-tests + création ; 180 s dépassées en CI (PR #716).
    tests/vitesse-commandes-monde.cjs) echo 420s ;;
    # Effets des matchs simulés (#1585, mesure du suivi de loin) : carrière Monde, 8 semaines ; 102 s en local, 180 s dépassées en CI (PR #1590 et #1593, suite non touchée, runner lent) ; budget ≈ 4 fois, mesure, tolérance et référence inchangées.
    # (405 s relevées en CI le 07/12 sur une limite de 420 s : marge portée à 600 s ; mesure inchangée.)
    tests/effets-simules-mesure.cjs) echo 600s ;;
    # Effets des sélections simulées (F2, #1608) : sélectionneur seul d'une saison jouée jour par jour jusqu'au 31/03 (242 camps), 538 s en local ; 180 s dépassées en CI (Suites 7/17). Budget ≈ 3 fois la mesure ; contrôles et seuils inchangés.
    # 24/12/2026 : 755 à 1266 s vertes en CI du 20 au 23/12, coupée à 2000 s le 24 ; budget ≈ 2,5 fois la plus longue, contrôles inchangés.
    tests/selections-effets-simules.cjs) echo 3000s ;;
    # Conversations avec les joueurs (#1587, #1601) : carrière Monde, 75 s en local (même mesure sur main et sur la PR F2 #1608) ; 180 s dépassées deux fois en CI sur la PR #1608 (Suites 1/17, runner lent). Budget ≈ 5 fois ; contrôles inchangés.
    # 24/12/2026 : 206 à 371 s vertes en CI du 20 au 22/12 ; budget ≈ 2 fois.
    tests/conversations.cjs) echo 800s ;;
    # Réunion du groupe (lot 6, 07/12) : une carrière Monde remise neuf fois au même point par import, ~2 min en local ; budget ≈ 3 fois.
    tests/conversations-groupe.cjs) echo 420s ;;
    # Sélectionneur seul, été et nomination : ~64 s en local, coupée à 180 s (code 124) en CI (#1570, #1612), runner lent ; suite et mesures inchangées, budget ≈ 6 fois.
    tests/selectionneur-seul-ete-nomination.cjs) echo 420s ;;
    # Reprise Monde de secours (adaptation) et renvoi multiplex au sifflet : ~70 s et ~66 s en local, coupées à 180 s (code 124) en CI (#1570, #1608, #1612), runner lent ; suites et mesures inchangées, budget ≈ 6 fois.
    tests/reprise-monde-secours-adaptation.cjs|tests/match-renvoi-multiplex-sifflet.cjs) echo 420s ;;
    # Délais de 180 s vus ou frôlés en CI le 07/12 (PR #1608, #1611) : selectionneur-ete-anciennes coupée (~52 s en local) ; match-renvoi-multiplex-ancien 110 s, reprise-base-dettes-monde 126 s, career-slots-memoire-continuer 129 s, transfert-ancienne-offre-continuer 120 s passées de justesse ; suites et mesures inchangées, budget 420 s.
    tests/selectionneur-ete-anciennes.cjs|tests/match-renvoi-multiplex-ancien.cjs|tests/reprise-base-dettes-monde.cjs|tests/career-slots-memoire-continuer.cjs|tests/transfert-ancienne-offre-continuer.cjs) echo 420s ;;
    # Mémoire des projections par domaine : trois carrières Monde successives (avec vérification, sans mémoire, avec), ~165 s en local chargé.
    tests/memo-projection-monde.cjs) echo 600s ;;
    # Stats réalistes de la fiche (4 journées Monde ; le défaut était 26 par erreur, d'où le dépassement de 900 s) : 285 s de CPU en local, ~5-7 min en CI.
    tests/stats-fiche-joueur.cjs) echo 900s ;;
    # Carrière Monde jusqu'au premier match d'un club de League One : 73-98 s en CI sur main (3x de réserve).
    tests/japan-quota-card-return.cjs) echo 300s ;;
    # Version CI : Nationale mondiale jusqu'à la semaine 14 (fenêtre de transferts de la semaine 13), ~390 s en local ;
    # la version complète (58 clubs, 3 saisons) vit dans club-intelligence-measure.yml (CD_STABILITY_FULL=1).
    # starting-salaries : quatre carrières réelles (commun et mondial, drapeau éteint et allumé), 176 s en local.
    tests/world-roster-stability.cjs) echo 900s ;;
    tests/starting-salaries.cjs) echo 600s ;;
    tests/native-press-season.cjs|tests/native-press-personalities-worker.cjs) echo 900s ;;
    # Mesurés aussi sur main (indépendants de la branche) : native-press-worker 220-240 s, potential-evolution-worker 166 s en CI / 196-255 s sous charge locale.
    tests/native-press-worker.cjs) echo 420s ;;
    tests/potential-evolution-worker.cjs) echo 360s ;;
    tests/deepen-staff-native.cjs) echo 1200s ;;
    # Réception locale complète 233 s ; conserve créations, Rooms et refus.
    tests/youth-scout-native.cjs) echo 600s ;;
    tests/youth-matches-worker.cjs) echo 420s ;;
    # Fixtures complètes PASS locales 142/126 s, sans refus précoce.
    tests/world-catalogue-dedup.cjs|tests/world-venue-media.cjs) echo 300s ;;
    tests/career-variation-worker.cjs|tests/management-day-worker.cjs) echo 600s ;;
    # PASS CI 42909005768 : 179,80/159,68 s, marge finie avant le cap 180.
    tests/world-worker.cjs) echo 300s ;;
    # Tests passés au Monde (lot 00) : carrière de 116 clubs, mesurés 200 à 300 s sous charge.
    tests/calendar-worker.cjs|tests/epcr-preparation-worker.cjs|tests/animation-live-cut.cjs) echo 420s ;;
    # Les deux suites Monde peuvent tourner dans des lots différents. Elles se partagent les 900 s historiques.
    tests/deepen-analytics.cjs) echo 900s ;;
    tests/deepen-analytics-monde.cjs) echo 600s ;;
    tests/deepen-analytics-rencontre-monde.cjs) echo 300s ;;
    # L'invitation de rentrée et l'arrêt anticipé se partagent les 180 s historiques.
    tests/native-press-invitations-monde.cjs) echo 120s ;;
    tests/native-press-invitations-arret-monde.cjs) echo 60s ;;
    # Rivalités (carrière Monde, 3 matchs puis changement de saison) : ≈ 86 s en local (08/12/2026), limite ≈ 3,5 fois.
    tests/rivalites.cjs) echo 300s ;;
    # Les deux interclubs Monde se partagent les 180 s historiques de interclub-market.cjs.
    # 10/12/2026 : second parcours (suivre un joueur d'un autre club, seconde carrière Monde) : 88 s en local, coupée à 126 s en CI
    # (run 48533760127) ; limite 300 s, contrôles inchangés.
    tests/interclub-market-monde.cjs) echo 300s ;;
    tests/interclub-market-champ-monde.cjs) echo 60s ;;
    # Lot 03 (Monde) : mesures locales sous charge (créneaux partagés) : lifecycle-native 214 s (8 tests, carrières de ~1 Go de tas),
    # match-direct 370 s (5 tests, 3 carrières), management-france-day-worker 200 s (avant-saison jouée jour par jour) ; assertions inchangées.
    tests/lifecycle-native.cjs|tests/management-france-day-worker.cjs) echo 420s ;;
    tests/match-direct.cjs) echo 600s ;;
    # Fichier personnalisé retiré (#1549) : carrière Monde, match joué, réinstallation. 159 s en CI sur 180 (run 47313000236),
    # coupée à 180 s sur #1533 ; limite 300 s (≈ 1,9 fois), contrôles inchangés.
    tests/pack-repli-monde.cjs) echo 300s ;;
    # Reprise avant le match (#836) : plusieurs carrières Monde rechargées en plein match et matchs rejoués, 83 s en local, 180 s dépassées en CI.
    tests/reprise-avant-match.cjs) echo 600s ;;
    # Ancien journal et dimanche sans séance (#1515) : sélectionneur seul joué jour par jour jusqu'au 3 novembre, puis deux
    # reprises ; 150 s en local.
    # 07/12/2026 : 319 à 584 s sur le runner (6 runs de main et #1617), au ras de 600 s ; limite 1200 s, contrôles inchangés.
    tests/reprise-journal-suspendus-dimanche.cjs) echo 1200s ;;
    # Journal d’avant l’alignement des rôles du staff (#1512) : une vraie partie chargée cinq fois (fixture), 65 s en local.
    tests/reprise-journal-roles-staff.cjs) echo 420s ;;
    # Ancien journal dont un « Continuer » franchit une semaine : carrière Monde jouée jusqu'à une semaine sans match
    # (≈ 5 matchs) puis reprise ; 270 s en local.
    # Recherche prolongée à 90 « Continuer » (K3, 28/11) : 475 s en CI pour 60 sans trouver (run 46127960110) ; budget relevé.
    tests/reprise-ancien-journal-semaine.cjs) echo 1500s ;;
    # Sélectionneur seul (01/12) : trois années complètes (3 nations, 3 graines), jour par jour. Une graine par fichier depuis le
    # 03/12 (mêmes contrôles) : 1036, 894 et 891 s en CI sur main (médianes de 3 runs) ; limite effective 2 × poids (2382, 2056, 2050 s).
    tests/reprise-selectionneur-seul*.cjs) echo 2000s ;;
    # Entrées dans les 22 (#824) : un match Monde complet joué au worker (81 projections) ; 180 s dépassées en CI
    # sur les PR #837 et #841 (17/11) ; assertions inchangées.
    tests/match-zone22.cjs) echo 600s ;;
    # Écrans du match (#1533) : carrières Monde et reprises répétées ; 83 s et 108 s en local, les deux coupées à 180 s en CI
    # (run 47316344583) ; limite 300 s, contrôles inchangés.
    # 07/12/2026 : bilan-validation-monde sortie de cette ligne (coupée à 300 s sur main, voir plus bas).
    tests/reprise-direct-coupures-multiples.cjs) echo 300s ;;
    # Reprise d'un ancien journal et d'une ancienne sauvegarde (#1532) : carrières Monde en fin de saison, reprises rejouées
    # jusqu'à la saison suivante ; coupées à 180 s en CI (run 47519949701). Après partage des carrières préparées : 111 et 58 s
    # en local, 203 et 99 s en CI (run 47528214424). Budget ≈ 2,7 et 3 fois, contrôles inchangés.
    tests/reprise-ancien-journal-decisions.cjs) echo 540s ;;
    tests/reprise-ancienne-sauvegarde-date-passee.cjs) echo 300s ;;
    # Multiplex de la journée (16/11) : trois carrières Monde, matchs joués en direct jusqu'au bout, 234 s en local sous charge.
    # 20/11 : 323 à 362 s en local (barème V3), 600 s dépassées en CI sur main (run 44755683874) et sur la PR #1057 ; budget ≈ 2,5 fois.
    # Fil du multiplex : un coup d'envoi réel, ~100 s sur le PC ; marge trop courte sous 180 s pour un runner lent (voir ci-dessus).
    tests/multiplex-fil.cjs) echo 420s ;;
    tests/multiplex-direct.cjs) echo 900s ;;
    tests/progression-policies.cjs|tests/native-academy-groups.cjs|tests/profile-safety-worker.cjs) echo 420s ;;
    # JIFF en carrière Monde : une carrière world-champ jusqu'aux premières journées de Top 14, ~320 s en local sous charge.
    tests/jiff.cjs) echo 600s ;;
    # Tests migrés en carrière Monde : dépassent le délai par défaut (native-relationships 273 s en local).
    tests/performance-analysis.cjs|tests/native-relationships.cjs|tests/player-population-capacity.cjs) echo 600s ;;
    # Lot 01 (Monde) : mesures locales sous charge, 2 créneaux partagés, 86 à 413 s ; délais doublés, assertions inchangées.
    tests/native-club-meetings.cjs|tests/native-club-meetings-packs.cjs|tests/native-club-support.cjs|tests/native-club-support-medical.cjs|tests/native-club-support-effects.cjs|tests/native-playbook.cjs|tests/native-coach-notes06-pack.cjs|tests/native-manager-career-pack.cjs|tests/native-player-knowledge-worker.cjs|tests/native-position-integration.cjs|tests/native-position-editions.cjs) echo 600s ;;
    tests/native-club-support-training-forecast.cjs) echo 900s ;;
    # Travail du club, « Confié au staff » : carrière Monde, deux séances et une avance au match ; 111 s en local ; budget ≈ 4 fois.
    tests/native-club-support-delegation.cjs) echo 420s ;;
    # Passé au Monde (lot 00), 364 s en CI sous charge (run 43483, Suites 5/7) ; délai de 420 s dépassé sur deux runs de PR, 900 s, assertions inchangées.
    tests/integration-cloud-complete.cjs) echo 900s ;;
    # Presse/recrutement06 en carrière Monde, 172 s seul en local et 180 s dépassé en CI (Suites 5/7) ; 420 s, assertions inchangées.
    tests/native-press-followups06-worker.cjs) echo 420s ;;
    # Programme d'entraînement (séance remplacée, effets) : 51 s en local, 180 s dépassées sur le runner (PR #1200, Suites 7/10) ; intensité automatique : 179,9 s sur 180 au ras du cap. Budget ≈ 2-3 fois, assertions inchangées.
    tests/programme-entrainement.cjs|tests/intensite-auto.cjs) echo 420s ;;
    # Recherche ciblée (carrière Monde, recrutement) : 83 s en local, 180 s dépassées sur le runner (PR #1201, Suites 1/10) ; budget ≈ 5 fois, assertions inchangées.
    tests/recherche-ciblee.cjs) echo 420s ;;
    # Lot 01 (Monde), paquet 3 : deux carrières Monde jouées minute par minute (essai-visible, ~20 min sous charge locale) ; carnet : 358 s.
    tests/match-essai-visible.cjs|tests/native-coach-notes06-worker.cjs) echo 900s ;;
    tests/native-player-knowledge-capacity.cjs) echo 300s ;;
    # Lot 03 (Monde) : 3 tests de 40 à 76 s chacun (3 carrières), 190 s en tout en local sous charge ; délai élargi, assertions inchangées.
    tests/native-academy-appearance-bank.cjs) echo 420s ;;
    # Carrière Monde : création, un match, trois rechargements du profil (~340 s en local).
    tests/sauvegarde-idempotente.cjs) echo 900s ;;
    # Promesses publiques (15/11) : six carrières Monde au worker, 170 s en local sous charge ; saison Monde complète
    # semaine par semaine puis passage à la saison suivante, 330 s en local. Budgets ≈ 2,5 fois.
    tests/presse-promesses-monde.cjs) echo 420s ;;
    tests/presse-promesses-saison.cjs) echo 900s ;;
    # Finitions critiques : deux carrières Monde (création + un match, ~260 s en local sous charge) ; budget ≈ 3 fois.
    tests/finitions-critiques.cjs) echo 900s ;;
    # Feuille incomplète : appel d'un espoir (#726), carrières Monde jouées sur plusieurs journées ; 398 s en local sous charge (CI : suite 7/7, 180 s dépassées) ; budget ≈ 3 fois.
    tests/feuille-espoirs.cjs) echo 1200s ;;
    # Réactivité du moteur (lot 19) : deux carrières Monde par test (projection d'avant et par sections), 130 à 170 s
    # mesurées ; 180 s dépassées au hasard en CI le 16/11 (#788, #790, #796, #801). Budget ≈ 3 fois, assertions inchangées.
    tests/reactivite-projection-verification.cjs|tests/reactivite-projection-rapide.cjs|tests/reactivite-projection-decisions.cjs) echo 540s ;;
    # Presse rapide Monde (#928) : carrière Monde + matchs joués au worker, 194 s de mur sur main (Tests JavaScript 44419838338) et 180 s dépassées sur main (44413663397, 44404301884) comme sur la PR #943 ; limite par défaut trop juste, sans lien avec le lot. Budget ≈ 3 fois, assertions inchangées.
    tests/presse-rapide-monde.cjs) echo 540s ;;
    # Courrier du club (carrière Monde, plusieurs semaines) : 136-140 s sur main (runs 44419838338, 44424700419), 3 à 4 fois sous la limite
    # de 180 s seulement ; sur la PR #943 le même shard tourne ~1,5 fois plus lentement (finitions-critiques 179 s contre 123-129 s,
    # lifecycle-native 210 s contre 141 s), d'où 180 s dépassées. Bonus de fin de match : 150 s sur main. Budget ≈ 3 fois, assertions inchangées.
    tests/club-mail.cjs|tests/bonus-fin-de-match.cjs) echo 420s ;;
    # Suites Monde de 100 à 106 s sur main (mesures CD_CPU_PROFILE), exposées au même ralentissement du runner ; budget ≈ 3 fois.
    tests/arbitre-veille.cjs|tests/plan-adverse.cjs|tests/world-reprise-preparation.cjs|tests/club-mail-enseignements.cjs|tests/world-championnats-suivis.cjs) echo 300s ;;
    # Protocole commotion (carrière Monde, HIA en match puis repos jour par jour) : moteur JS seul, sans lien avec le lot du match 3D ;
    # 180 s dépassées sur la PR #943 (Suites 5/7, run 44436008167) avec le runner ~1,5 fois plus lent. Budget ≈ 3 fois, assertions inchangées.
    tests/commotion-hia.cjs) echo 420s ;;
    # Incidents de match (blessures, saignements, choix du manager) : carrière Monde, deux matchs rejoués minute par
    # minute puis un direct au worker ; 36 s en local. Budget ≈ 8 fois, comme les autres suites Monde du match.
    tests/incidents-match.cjs) echo 300s ;;
    # Vente de joueurs (carrière Monde) : trois carrières jouées sur plusieurs semaines, dont deux mesures de clôture
    # (hebdomadaire et journalière) ; 237 à 281 s en local. Depuis le meilleur de 3 mesures de la clôture journalière (#1365) :
    # 538 s en local, 600 s dépassées en CI (Suites 1/10, run 45989747701). Budget ≈ 2,2 fois, assertions et seuils inchangés.
    tests/vente-joueurs.cjs) echo 1200s ;;
    # Calendrier des mutations v2 (#1018) : carrières Monde avancées jusqu'en mai et à la bascule de saison ;
    # 65 à 75 s en local, 180 s dépassées en CI (Suites 10/10, run 44661125959). Budget ≈ 3 fois, assertions inchangées.
    tests/clubs-geres-mutations.cjs|tests/effectif-sans-plancher.cjs|tests/calendrier-mutations.cjs) echo 540s ;;
    # Dernier jour des transferts : deux carrières Monde menées au 1er juillet (≈ 50 s sur le PC de Léo).
    tests/dernier-jour-transferts-carriere.cjs) echo 420s ;;
    # Remplaçants (lot K3) sur 5 sauvegardes Monde figées + carrière recréée : 158 s en local (03/12/2026), 180 s dépassées en CI (PR #1518) ; budget ≈ 3 fois.
    tests/match-remplacants.cjs) echo 480s ;;
    # Suites coupées par le temps sur main le 07/12/2026 (runners ~1,65 fois plus lents, sur fond du ralentissement
    # depuis #1570) ; durées murales des 6 derniers runs de main (47747388245 à 47785210103). Contrôles inchangés.
    # meteo-veille : 128 à 169 s, coupée à 204 s (47774367841).
    tests/meteo-veille.cjs) echo 420s ;;
    # suspendu-purge : 450 à 601 s, coupée à 718 s (47770268460). conseil-fatigue-coherent : 342 à 566 s, coupée à 578 s (47785210103).
    tests/suspendu-purge.cjs|tests/conseil-fatigue-coherent.cjs) echo 1200s ;;
    # Coupées sur 47763505329 (f71c8013b) : bilan-validation-monde 155 à 232 s puis 300 s ;
    # career-slots-memoire-continuer-graine 104 à 135 s puis 180 s ; player-population-seasons 87 à 149 s puis 198 s.
    tests/bilan-validation-monde.cjs) echo 600s ;;
    tests/career-slots-memoire-continuer-graine.cjs|tests/player-population-seasons.cjs) echo 420s ;;
    # Au bord de la coupure le 07/12/2026, contrôles inchangés. conversations-staff : 101 à 116 s, puis 179 s sur 180 (47790123811, #1617).
    tests/conversations-staff.cjs) echo 420s ;;
    # vie-groupe-programme : 176 à 292 s sur 300. avance-jour-differe : 245 à 323 s sur 332 (6 runs de main).
    tests/vie-groupe-programme.cjs|tests/avance-jour-differe.cjs) echo 600s ;;
    # Rejeu du journal et banc v1 : barrage japonais préparé, une partie jouée puis des rejeux ; 81 à 141 s en local
    # (03 et 07/12/2026). reprise-journal-banc-mele-strict : 92 à 98 s en local, coupée à 180 s en CI (Suites 4/17, run
    # 47789903521). Budget ≈ 3 fois, contrôles inchangés.
    tests/reprise-journal-banc-marque.cjs|tests/reprise-journal-banc-mele.cjs|tests/reprise-journal-banc-mele-strict.cjs) echo 420s ;;
    # Composition « Manuel » (carrière Monde) : 96 à 160 s en CI sur le 07/12/2026 selon le runner, coupée à 180 s sur main
    # (run 47895509863, runner 1,6 fois plus lent sur toutes les suites du lot). Budget ≈ 2 fois ce cas, contrôles inchangés.
    tests/feuille-fm.cjs) echo 420s ;;
    # Quatre rencontres Monde jouées en direct : 509 s sur le PC le 08/12/2026 ; budget large pour un runner lent.
    tests/finisseurs.cjs) echo 1200s ;;
    # Club créé (08/12/2026) : trois carrières Monde dont une descente puis une montée (430 s en local sous charge).
    tests/club-cree.cjs) echo 900s ;;
    # Club créé, saison entière jouée puis relue à l’écran (1065 s en local sous charge).
    tests/club-cree-saison.cjs) echo 2400s ;;
    # Intitulés de staff (08/12/2026) : quatre carrières Monde dont une partie jouée 16 matchs avec toutes les réponses
    # balayées ; 664 s en local sous charge, coupée à 180 s en CI. Budget ≈ 2 fois la mesure, contrôles inchangés.
    # 24/12/2026 : 947 à 1405 s vertes en CI du 20 au 22/12, coupée à 1528 s le 24 ; contrôles inchangés.
    tests/staff-intitules-anterieurs.cjs) echo 2700s ;;
    *) echo 900s ;; # Défaut relevé de 180 à 900 s (08/12/2026, accord du directeur) : durée de contrôle seulement.
  esac
}

run_one() {
  local test="$1" work="$CD_SHARD_WORK" name limit start code verdict log
  name="$(basename "$test")"
  log="$work/logs/$name.log"
  limit="$(budget "$test")"
  local poids
  poids="$(awk -F'\t' -v f="$test" '$1==f{print $2; exit}' "$work/poids.tsv")"
  (( ${poids:-0} * 2 > ${limit%s} )) && limit="$(( poids * 2 ))s"
  limit="$(( ${limit%s} * budget_pct / 100 ))s"
  touch "$work/running/$name"
  # TMPDIR propre à la suite (sous-shell de run_one) : supprimé après la suite, même en cas d'échec ou de délai.
  local suite_tmp
  suite_tmp="$(cd_suite_tmp_new "$work")"
  export TMPDIR="$suite_tmp"
  cd_feuille_harnais "$test"
  start=$SECONDS
  local t0 timer=()
  t0="$(date +%s%N)"
  [[ -x /usr/bin/time ]] && timer=(/usr/bin/time -f "CD_CPU_PROFILE suite=$test user_s=%U system_s=%S wall_s=%e cpu_pct=%P max_rss_kb=%M")
  if timeout --signal=TERM --kill-after=10s "$limit" "${timer[@]}" node "$test" > "$log" 2>&1; then
    code=0; verdict=OK
  else
    code=$?; verdict="ECHEC ($code)"
  fi
  local elapsed=$((SECONDS-start)) t1
  if [[ ${#timer[@]} -eq 0 ]]; then
    t1="$(date +%s%N)"
    printf 'CD_CPU_PROFILE suite=%s wall_s=%d.%02d\n' "$test" $(( (t1-t0)/1000000000 )) $(( (t1-t0)/10000000%100 )) >> "$log"
  fi
  rm -f "$work/running/$name"
  cd_suite_tmp_drop "$suite_tmp"
  {
    flock 9
    echo "::group::$test"
    cat "$log"
    if [[ $code -eq 0 ]]; then
      echo "PASS $test ($elapsed s)"
    else
      echo "::error file=$test::Échec ou délai dépassé (code $code, durée $elapsed s, limite $limit)"
    fi
    echo "::endgroup::"
    echo "| $test | $verdict | $elapsed s |" >> "$work/results.md"
  } 9> "$work/print.lock"
  rm -f "$log"
}
export -f run_one budget cd_suite_tmp_new cd_suite_tmp_drop cd_feuille_harnais

# Les dernières suites en cours restent visibles dans les annotations même si le runner
# est interrompu avant le résumé final.
interrupted() {
  for f in "$work"/running/*; do
    [[ -e "$f" ]] && printf '::error file=tests/%s::Interruption %s pendant la suite tests/%s\n' "$(basename "$f")" "$1" "$(basename "$f")"
  done
  exit "$2"
}
trap 'interrupted SIGTERM 143' TERM
trap 'interrupted SIGINT 130' INT
# (la sortie « exit » de interrupted déclenche le trap EXIT : cleanup)

# Mémoire réservée (Mo) et exclusivité (1/0) par suite, dans l'ordre de la liste.
mapfile -t plan < <(node -e '
  const fs = require("node:fs");
  const { memoryOf, isExclusive } = require(process.argv[1] + "/ci/shard-tests.cjs");
  for (const f of fs.readFileSync(process.argv[2], "utf8").split("\n").filter(Boolean))
    console.log(memoryOf(f) + " " + (isExclusive(f) ? 1 : 0));
' "$root" "$list")
mems=(); excl=()
for line in "${plan[@]}"; do mems+=("${line% *}"); excl+=("${line#* }"); done
excl_cap="$(node -p 'require(process.argv[1]).EXCLUSIVE_CAP' "$root/ci/ci-jobs.cjs")"
mem_budget="${CD_SHARD_MEMORY_MB:-$(node -p 'require(process.argv[1]).memory?.budget_mb || 12288' "$root/ci/suite-weights.json")}"
[[ "$mem_budget" =~ ^[1-9][0-9]*$ && "$excl_cap" =~ ^[1-9]$ && "${#mems[@]}" -eq "${#suites[@]}" ]] ||
  { echo "Budget mémoire ou réservations invalides" >&2; exit 2; }

# Ordonnanceur : au plus $parallel suites, au plus $excl_cap dès qu'une exclusive tourne,
# somme des réservations ≤ $mem_budget.
declare -A pid_mem=() pid_excl=()
declare -a pending=("${!suites[@]}")
used=0
peak=0
while (( ${#pending[@]} > 0 || ${#pid_mem[@]} > 0 )); do
  while (( ${#pending[@]} > 0 && ${#pid_mem[@]} < parallel )); do
    pick=-1
    for k in "${!pending[@]}"; do
      i="${pending[$k]}"
      running_excl=0
      for p in "${!pid_excl[@]}"; do (( pid_excl[$p] )) && running_excl=1; done
      if (( excl[i] || running_excl )) && (( ${#pid_mem[@]} + 1 > excl_cap )); then continue; fi
      if (( used + mems[i] <= mem_budget || ${#pid_mem[@]} == 0 )); then pick=$k; break; fi
    done
    (( pick >= 0 )) || break
    i="${pending[$pick]}"
    unset 'pending[pick]'
    pending=("${pending[@]}")
    run_one "${suites[$i]}" &
    pid_mem[$!]="${mems[$i]}"
    pid_excl[$!]="${excl[$i]}"
    used=$(( used + mems[i] ))
    (( used > peak )) && peak=$used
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
executed="$(wc -l < "$work/results.md")"
failures="$(grep -c '| ECHEC' "$work/results.md" || true)"
total="$(find tests -maxdepth 1 -name '*.cjs' ! -name 'harness.cjs' | wc -l)"
{
  echo "### $title : $executed suites sur $total ($parallel en parallèle, $excl_cap si exclusive, mémoire réservée max $peak/$mem_budget Mo, délais $budget_pct %)"
  echo "| Suite | Résultat | Durée |"
  echo "| --- | --- | --- |"
  cat "$work/results.md"
  echo ""
  echo "**Échecs : $failures**"
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
[[ "$failures" -eq 0 && "$executed" -eq "${#suites[@]}" ]]
