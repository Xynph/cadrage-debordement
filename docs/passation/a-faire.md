# Backlog priorisé

Chaque item donne le contexte, les fichiers utiles et le critère de fin. Priorités : **P0** à faire en premier (état de `main`), **P1** important, **P2** utile, **P3** si le temps le permet. Respecter [regles-du-createur.md](regles-du-createur.md) : une PR courte par chantier, vérificateur GO avant tout « c'est fait », aucun seuil abaissé, aucun choix visuel nouveau sans options.

Rappel d'économie : un chantier = une conversation ou un agent ; en cas de lot multi-écrans, faire d'abord l'inventaire par l'agent `eclaireur`.

## P0 — Remettre et garder `main` vert

### P0-1. Contrôler l'état de `main` et des PR en vol
- Contexte : au moment de la passation, #1350, #1362 et #1365 avaient la fusion auto armée et leur CI tournait ; la batterie de `main` sur #1363 était en cours (voir [etat-27-novembre.md](etat-27-novembre.md)).
- Faire : `gh pr list --state open` ; `gh run list --workflow "Tests JavaScript" --branch main --limit 10`. Pour chaque rouge : lire **tous** les jobs en échec (`gh run view <id> --log-failed`), classer chaque suite en (a) défaut du jeu, (b) test périmé, (c) hasard ou lenteur de runner. Corriger dans cet ordre, une PR par famille.
- Désarmer la fusion auto de #908 (`gh pr merge 908 --disable-auto`) : PR hors sujet, en conflit.
- Critère de fin : la dernière batterie programmée de `main` est verte (ou ses rouges sont tous expliqués et corrigés par une PR en cours) ; aucune PR de retour arrière automatique n'est ouverte sans raison.

### P0-2. Vérifier `match-pilotage` et la suite des tests de calage après K2 et K3
- Contexte : `match-pilotage` « attaquer leur aile faible rapporte » est un test à graine fixe au bord de son seuil (voir [moteur-match.md](moteur-match.md)). Avec #1350 les suites `match-realite-championnats`, `match-ia-decisions`, `bonus-fin-de-match`, `match-consignes-direct` ont été touchées.
- Fichiers : `tests/match-pilotage.cjs`, `tests/match-realite-championnats.cjs`, `tests/match-ia-decisions.cjs`, `tests/match-remplacants.cjs`, `tests/match-niveau-poste.cjs`.
- Critère de fin : ces suites sont vertes sur `main`. Si `match-pilotage` est rouge : élargir l'échantillon des séries « faible » à au moins 1 500 matchs, **même seuil de 1 point** (erreur type environ 0,45) ; PR de test sans fusion auto, listée dans [decisions-a-valider.md](decisions-a-valider.md).

## P1 — Famille de tests à rendre verts et fiables

