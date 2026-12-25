# Mode rapide des PR et batterie complète de nuit sur main (19/11/2026, chaque nuit depuis le 21/12/2026)

Décision de Léo du 19/11/2026 : gagner du temps (avec l'arrêt du train de fusion).

**Objectif de vitesse** (accord de Léo, 24/12/2026) : neuf PR sur dix vertes en 20 minutes au plus. Mesure : `node scripts/mesure-ci-pr.cjs`.
Départ, 283 runs verts du 12 au 23/12/2026 : médiane 20 min, neuf sur dix sous 60 min. Une PR qui allonge la CI (suite de plus
de 60 s, nouveau lot) dit de combien. L'objectif se tient en accélérant ou en découpant les suites, jamais en retirant un contrôle.

**Chaque nuit (décision de Léo, 21/12/2026)** : la batterie complète ne tourne plus chaque heure mais une fois par nuit
(`tests.yml`, schedule `41 23 * * *` = 00:41 à Paris en hiver, 01:41 en été).

1. PR en brouillon (CI légère), passation dans la description.
2. Prête : passer la PR en prête et activer la fusion automatique en squash. La CI de la PR
   tourne en **mode rapide** : suites JS de poids ≤ 60 s, suites Godot de poids ≤ 20 s (si le
   diff touche Godot) et toutes les suites modifiées par la PR (`ci/shard-tests.cjs`,
   `CD_RAPIDE`), plus la liste minimale de `ci/godot-garde.txt` (11 suites, accord de Léo 01/12/2026). ~10 min au lieu de 35-40. Étiquette `batterie-complete` : **à ne plus poser**
   (décision de Léo du 28/11/2026) : sur le correctif de main du 28/11, elle a coûté 50 min et quatre
   relances pour des rouges de lenteur sans lien avec la PR ; la batterie de nuit de main suffit.
   **Modules du moteur** (22/12/2026, étape 6 du découpage) : une PR qui touche un fichier listé dans `ci/modules-tests.json`
   (journal, courrier du club, sélections, transferts...) ajoute aussi les suites longues de ce module (JS seulement, pas de
   Godot ni d'ancien mode), sous un plafond de poids total écrit dans le même fichier ; ce qui est coupé est annoncé dans le journal de
   « Classification », jamais en silence. Nouveau module : une entrée `{ fichiers, suites }` (suites par priorité, courtes inutiles),
   puis `node tests/ci-modules-tests.cjs`. Fichier hors table : rien ne change. Les suites ajoutées passent par `tests_modifies`.
   Rouge seulement par délai dépassé : relance unique automatique (`relance-delai.yml`,
   `ci/relance-delai.sh`) ; une assertion rouge n'est jamais relancée.
3. Chaque nuit (`tests.yml`, schedule `41 23 * * *` ; chaque heure jusqu'au 21/12/2026), la batterie complète (10 runners JS +
   7 Godot) vérifie `main` ; sautée si ce commit a déjà une batterie de nuit verte.
   Doublon évité (20/12/2026) : chaque fusion lance déjà un run `push` (19 lots JS) sur le même commit. Si ce run
   est vert, en cours ou en file, le créneau saute ses 19 lots JS et ne refait que les jobs Godot complets (que le
   push n'a pas : seulement la garde « Godot i/3 ») ; le job « Contrôle du run push » en attend le verdict (rouge si le
   push est rouge, donc « MAIN ROUGE » comme avant). Un `workflow_dispatch` vert sur le commit saute tout le créneau.
   Commit jamais testé en entier : tout tourne. Script : `ci/batterie-deja-couverte.sh`. Mesure : 22 créneaux en 7 jours
   (13-20/12), tous sur un commit déjà couvert par un push ; 17 avaient refait les 19 lots JS (~1 h 15 chacun).
   **Push de main en mode rapide** (décision de Léo, 20/12/2026) : le run `push` d'une fusion ne passe plus que les suites
   courtes et modifiées (~10-15 min au lieu de 70-87). Il ne couvre donc plus la batterie JS : le créneau de nuit refait
   toujours les 23 lots JS et les 16 jobs Godot (seul un `workflow_dispatch` en cours ou vert l'en dispense), et
   « MAIN ROUGE » et le retour arrière partent toujours de lui (`main-rouge.yml`, inchangé).
   **Push déjà testé** (décision de Léo, 21/12/2026) : le run `push` saute ses lots JS quand le dernier run vert
   (couverture `full`) de la PR fusionnée a testé exactement le même arbre : base du run == parent du commit poussé, tête
   du run == tête finale de la PR, `git merge-tree` == arbre poussé (`ci/push-deja-teste.cjs`, annotation « Arbre testé »
   posée par la classification des PR). « Validation CI » reprend ce run et l'affiche. Toute erreur ou tout écart : run
   push normal. Rien ne change pour le créneau de nuit, `workflow_dispatch`, les PR ni `godot-garde.yml`.
4. Rouge : `main-rouge.yml` relance une fois les seuls jobs en échec ; toujours rouge, il poste
   « MAIN ROUGE » sur #591 (cause : délai dépassé ou assertion, PR fusionnées depuis la dernière
   batterie de nuit verte) et, si une seule PR est en cause et que main n'a pas bougé, ouvre sa
   PR de retour arrière avec fusion automatique. Plusieurs PR : pas de retour arrière
   automatique ; corriger main avant toute autre fusion.

Risque accepté : un bug attrapé seulement par une suite longue peut rester jusqu'à une journée sur
main (une heure avant le 21/12/2026). Poids des suites recalculés le 28/11 sur 8 batteries des 27-28/11 (`ci/suite-weights.cjs`, à refaire
quand l'équilibre des shards se dégrade) : avant, des suites de 10 min sans poids (ex. l'audit de flux
financier de l'intersaison) comptaient 1 s et entraient dans le mode rapide (PR à 15-25 min au lieu de 10).

## Batterie de nuit Godot : préparations partagées (25/12/2026)

- **Carrière partagée** (`tests/helpers/carrieres-godot.cjs`) : les suites qui partent de la même carrière (même graine, même club,
  mêmes commandes) la lisent au lieu de la rejouer. `ci/run-godot-suites.sh` la prépare une fois par lot, avant les suites ; lancée
  seule, une suite la prépare elle-même. Nouvelle suite de match : prendre `copier('direct', 'monde.json', …)` plutôt que rejouer
  l'avant-saison (≈ 2 min), et l'ajouter à la liste du groupe.
- **Parts indépendantes** (`tests/helpers/deux-a-la-fois.cjs`) : plusieurs carrières ou plusieurs jeux sans lien dans une même suite
  tournent deux à la fois.
- **Attentes** : en headless, `--fixed-fps N` au lieu de `--max-fps N` garde la même durée de jeu par image sans dormir. Pas pour une
  suite qui mesure le temps réel ou dont un chien de garde est un `create_timer` (il se déclencherait trop tôt).
- La répartition à 16 lots regroupe les suites d'une même carrière et compte sa préparation (`planGodotComplet`, `ci/shard-tests.cjs`).
