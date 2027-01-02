# Rugby Legacy 27 — configuration Claude Code

Jeu de management de rugby à XV (dépôt historique « Cadrage Débordement »).
Ce dépôt embarque le kit **Claude Code Game Studios** (CCGS, licence MIT,
voir `.claude/LICENSE-CCGS.txt`) : 37 agents de studio (Unity, Unreal, C# et réseau retirés) + `log-reader` (directeurs, chefs de
département, spécialistes), ~78 commandes `/…`, hooks et règles par dossier.

## Ordre de priorité des règles

1. Les consignes de Léo dans la conversation.
2. `AGENTS.md` (cycle de travail, CI, fusions, données réelles) — **il prime sur
   tout le kit CCGS**.
3. Ce fichier, puis les documents CCGS sous `.claude/`.

@AGENTS.md

## Adaptation du kit CCGS à ce projet

Le protocole CCGS d'origine (« demander avant chaque écriture », « aucun commit
sans instruction ») **ne s'applique pas** ici. Léo veut un maximum d'autonomie :

- Kit d'agents : CCGS seul (décision de Léo, 16/11/2026) ; ne pas utiliser ni réinstaller Superpowers (ses plans passés sont dans `docs/plans-historiques/`).
- Écrire, committer, ouvrir des PR et fusionner selon `AGENTS.md`, sans
  demander de validation pour les décisions techniques secondaires.
- Demander d'abord pour : suppression de fichiers ou de données, opération
  destructive ou irréversible, toute dépense ou appel à un service payant
  (`project.yaml` → `modes.automation_always_ask`).
- Répondre en français, de façon courte et orientée résultat.
- Cap actuel : **consolider** (améliorer l'existant, rendre le jeu agréable,
  beau et addictif) plutôt qu'ajouter de nouvelles fonctionnalités.
- Uniquement la carrière **Monde** : aucun test sur l'ancien mode France.
- Données réelles (vrais noms, photos, logos) : jamais dans ce dépôt public ;
  elles vont dans le dépôt privé `rugby-reel-donnees` (pack Rugby Réel).
- Agents : modèle le plus puissant seulement pour la conception et le difficile
  (match 3D, interfaces nouvelles, moteur, économie) ; modèle léger pour le
  mécanique. Un agent ne dépasse jamais le réglage de la conversation. Pour
  cette raison, aucun agent ni commande du kit n'est épinglé sur `opus` : les
  trois agents directeurs (`creative-director`, `technical-director`,
  `producer`) suivent le modèle de la session (`inherit`), et
  `/architecture-review`, `/gate-check`, `/review-all-gdds` n'ont plus de
  `model:` (modifications locales à reporter après chaque mise à jour CCGS).
- Lancer une commande `/team-…` (qui ouvre plusieurs sous-agents) vaut accord
  de Léo pour ces sous-agents ; hors de ces commandes, la règle « aucun
  sous-agent sans accord » d'`AGENTS.md` s'applique. `log-reader` (Haiku) lit
  les journaux de tests et de CI sans rien modifier.

## Économie de tokens

- Un chantier = une session. Entre deux chantiers : passation dans la PR,
  puis `/clear` (le contexte accumulé est relu à chaque tour).
- Chercher d'abord en mode « fichiers » (Grep `files_with_matches`), puis lire
  la plage utile (`offset`/`limit`). Jamais `DEVELOPPEMENT.md` (250 Ko) ni
  `README.md` en entier : chercher la section.