### P1-1. Rouges rares isolés de la batterie Godot
- Suites : `deepen-analytics-real-ui`, `godot-equipe-type`, `godot-preparation-ecran`, `godot-centre-cartes`, `godot-phrases-lot10`, `godot-apres-match`, `godot-survols-club-courbe-rebours`.
- Contexte : rouges un jour sur plusieurs, sans lien avec un changement de code. Cause probable pour `survols-club-courbe-rebours` : l'ancre survolée est libérée pendant l'attente du test (vers la ligne 69), `SCRIPT ERROR: Cannot call method 'get_meta' on a previously freed instance`. Analyse complète dans [solidite-ci.md](solidite-ci.md) section 4.
- Faire : pour chaque suite, relire les journaux des runs rouges (`gh run view <id> --log-failed`, ou `log-reader`), classer (a), (b) ou (c), corriger le jeu pour un vrai défaut (l'attente d'un nœud libéré est souvent un vrai défaut de reconstruction d'écran), figer la graine pour un hasard.
- Critère de fin : 5 batteries programmées consécutives sans rouge sur ces suites.

### P1-2. Marges de temps des suites Godot
- Contexte : `godot-match-temps-forts` démarre parfois 0,1 à 2 min avant la coupure de 45 min du job ; `godot-interface-layout` (de retour en CI avec #1357, poids posé à 200 s, plafond par défaut 300 s) est à surveiller sous le rendu logiciel ; `godot-cris-banc` et les planches du direct restent les suites les plus lourdes.
- Fichiers : `ci/suite-weights.json` (section `godot`), `ci/run-godot-suites.sh` (`suite_limits`), `ci/ci-jobs.cjs`.
- Faire : remesurer les poids sur les 10 à 15 prochains runs programmés verts (`gh run list --event schedule`), rééquilibrer les jobs. Si une suite dépasse son plafond de façon répétée : **mesurer d'abord**, relever la limite seulement avec la mesure en preuve (c'est ce qui a été fait pour `grands-moments`, #1341).
- Critère de fin : aucun job Godot ne dépasse 40 min sur 5 runs ; aucune suite coupée par son plafond.

### P1-3. Rendu du direct en CI (suite de #1355)
- Contexte : en CI le rendu logiciel tourne à environ 1 image par seconde pour l'écran du direct en 1920 et 2560 ; #1355 a supprimé le rendu de la 3D cachée sous l'écran 2D (12 images par seconde en pause, 4 en match lancé). Toutes les suites du direct en bénéficient mais restent lentes.
- Fichiers : `native/godot/live_view.gd`, `native/godot/ui/`, suites `tests/godot-planche-*`, `godot-cris-banc`, `godot-match-*`.
- Faire : mesurer où va le temps d'une image du direct (profil CI), réduire le coût sans changer l'apparence ni les chiffres ; les attentes des tests restent en temps réel, jamais en images.
- Critère de fin : durée de `godot-cris-banc` et des planches du direct divisée par deux sur CI, sans changement visuel (vérificateur sur film).

### P1-4. Tests qui dépendent d'une graine
- Contexte : `match-liaison-monde` est désormais scripté (#1352), mais `godot-planche-*` jouent la graine 3 (carton à la 5e minute), et `match-essai-visible` n'exerce plus de plan « essai de pénalité » depuis #1356 (graines 7 et 1000).
- Faire : pour chaque test, vérifier qu'il reste vert sur 3 graines et rouge si on casse la fonction ; remplacer une graine dont le plan n'est plus exercé par une graine qui l'exerce (même contrôle, même seuil), avec accord (liste dans [decisions-a-valider.md](decisions-a-valider.md)).
- Critère de fin : liste des tests à graine fixe dans `docs/` avec la graine, ce qu'elle doit produire, et le test qui le vérifie.

### P1-5. Anciens tests exclus de la CI (`CD_MODES_HERITES`)
- Contexte : des tests sur l'ancien mode France sont exclus de la CI (`ci/legacy-modes.cjs`). `godot-interface-layout` a été migrée (#1357) ; le reste est à migrer vers le Monde ou à supprimer (suppression : demander au créateur).
- Faire : `node ci/legacy-modes.cjs list` (ou lire le fichier), proposer migrer / supprimer pour chaque test, migrer ceux qui protègent un écran vivant.
- Critère de fin : liste de décision dans [decisions-a-valider.md](decisions-a-valider.md) et migrations faites pour les évidentes.
- **Dette notée (décision du directeur, 02/12/2026)** : écran Effectif remplacé par #1023, contrôles du dossier joueur, des filtres et de la comparaison de `tests/godot-gestion-carnet` à réécrire sur le nouvel écran. La suite reste hors CI telle quelle (drapeau gardé, rien retiré) : elle plante sur `ProfileScroll` et ne quitte pas. Couverture existante en CI : dossier joueur (`godot-fiche-joueur`, `godot-panneaux-effectif`), filtres et tri (`godot-effectif-da`), comparaison (`godot-comparateur-joueurs`, ouverture depuis l'Effectif comprise). **Non couvert** : la navigation au clavier (Tab) vers les filtres de l'Effectif et ses commandes.
- **Dette notée (décision du directeur, 02/12/2026)** : `tests/godot-staff-decisions` : test périmé (le staff s'ouvre « Par service » depuis #1192, liste `StaffClub` seulement après « Tout le staff » ; accord « 12 pénalités » depuis #1372) et ancien mode (`CD_MODES_HERITES`), laissée hors CI telle quelle (décision du directeur, 02/12/2026), aucun contrôle retiré ; la vue « Par service » est couverte en CI par `tests/godot-club-da` (carrière Monde).
- **Dette notée (décision du directeur, 02/12/2026)** : `godot-guide-context` attend une bulle automatique sur des écrans chargés (Centre, Recrutement à 1280 × 720) où le jeu ne met volontairement qu'une invitation (eb3c1beb3 du 13/11, puis #1292) ; suite hors CI telle quelle (décision du directeur, 02/12/2026). Elle teste aussi la classe de base `guide/coach_guide.gd` (env `CD_GODOT_GUIDE_MODULE_TEST=1`) et non le coach du jeu (`coach_canvas.gd`) : seuls ses contrôles du profil (`guide_profile.gd`), des textes (`guide_content.gd`) et de l'export portent sur du code tel que le joueur le subit.
  - Contrôles de cette suite sans couverture ailleurs en CI (relevé du 02/12/2026 par recherche de libellés et de comportements dans les suites guide, Gabi, premiers pas et finitions ; une couverture indirecte a pu échapper) :
    - profil `guide.json` : ancien format v1 relu sans perdre les préférences, champs `seen` / `events` complétés, valeurs inconnues, en double ou trop longues refusées, fichier illisible conservé avec erreur visible (le refus d'écriture, lui, est couvert : `godot-atomic-file`, `godot-guide-integration`) ;
    - bulle automatique et navigation : elle remplace celle de l'écran précédent sans redire l'ancienne phrase, pas de relecture au rafraîchissement, retour sur un écran déjà vu sans nouvelle bulle (rechargement compris), premières visites enregistrées sur disque, visite guidée ou aide ouverte à la main conservée ;
    - première visite non consommée : fenêtre de confirmation, attente du moteur, erreur d'interface, carrière absente, route inconnue, direct en cours (en CI, seulement l'aide demandée pendant le direct) ; rien d'automatique quand Gabi est coupé (en CI : bandeau vide, `godot-gabi-bandeau`) ;
    - annonces de décision : prévision négative, contre-offre et réponse échouée silencieuses, signature, caisse dans le rouge et passage de saison annoncés une seule fois (y compris après redémarrage), vraie signature annoncée après la notice (en CI, seulement le ton et les gestes associés : `godot-gabi-mixamo`) ;
    - divers : 15 étapes de la visite guidée, aide propre à chacune des 23 routes (en CI : longueur des répliques seulement), bulle lisible sans son en mode muet, échec d'écriture sans répétition de bulles.
  - Couvert ailleurs : export carrière / RNG inchangé et erreur d'écriture visible (`godot-guide-integration`), limite d'une bulle spontanée par jour (`godot-gabi-bandeau`), pas de bulle d'office sur la composition (`godot-finitions`).
  - Soupçon « première visite du Centre comptée alors que la bulle se referme » : non reproduit avec le coach du jeu (carrière Monde, la bulle du bandeau reste ouverte). Le même défaut existe en revanche sur l'écran de création à sa première ouverture (le moteur est interrogé, la bulle se referme et ne revient plus) ; non corrigé à ce jour : deux chemins (blocage par le moteur, évitement faute de place), brouillon incomplet sur la branche locale `claude/ci-guide-visite-20261202`.
- **Dette notée (décision du directeur, 02/12/2026)** : `godot-guide-layout` : teste la classe de base `guide/coach_guide.gd` (env `CD_GODOT_GUIDE_MODULE_TEST=1`) que le joueur ne voit pas (en carrière Gabi passe par le bandeau, `coach_canvas.gd`) ; laissée hors CI avec son drapeau (décision du directeur, 02/12/2026) ; la correction proposée en #1464 n'avait aucun effet visible, PR fermée.
- **Dette à rembourser : placement de Gabi non vérifié (constat du 02/12/2026)** : dans `godot-guide-integration` (coach du jeu), **96 des 108 contrôles de placement** (« Coach hors du accès aux paramètres », « Coach dans l'espace de travail ») **sont creux** : guide replié, ils mesurent le cadre de `app.coach`, 140 × 34, où rien n'est peint (en carrière, Gabi est dans le bandeau du haut). Ils restent verts même si ce que le joueur voit de Gabi recouvre autre chose.
  - Pour les rendre réels : mesurer ce qui est peint, c'est-à-dire la zone du bandeau (`_bandeau`, nœud `GabiBandeau` posé par `ui/immersive08/shell_barre.gd`, disposé par `ui/immersive08/coach_bandeau.gd`, `_disposer_bandeau`) et, quand elle est ouverte, la bulle (`_bulle`) ; voir aussi `ui/immersive08/coach_canvas.gd` (Création et Packs). La comparer au bouton Réglages et à l'espace de travail, refuser un rectangle vide ou invisible, et prouver un rouge en déplaçant Gabi sur le bouton.
  - La suite est coupée en deux depuis le 02/12/2026 (accord de Léo via le directeur), limite de 150 s inchangée : `godot-guide-integration` et `godot-guide-integration-2` (graine du moteur figée à 3 dans la seconde, `CD_INTEGRATION_GRAINE` pour en essayer d'autres : sans elle son nombre de contrôles varie avec les rendez-vous tirés par le match). Le découpage ne corrige pas cette dette.
- **Corrigé (02/12/2026)** : « Aide du coach » et F1 ouvrent l'aide pendant la mesure de la machine (`league_benchmark` ne retient plus une demande explicite, `coach_guide._blocked`) ; état d'attente forcé dans `godot-guide-integration-2`.
- **Dette notée (décision du directeur, 02/12/2026)** : `tests/rg27-night-navigation` : hors CI (`CD_MODES_HERITES`) ; test périmé : « Bonne piste ouverte sans homonyme » (le clic ouvre la fiche complète depuis #1013, décision de Léo du 19/11 : `navigation_controller.gd` ~718-727) et « aucune commande métier ou lecture worker » (lecture `club_sheet` ajoutée le 14/11, c8c142630, `club_sheet_canvas.gd:113`) ; laissée hors CI telle quelle (décision du directeur, 02/12/2026).

- **Dette notée (décision du directeur, 02/12/2026), portées de `godot-immersive08` restées hors CI** : `champ` et `champ-compact` sont branchées (`tests/godot-immersive08-champ*.cjs`, batterie programmée, ≈ 2,7 min en local, 3,5 à 5,5 min de runner). **`japan` et `japan-d2`** sont adaptées et vertes en local (≈ 7 min à elles deux) mais non branchées : les quatre ensemble porteraient la charge d'un job Godot à ≈ 43,7 min pour un délai d'étape de 45 min (à brancher après un découpage ou un autre lot, sans relever le délai ; le parcours exige +4 semaines par « Continuer »). **`nationale` et `pacific`** non adaptées : elles forcent un ancien mode et leurs contrôles demandent des décisions (illustration de tunnel de l'ancien écran de création, libellé dans la carte à 720p, mention de provenance, édition et catalogue anciens, « catalogue par défaut Pacifique », échecs Presse / Bureau / préparation non diagnostiqués ; mesure faite avant #1453 et #1457, à revérifier).

## P1 — Moteur de match (réalisme)

Source détaillée : [moteur-match.md](moteur-match.md). Toujours : calage réel par championnat tenu (favori, matchs serrés, points, essais), une PR par lot, chiffres avant/après dans la PR, jamais l'effet exact montré au joueur.

### P1-6. Remontées tardives par championnat
- **Mesuré le 25/12/2026** ([mesure](../realisme-matchs-20261225.md), 3 saisons) : 15 à 19 % selon la série, sous la cible ; trop peu de cas pour juger chaque championnat. Rien changé, options à trancher par Léo.
- **Fait le 25/12/2026** ([mesure](../remontees-tardives-20261225.md), option B, 6 saisons par série) : 19 à 20 % en réalité avant, 22 à 23 % maintenant (marge ±1,3). Reste, si Léo le veut : URC 27 %, Pro D2 19 %.
- Contexte : mené de 11 à 14 points à la 75e puis écart ≤ 7 à la fin : 34 % en saison Monde avant #1356 pour une cible de 20 à 25 %. Depuis #1356 : 16,9 % sur main, 20,9 % avec K3 (2 × 600 matchs Top 14 en IA contre IA). Pas refait pour tous les championnats.
- Fichiers : `dist/rugby.js`, `dist/opposition.js` (défense regroupée en fin de match), `scripts/mesure-essais-monde.cjs`, scripts de calage décrits dans [moteur-match.md](moteur-match.md).
- Critère de fin : tableau « remontées tardives » pour Top 14, Premiership, URC, Pro D2, Super Rugby, Japon sur 6 saisons Monde, tous dans 20 à 25 % (ou écart justifié) ; `match-realite-championnats` vert.

### P1-7. Matchs serrés par championnat (URC et autres)
- **Mesuré le 25/12/2026** ([mesure](../realisme-matchs-20261225.md)) : 36 % sur l'ensemble ; Premiership, Pro D2, Super Rugby et Japon à moins de 3 points du réel. À revoir : Top 14 35,5 et URC 36,1.
- Contexte : Top 14 ≈ 40 % (tenu) ; URC 34 à 38,8 % pour un réel de 41 % ; Japon 29,6 à 34,9 % (réel 30). À re-mesurer à chaque lot du moteur.
- Critère de fin : tous les championnats à ±3 points du réel sur 6 saisons.

### P1-8. Cartons jaunes en baisse d'environ 15 % : à examiner
- **Fait le 25/12/2026** ([mesure](../realisme-matchs-20261225.md)) : 1,09 jaune par match, remonté à 1,24.
- Contexte : l'anomalie 11 donnait 1,8 jaune par match pour un réel de 1,1 à 1,5 ; une baisse d'environ 15 % a été signalée après les derniers lots de lois (valeur non rejouée dans cette passation).
- Fichiers : `dist/rugby.js` (fautes, cartons), `tests/cartons-realistes.cjs`, `tests/incidents-match.cjs`.
- Critère de fin : mesure sur 150 matchs par championnat ; si on passe sous 1,1 par match, remonter ; sinon documenter.

### P1-9. Restes de la liste d'anomalies (`ANOMALIES.md` du chantier)
- **Avancé le 25/12/2026** ([mesure](../realisme-matchs-20261225.md)) : récit relu sur 150 matchs sans incohérence ; mêlées à 11,9 ; renvois aux 22 m et sur la ligne 1,9 → 2,9. Restent les divers rares.
- Fautes de main et avantage : fait en partie (#1308, #1353) ; **relancer l'audit du journal sur 150 matchs** (cohérence de l'avantage, deux récupérations de suite sans course racontée, renvoi repris par l'équipe qui botte) pour confirmer qu'il ne reste rien.
- Mêlées et lois secondaires : mêlées un peu rares (10 pour un réel de 12 à 15), renvois aux 22 m rares (0,8 pour un réel d'environ 3), mauls hors touche-pénalité (aucun), possessions très courtes (65 % s'arrêtent après une action).
- Divers rares : 9e remplacement, talonneur remplacé par un ailier (K3 l'a traité côté IA : à confirmer), joueur sorti qui revient remplacer un blessé (peut être légal), mi-temps qui déborde jusqu'à 5 min.
- Critère de fin : audit relancé, tableau des restes mis à jour, un lot par famille.

### P1-10. Niveau au poste et remplaçants : suivi
- Contexte : K2 (#1351, fusionnée) et K3 (#1350, en CI). Références mesurées dans [moteur-match.md](moteur-match.md). Restent : ailiers, centres et arrière ont un effet encore faible (à peine −0,4 à −1,6 point à −15 au poste) ; une marge de test étroite (`match-remplacants` 36,7 % pour 35).
- Critère de fin : élargir l'échantillon de `match-remplacants` à même seuil si le test est instable ; mesurer les 6 saisons Monde après fusion des deux.

### P1-11. Sauvegardes : pertes du dernier secours (traité le 25/12/2026)
- Contexte : la branche `claude/atelier-sauvegardes-suites-20261203` du 03/12 n'existe plus ; chaque point a été revérifié sur `main`. Points 3 (en partie) et 9 : #2049 (24/12). Le reste : branche `claude/sauvegardes-pertes-20261225`.
- Règle posée : une sauvegarde précédente ne s'efface que si le fichier qui la remplace contient la **même carrière**. Sinon elle est gardée sous `donnees-precedentes-conservees-*.json`.
- État de chaque point :
  1. (Le défaut décrit n'existait que sur la branche.) Sur `main`, un dossier rangé qui ne partait pas laissait un doublon : il sort maintenant de la liste.
  2. Corrigé : supprimer une copie de la carrière ouverte lui laisse toujours un secours (celui de la copie, ou la copie elle-même). Même cas trouvé avec une sauvegarde nommée identique à la carrière ouverte.
  3. Corrigé : principal absent et secours illisible un instant, le jeu s'arrête sur la récupération au lieu d'un accueil vide.
  4. (La reprise par date n'existait que sur la branche.) Équivalents corrigés sur `main` : profil tenu un instant au lancement, le journal reste en place ; sauvegarde précédente reprise, le journal rend les décisions qui la suivent quand il les a.
  5. Corrigé : disque plein pendant la reprise du journal, l'ancien journal ne quitte plus sa place avant que le nouveau soit écrit.
  6. et 10. Corrigés : rangement ou réouverture coupés à n'importe quel moment, chaque carrière apparaît une seule fois avec son secours (`.rangement-<id>`, `career-slots.cjs`).
  7. Corrigé : principal sans carrière et secours qui en contient une, elle est proposée, puis gardée si le joueur repart de zéro.
  8. Corrigé : le message ne promet plus une sauvegarde qui n'existe pas.
- Tests : `tests/sauvegardes-pertes.cjs` (dont une coupure simulée avant chaque écriture), `tests/sauvegardes-pertes-moteur.cjs`.
- Reste ouvert :
  - Décision de Léo : aucun fichier laissé par une coupure n'est effacé (`donnees.tmp-*`, `donnees-precedentes.rollback-*`, `.preparation-*`, `.remplacee-*`, `.doublon-*`, copies `conservees`). Ils prennent environ 25 Mo chacun. Reposé et confirmé le 25/12/2026 : **on ne les efface pas pour l'instant**, n'ajouter aucun nettoyage ; y revenir demande un nouvel accord.
  - Horloge reculée entre le démarrage du jeu et la pose de son verrou (quelques secondes) : une seconde fenêtre peut croire le verrou abandonné et ouvrir la même carrière. Noter l'heure de démarrage du processus dans le verrou coûterait environ 1 s à chaque lancement sous Windows : non forcé.
  - Corrigé (27/12) : l'accueil dit « Sauvegarde introuvable. » quand le fichier a disparu et « Aucune carrière dans la sauvegarde. » quand il n'en contient plus (`meta.recoveryCause`).
  - Outil extérieur qui remplace un fichier dans une fenêtre étroite : principal remplacé entre la lecture et l'écriture. Non traité.
- Texte à ne pas reprendre tel quel : « Reprendre la dernière sauvegarde lisible ? » promet un ordre que le moteur ne garantit pas.

## P2 — Écrans, charte, résolutions

### P2-1. Audit des écrans non touchés depuis 10 jours
- Contexte : beaucoup d'écrans ont été refaits du 19 au 25/11 (charte, Effectif, survol, couleurs). D'autres n'ont pas été revus.
- Faire : `git log --since=2026-11-17 --name-only -- native/godot/ui` pour lister les fichiers d'écran touchés ; comparer à `docs/carte-code/ECRANS.md` ; les écrans de la carte absents de ce journal sont à auditer. Utiliser l'agent `eclaireur`, puis la commande `/ux-review` ; faire des captures **après** seulement.
- Critère de fin : liste des écrans non touchés avec, pour chacun, les écarts à la charte (voir P2-2) ; lots courts d'une famille d'écrans.
- Fait le 27/12/2026 sur 50 captures de `main` en 1920×1080 : Accueil, Paramètres, « Sélection seule », Compétitions des sélections, « Tireurs et lanceur » repris. Restent, du plus au moins vu par le joueur :
  1. Préparation › « Préparer la suite » : page de texte, trois listes superposées, quinze lignes sans mise en forme (`ui/manager_planning.gd`).
  2. Formation › Passerelles et Encadrement : textes très petits, icône sur le poste du joueur, liens empilés, grand vide.
  3. Composition › « Rotation première ligne » : tableau de texte sans visages (`ui/immersive08/tactics_rotation.gd`).
  4. Club › Staff › « Engagements du staff » : un paragraphe de texte, montants sans séparateur (`ui/staff_career_view.gd`, `engagements_page`).
  5. Compétitions › Rivalités › « Carnet complet » : phrases explicatives, ancien style (`ui/club_memory_view.gd`).
  6. États vides à une ligne en haut d'un grand panneau : Rivalités (Échos, Palmarès), Formation › Nouvelle génération, Club › Notre jeu avant le premier match.

### P2-2. Cohérence avec la charte finale
- Points à contrôler écran par écran : panneaux de rayon 18 sans bordure, cartes 12, cases 6, un seul aplat doré (le bouton « Continuer ») ; Anton (droit) pour les grands titres ; **aucune phrase explicative** ; couleurs de donnée communes ; ombres 4 px sur panneaux, cartes et tuiles seulement ; survol de ligne ; mini-fiche seulement via « (i) » après 0,5 s ; clic nom = fiche complète ; tout élément cliquable ouvre quelque chose ; clic direct sans confirmation ; écrans de scène obligatoire sans navigation de sortie.
- Fichiers : `design/art/art-bible.md`, `native/godot/ui/charte.gd`, `docs/carte-code/ECRANS.md`.
- Point de départ connu (état au 25/11) : une vingtaine de fichiers utilisent encore l'ancienne `MiniFiche.lier` (mini-fiche immédiate au survol du nom) au lieu de `CarteSurvol.lier_info` ; chercher avec `node scripts/carte-code.cjs --cherche "MiniFiche.lier"`. Préparation (joueurs à surveiller) était citée.
- 27/12/2026 : zéro appel à l'ancien survol (le dernier, « Accompagner les jeunes », passe par `CarteSurvol.lier_info`).
- Critère de fin : une suite qui clique chaque élément créé.

### P2-3. Résolutions : 1280×720, 1440p, 2560
- Contexte : cibles du créateur : 2560×1440 (sa résolution) et 1920×1080 ; match : 2560 et 1920, 1280 ignoré ; la mise en page des autres écrans est testée de 720p à 1440p par `godot-interface-layout`. Bureau large 2560 : dernier résultat cliquable (#1347). Point en suspens : sur un écran très chargé, le banc du match devient défilable (ses 8 lignes sont gardées).
- Faire : balayer les écrans principaux dans les quatre résolutions (captures en ligne : `bash ci/en-ligne.sh --ref <branche> --captures <liste>`), chercher débordements, textes coupés, cartes qui se chevauchent, cibles cliquables trop petites ; étendre `godot-interface-layout` aux écrans non couverts.
- Critère de fin : aucun débordement sur les écrans de carrière dans les trois résolutions ; le test de mise en page couvre les écrans corrigés.

### P2-4. Incertitude : chiffres exacts avant d'agir
- Contexte : environ 30 endroits montrent encore un chiffre exact avant d'agir (entraînement, réunion de staff, rapport de force, offres, blessures, courrier du club, vestiaire, énergie prévue, phases arrêtées, conseil), 34 de plus sont trop précis. La grammaire commune (A : pastille du staff, B : fourchette ou palier, C : flèche ▲▼) attend le choix du créateur : voir [decisions-a-valider.md](decisions-a-valider.md).
- Faire d'ici là : l'inventaire n'est pas dans le dépôt ; le refaire par grep (formats « +N % », « −N », « N → M ») sur les écrans d'entraînement, de staff, de transferts, de blessures, du courrier ; préparer les maquettes des 3 options pour le créateur, **sans rien intégrer**.
- Critère de fin : inventaire versé dans `docs/`, options en captures, et rien d'intégré avant la réponse.

### P2-5. Écrans signalés en suspens
- Compte rendu de presse : déjà en cartes de couleur ; deux propositions en captures (27/12/2026, PR « écrans oubliés ») attendent le choix de Léo ([decisions-a-valider.md](decisions-a-valider.md)).
- Calendrier, bouton « ? » : fait (petite fenêtre, `tests/godot-calendrier-aide`).
- Sauvegardes Monde : une carrière Monde dépasse la limite d'une sauvegarde ordinaire (24 Mio) et sort en format réduit (≈ 19 Mio, ≈ 5 Mio de marge) ; le relevé hebdomadaire des qualités de chaque joueur est la première source à alléger (questions dans [decisions-a-valider.md](decisions-a-valider.md)).

## P2 — Moteur : économie et saisons

- Équilibre financier Pro D2 / D2 japonaise : clubs dans le rouge en saisons 2 et 3 corrigés par un propriétaire qui dépasse jusqu'à 30 % de sa promesse (choix à faire, voir [decisions-a-valider.md](decisions-a-valider.md)). Un vérificateur doit rejouer la VRAIE saison (graines 4242, 7, 2026) avant tout « c'est fait ».
- Bug de sauvegarde en saison 2 (club 80, D2 japonaise) corrigé à la source pour les gros staffs (#1280), cas exact jamais reproduit : en attente de la carrière du créateur.
- Ce que le jeu annonce sur l'argent (page de vente, prêt de l'actionnaire, récap, fin de saison prévue) : corrigé le 27/12/2026, garde
  `tests/argent-annonce-vrai.cjs`. Les ventes imposées par le président
  (`president-reprise.cjs`) lisent aussi le plafond (marque `venteImposeePlafond`).

## P3 — Restes 3D connus (non traités, décision du directeur et du créateur)

Contexte commun : mesures de `tools/match-filme/sonde_contacts.gd` (testée par #1325) ; résultats chiffrés dans la description des PR #1325, #1331, #1339 (bras entrés de plus de 8 cm : mêlée 42–310 images vers 0–5, plaquage 289–813 vers 0–7, ruck 148–300 vers 0–5, ballon porté ~550 vers 16). Fichiers : `native/engine/match-choregraphe.cjs`, `native/godot/match_choregraphie.gd`, `native/godot/match_joueur_v5.gd`.

### P3-1. Épaule qui entre dans le buste de l'autre
- Mêlée 70–356 images, plaquage 438–620, jusqu'à 15–19 cm. Écarter les joueurs a été refusé (le contact doit rester serré) ; tourner la clavicule est visible et risqué.
- Critère de fin : option proposée au créateur en captures (clavicule tournée de peu ou contact accepté), sinon laisser.

### P3-2. Bras qui se croisent dans les liaisons — traité le 27/12/2026
- `match_plancher.gd` (`rentrer_bras`) sort aussi les bras des liés de ceux de leurs voisins et repart de la correction de l'image précédente (les mains ne sautent plus).
- 28/12/2026 : les épaules l'une dans l'autre sont écartées par les corps (`EPAULES`), un bras coincé cherche la pose libre la plus proche (`_decoincer`), et les joueurs d'une mêlée ou d'un ballon porté restent suivis jusqu'à l'ouverture du paquet, joie et replis compris (`match_view.gd`, `_serres`). **Reste** : des images isolées au-delà de 4 cm, jusqu'à 12 cm en mêlée (10 à 25 par match filmé, avant : 135 à 258), surtout le n° 8 frôlé par un joueur de passage ; 1 à 7 par match au ballon porté (avant : 70 à 136). L'écart médian entre voisins n'a pas changé (64 cm) : le contact reste serré.
- Mesurer en deux minutes : `bash ci/en-ligne.sh --ref <branche> --captures banc-contacts` (`tools/match-filme/banc_contacts.gd`, phases posées exprès) ; suite : `tests/godot-match-bras-lies.cjs`.

### P3-3. Arrivées en course au ballon porté — traité le 27/12/2026
- `match_gestes_essai.gd` : chacun prend la place la plus proche, contourne le paquet et ralentit jusqu'au contact.
- 28/12/2026 : replis d'après l'essai et sortie de mêlée, bustes l'un dans l'autre de 8 à 10 cm : séparation en 12 passes au lieu de 4 (`PASSES_SEPARATION`). L'image où le ralenti de l'essai finit repose aussi ces écarts (`match_view.gd`, `_reposer_apres_rejeu`). En mêlée, deux avants poussés du mauvais côté l'un de l'autre glissent chacun vers sa place (`_de_son_cote`), 4 m/s au plus (`PAS_MELEE`). **Reste** en mêlée : trois images isolées sur quatre matchs filmés (8 à 12 cm).

### P3-4. Divers 3D — en partie traité le 27/12/2026
- Fait (`match_impacts.gd`) : le plaqueur ceinture le porteur et tombe avec lui, pieds au sol, ballon posé à côté du buste, ballon tenu ramené à 36 × 22 cm.
- Reste : quelques facettes sur le maillot ; le porteur se relève d'un coup au fait suivant. Le **geste du botteur au drop** demande un pack d'animations privé (hors dépôt) : décision du créateur requise, ne rien intégrer.
- Mesurer et revoir : `bash ci/en-ligne.sh --ref <branche> --captures contacts` (temps forts, plaquages) ou `--captures contacts-maul` (match entier, ballons portés et mêlées) : `contacts.json` et planches image par image, par graine.
- Rappel : la 3D est coupée dans le jeu livré (`native/godot/match_3d.gd`, décision du 08/12/2026) ; rien de tout cela ne se voit tant qu'elle n'est pas rallumée.

## P3 — Outillage et hygiène

- Voir `docs/passation/solidite-ci.md` pour les commandes de diagnostic CI.
- Le suivi des tokens : `node scripts/mesure-tokens.cjs` une fois par semaine (mesure du gain de la carte du code à refaire).
- Mettre à jour `FAUX-FAIT` (leçons des fausses fins) : ce fichier est tenu hors dépôt par le créateur ; en cloud, ajouter les leçons dans la description de la PR concernée.
- Branches et worktrees fusionnés : supprimer. `ci/branches-a-supprimer.txt` liste des branches du dépôt à supprimer (suppression distante : demander).

## Lacunes de cette passation (écrite dans l'urgence le 27/11)
- Les listes de suites (P1-5, P1-4) sont à produire : non inventoriées.
- L'inventaire « incertitude » et les rapports d'audit du moteur sont hors dépôt et non repris.
- Les chiffres de calage sont à rejouer après la fusion de #1350 (non confirmée) ; la baisse des cartons jaunes (~15 %) vient d'une consigne orale, non remesurée.
- L'état de `main` et des PR (#1350, #1362, #1365) est à recontrôler : ce document date du 27/11 en milieu de journée.

### P3. Gabi : signe discret « Gabi a un conseil » (choix de Léo à préparer)
- Contexte : depuis le 02/12/2026 la bulle de Gabi ne s'ouvre plus qu'au clic sur lui (hors premiers pas) ; un mot en attente n'a plus de signe visible (le médaillon a perdu sa pastille avec la coque commune).
- Faire : 2 options en captures « après » 2560 et 1920 dans `E:\Cadrage-Debordement\temp\ecrans-audit-options\gabi-signe\` (A : petite bulle crème à trois points près de la tête, au Bureau et sur le médaillon ; B : pastille ronde chiffrée « 1 » à l'épaule), puis choix de Léo avant intégration. Point d'appui : `coach_socle._maj_indice` (`_visage.indice`, `_attente`).
- Critère de fin : option choisie par Léo, intégrée, testée (signe présent seulement quand un mot attend, éteint après lecture).

### P3. Gabi : détails relevés au contrôle de #1454 (02/12/2026, non bloquants)
- « 0 sur 3 » : carte et guidage comptent la même liste ; 3 pas seulement quand la carrière n'a pas de préparation (créée sans départ choisi : tests, sondes), amicaux et stage n'existant pas. L'écran de création envoie toujours un départ (5 pas). Départ « Veille de la 1re journée » : amicaux et stage, menés par le staff et non modifiables, comptent FAIT (« 2 sur 5 » d'emblée ; décision du directeur, 02/12, réversible ; `gabi_premiers_pas._regle`, `godot-gabi-guidage`).
- À 2560×1440, le bas de la bulle ouverte dépasse de quelques pixels sous le bloc Saison (rien de couvert).
- La bulle ouverte se referme seule après le temps de lecture.

### P3. Restes du chantier « écrans restants de l'audit » (01-02/12/2026)
- Sélections, création « Sélection seule », Accueil et Réglages, agenda : faits ou contrôlés sur captures le 27/12/2026 (Précédent / Suivant ne tourne plus, Échap à l'étape Carrière revient au club, un seul score dans la petite fenêtre, années en bandes).
- Sélections : seules les nations ayant une fiche moteur sont cliquables au classement mondial. Création : président et rivalités souvent absents des données (« — »).
- À 1920×1080 et plus un club garde Compétitions › Calendrier (à confirmer par Léo s'il veut l'agenda).
- Gabi : sur les écrans denses la bulle ouverte au clic passe sur des lignes de la page ; les raccourcis de navigation peuvent rester bloqués tant qu'une infobulle est affichée (`navigation_controller._has_popup`) ; pas d'art pour « pointer du doigt » ni pour la joie ; ovale du médaillon doré ou crème : Léo n'a pas répondu.
- Données : de vrais noms de stades s'affichent (liste des clubs, calendrier de sélection) : traité à part par le directeur.

### P3. Composition (#1521), reporté (03/12/2026)
- À 2560×1440, le texte des listes ouvertes reste un peu petit (Composition, Club > Staff, Déléguer le match).
- La phrase « Choisis 15 titulaires et 8 remplaçants. » (`sheetErrors`), plus visible désormais au premier match d'une carrière neuve (feuille vide en « Je fais moi-même »), est à raccourcir.
- À 1280×720, la plaque du COUP D'ENVOI affiche « … » à la place de « Entrée ».
- En « Je fais moi-même », quand une place de titulaire est impossible (impasse), un pro déjà placé au banc reste figé et un jeune du centre démarre à ce poste : à arbitrer par le créateur.
- League One (clubs qui inscrivent leurs joueurs), impasse de quota en « Je fais moi-même » (moins de 14 A-1 disponibles, aucune feuille légale possible, appel d'espoir refusé au manager) : comportement d'avant la composition conservé (décision du directeur, 03/12/2026). Au coup d'envoi, le staff refait la feuille et inscrit d'urgence un jeune du centre en A-1 par place vide (« Renfort du centre »). À faire : 1) vérifier la règle officielle de la League One sur la source (inscription d'urgence possible ou non) ; 2) faire décider la forme par le créateur (piste du directeur : le manager appelle lui-même le jeune d'urgence, le staff ne touche à rien).
- Accueil à 1280×720 après un changement de résolution (jeu lancé plus grand puis réduit) : « Nouvelle carrière » et « Reprendre la carrière » sortent de l'écran, l'Accueil n'étant pas remis en page (vu en simulation, `root.size`, à confirmer sur une vraie fenêtre ; lancé directement à 1280×720, les boutons sont visibles). `accueil_canvas.gd` est aussi touché par des branches d'atelier-écrans non fusionnées.

### P3. Feuille de la sélection (#1548), lot suivant (04/12/2026)
- Cliqué-déposé (règle de Léo « partout où l’on place un joueur ») : la feuille de la sélection est en listes déroulantes, hérité de main (`ui/national_sheet.gd`, OptionButton depuis #539) ; à passer au cliqué-déposé avec le lot « sélection & rôles ».
- Chaque nom de la liste finit par « · ? » : c’est la lettre de Niveau (`G.rating_text` → `notation_staff.texte_note`), inconnue pour un joueur d’un autre club sans évaluation du staff ; même texte sur main (#539). À trancher : le sélectionneur voit-il le Niveau de ses convoqués ?

### P3. Restes de la négociation rompue (03/12/2026)
- Page contrat : un vieux dossier refusé affiche « Fermé jusqu’à demain » indéfiniment (`transfert_contrat.gd`, pastille de refus).
- Même page : la pastille dit « demain », sa bulle « prochaine journée » ; à accorder.
- Tableau du Recrutement : la ligne d’un joueur rompu dit encore « Approcher » (`recruitment_lignes.gd`) ; le clic mène à la discussion fermée.