- `.ignore` exclut des recherches les bases du monde et données d'une ligne
  (jusqu'à 11 Mo) : les interroger avec `node -e` ou `jq`, pas avec Grep.
- Écran à modifier : lire `docs/carte-code/ECRANS.md` d'abord, puis
  `node scripts/carte-code.cjs <fichier>` (fonctions et lignes) avant tout Read
  d'un .gd de plus de 20 Ko, puis Read `offset`/`limit` ; `--cherche <motif>`
  remplace un Grep large.
- Chantier touchant plusieurs écrans : lancer d'abord l'agent `eclaireur`
  (Sonnet, rapport dans `temp/eclairage-*.md`) et donner son rapport aux exécutants.
- Un agent = une tâche : au-delà d'environ 60 tours, ou la tâche finie, il rend
  la main avec un résumé ; la suite repart d'un agent neuf avec le rapport
  `temp/eclairage-*.md`.
- Grouper dans un même tour les lectures et commandes indépendantes.
- Fichier existant : outil Edit (remplacement ciblé), jamais le fichier entier
  réécrit (Write, Set-Content, python) pour quelques lignes.
- Captures : réduire ou recadrer pour un détail ; avant/après avec
  `node scripts/diff-captures.cjs <a.png> <b.png>` (rend la zone changée) ;
  l'image entière une seule fois.
- Chaque semaine : `node scripts/mesure-tokens.cjs` (part par catégorie, fichiers les plus lus).
- Journaux de CI et sorties de tests longues : `log-reader` (Haiku), qui rend
  seulement les échecs.
- 53 commandes CCGS hors sujet sont masquées au modèle
  (`disable-model-invocation`) mais restent utilisables en tapant `/nom`.

## Modèle et effort côté Claude

`AGENTS.md` demande de recommander l'effort de GPT‑6.1 Sol à Codex ; côté
Claude, recommander plutôt le réglage Claude adapté à la prochaine étape
(article « Which Claude model should you build with? », lu le 15/11/2026) :

| Tâche Rugby Legacy | Réglage conseillé |
| --- | --- |
| Correctif cadré, test qui échoue, régénération, docs | Sonnet 5.5, `medium` |
| Code courant, débogage, lot multi-PR | Opus 5.5, `medium` puis `high` |
| Match 3D, moteur, économie, refonte d'interface, architecture | Opus 5.5 `high` ; Fable 5.2 si `high` ne suffit pas |
| Lecture de journaux, recherche de fichiers | sous-agent Haiku (`log-reader`) |

Ordre d'escalade : 1) se donner un moyen de vérifier (test, build, capture),
2) monter l'effort d'un cran, 3) seulement ensuite changer de modèle, en
repartant d'un effort plus bas. Au-delà de `high`, un cran d'effort coûte
autant qu'un modèle plus grand. Changer de modèle en fin d'étape (le cache et
une partie du raisonnement sont perdus au changement).

## Technique

- Moteur natif : Godot 4.7 (GDScript, rendu GL Compatibility) dans
  `native/godot/` ; version web/JS et outils dans le reste du dépôt.
- `project.yaml` : configuration CCGS (moteur, rigueur `minimal`, automatisation
  `autonomous`).
- L'arborescence CCGS par défaut (`src/`, `design/`, `production/`) n'est pas
  imposée : `project.yaml` déclare `engine.code_root: native/godot` et
  `engine.test_root: tests`, et les règles `.claude/rules/` visent aussi
  `native/godot/`. Les documents de conception CCGS (GDD) vont dans
  `docs/gdd/`, les ADR dans `docs/architecture/`.
- Les commandes de lancement et de test du tableau CCGS (gdUnit4, projet à la
  racine) ne s'appliquent pas. Commandes réelles :
  - retour rapide : `git diff --name-only origin/main > /tmp/diff.txt && node ci/quick-check.cjs /tmp/diff.txt` (un **fichier** listant les chemins, pas les chemins en arguments ; trop long sur la machine cloud : laisser la CI) ;
  - une suite JS : `node tests/<suite>.cjs` ;
  - simulations de carrière (mesures, sondes) : `ouvrir({ testVm: true, hebdomadaire: true, rapide: true })` dans `tests/helpers/carriere-monde.cjs` (écritures différées, ni connaissance ni présentation sur le modèle rendu, ni copie d'annulation : même carrière au bit près que le jeu) ; une saison Monde (club 29) coûte ≈ 6 à 7 min par graine. Points de reprise : `ouvrirSaison({ graine, saison })` et `jouerSaison` (`tests/helpers/carriere-reprise.cjs`) partent du début de la saison demandée, gardé sur disque (`CD_REPRISES`, défaut `<tmp>/rl27-reprises`) par graine et invalidé dès que `dist/`, `native/engine/` ou `tests/helpers/` changent : la 1re sonde joue les saisons, les suivantes repartent en quelques secondes. Graines en parallèle : `node scripts/carriere-graines.cjs --graines 7,4242,99 -- <sonde> --graine {graine} …` (un processus invisible par graine). PC de Léo : au plus 5 simulations en parallèle, node et Godot confondus (décision de Léo, 13/12/2026, avant : 14 node et 10 Godot) ; machine cloud : 3 graines. Contrôle d'identité avant/après une optimisation : `scripts/carriere-chrono.cjs` (`--sortie`, puis `--comparer a.json b.json` : 98 sections de S, soldes, effectifs, graine) ; ne jamais couper une étape de la projection sans ce contrôle sur 2 graines × 2 saisons (des mémoires du budget et le direct du match changent la suite de la carrière) ;
  - suites Godot (SDK 4.7.2 requis) : `bash ci/run-godot-suites.sh <liste>` ;
  - feuille « historique » (composition « comme FM », 03/12/2026) : la CI pose `CD_HARNAIS_FEUILLE_HISTORIQUE=1`
    pour chaque suite (`ci/suite-tmp.sh`, `cd_feuille_harnais`), ce qui rend aux carrières créées sans réglage de
    feuille l'ancien comportement (le staff compose) ; les suites de la vraie règle y reçoivent `0`. Lancement local
    d'une suite écrite avant ce réglage : `CD_HARNAIS_FEUILLE_HISTORIQUE=1 node tests/<suite>.cjs` (PowerShell :
    `$env:CD_HARNAIS_FEUILLE_HISTORIQUE='1'`) ; `bash ci/run-godot-suites.sh` et `ci/run-shard-suites.sh` le font seuls ;
  - négociation « donnant-donnant » (10/12/2026) : les suites Godot écrites pour l'ancienne fenêtre de prolongation ou
    l'ancien « Contrat avec l'agent » reçoivent `CD_HARNAIS_NEGO_CLASSIQUE=1` du même `cd_feuille_harnais` (liste
    dans `ci/suite-tmp.sh`) ; en local, poser la variable à la main pour elles ;
  - règle du courrier (10/12/2026) : on n'avance pas avec du courrier non lu ou à trancher. La CI pose
    `CD_HARNAIS_COURRIER_LU=1` (courrier tenu pour lu et tranché) sauf pour `tests/godot-regle-courrier.cjs` ;
    en local, poser la variable à la main pour les suites écrites avant la règle ;
  - conférence d'arrivée le premier jour (28/12/2026) : la CI pose `CD_HARNAIS_PRESSE_ARRIVEE=0` sauf pour les suites
    `presse-arrivee` ; en local, la poser pour les suites de jeu écrites avant ;
  - lettres d'arrivée dans un club (02/01/2027) : la CI pose `CD_HARNAIS_ARRIVEE_CLUB=0` sauf pour les suites
    `arrivee-club*` et `godot-arrivee-*` ; en local, la poser pour les suites de jeu écrites avant ;
  - projet Godot : `godot --path native/godot`.
- PC de Léo indisponible : voir `AGENTS.md` (tests en ligne via `bash ci/en-ligne.sh`).

Version du moteur et écarts avec les connaissances du modèle :
@docs/engine-reference/godot/VERSION.md

## Commandes CCGS utiles ici

- `/adopt` ou `/project-stage-detect` : analyser l'existant.
- `/help`, `/next-step` : savoir quoi faire ensuite.
- `/balance-check` (économie, salaires), `/ux-review`, `/design-review`,
  `/perf-profile`, `/playtest-report`, `/tech-debt`, `/bug-triage`,
  `/team-polish`, `/team-ui`, `/team-qa`.

## Coordination et normes (à lire à la demande)

Ces deux documents du kit ne sont plus chargés à chaque tour (≈ 9 Ko économisés) :
- `.claude/docs/coordination-rules.md` : délégation entre agents, sous-agents en
  parallèle, rien à envoyer en amont (moteur, plugins).
- `.claude/docs/coding-standards.md` : normes génériques CCGS ; ici, seules
  comptent les règles suivantes : commits Conventional Commits en français,
  valeurs de jeu dans les données, tests déterministes, jamais désactiver un
  test rouge, et tout changement visible vérifié par une capture.

## Contexte de session

`production/session-state/active.md` (non versionné) sert de point de reprise
après compaction ou `/clear`. Les scripts de `.claude/scripts/` produisent des
observations, jamais des verdicts.
