# Rugby Legacy 27 (dépôt Cadrage Débordement)

## Cycle de travail

- GitHub fait référence : à chaque reprise, partir du `main` de
  [Xynph/cadrage-debordement](https://github.com/Xynph/cadrage-debordement) et des PR utiles.
- **Coordination Claude / Codex** : le ticket [#591](https://github.com/Xynph/cadrage-debordement/issues/591)
  est le tableau commun (règles en tête du ticket). Avant un chantier, vérifier
  l'absence de doublon ; le réserver (`RÉSERVÉ`) ; signaler `PRÊT`,
  `FUSION EN COURS`, `FUSIONNÉ` et tout changement de données figées à régénérer.
  Lire le tableau en tête du ticket, pas tout l'historique des commentaires.
- Les producteurs travaillent sur des branches distinctes et des périmètres
  compatibles ; la description de la PR est la passation
  ([cycle court](docs/developpement-parallele.md)).
- **CI** ([détail](docs/ci-debit-20261112.md)) : PR ouverte en brouillon (CI
  légère, « Validation CI » rouge exprès : ne pas le « réparer ») ; passée en
  prête, elle lance la batterie complète. Les jobs « Godot i/10 » sont bloquants
  quand le diff touche Godot (`native/godot/`, `tests/godot-*`, lanceurs) et
  sautés sinon ; sur chaque push de `main`, trois jobs « Godot i/3 » (garde de 18 suites,
  `ci/godot-garde.txt`, accord de Léo 01/12/2026) sont bloquants. Recette SDK ciblée : étiquette `godot-sdk`. Vérifications
  lourdes (SDK, économie, résilience, Windows) : créneau régulier sur `main`.
- **PC de Léo indisponible** : tests lourds, suites Godot et captures se lancent en ligne via `bash ci/en-ligne.sh` ; en local seulement lecture, édition et contrôles légers (syntaxe, `node tests/<suite>.cjs` rapides sans Godot) ; résultats lisibles via la branche `resultats-en-ligne` (`runs/<run_id>/`, extraits par `ci/en-ligne.sh` dans `/tmp/en-ligne/<run_id>/`), l'artefact étant bloqué ; `--captures intro,fiche-club` limite les captures ; ne jamais créer de branche `tmp/` ailleurs : le workflow supprime seul `en-ligne/*` et `tmp/*` (`bash ci/en-ligne.sh --menage`).
- **Train de fusion : arrêté** (décision de Léo, 19/11/2026 : un seul lot fusionné sur dix en 16 h, chaque lot
  partant d'un `main` déjà dépassé). Ne plus poser l'étiquette `train` ; le workflow ne se lance plus qu'à la main.
  Pour limiter les batteries : une PR par chantier, pas une par petite correction.
- **Fusion automatique classique** (voie par défaut depuis le 19/11/2026) : en passant une PR en
  prête, activer la fusion auto de GitHub en squash
  (`gh api -X PUT repos/Xynph/cadrage-debordement/pulls/<n>/ccr/auto_merge -f merge_method=squash`
  depuis Claude Code, sinon `gh pr merge <n> --auto --squash`). GitHub fusionne
  seul dès que la CI obligatoire est verte : ne pas surveiller la CI en boucle.
  Un seul intégrateur arbitre les collisions et les protections serveur ; le
  [gate officiel](docs/chat-release-gate.md) reste pour un lot sensible.
  Aucun push direct sur `main`, jamais de contournement d'un contrôle rouge ou
  d'une réservation non résolue. Si la CI est rouge, la PR attend : corriger.
- **Mode rapide et batterie de nuit** (décision de Léo, 19/11/2026,
  [détail](docs/fusion-rapide.md)) : une PR prête ne passe que les suites courtes et
  celles qu'elle modifie (~10 min). **Ne pas poser l'étiquette `batterie-complete` sur une PR** (décision de Léo,
  28/11/2026 : 50 min au lieu de 10 et tous les rouges lents des autres) ; la batterie de nuit de `main` couvre le reste.
  Une PR rouge seulement par délai dépassé est relancée une fois toute seule (`relance-delai.yml`).
  La batterie complète tourne chaque nuit sur `main` (décision de Léo, 21/12/2026 ; avant : chaque heure) ; rouge après une relance :
  « MAIN ROUGE » sur #591 et retour arrière automatique si une seule PR est en cause.
  Main rouge : le corriger avant toute autre fusion.
- **Vérifier avant de passer en prête** (accord de Léo, 24/12/2026) : dérouler la commande `verify`
  (`.claude/skills/verify/SKILL.md`, copie dans `.agents/skills/verify/`) : écrans et moteur voisins rejoués, essais pour casser,
  bloc « Vérifié / Non vérifié » dans la PR.
- **Objectif de vitesse** : neuf PR sur dix vertes en 20 min au plus (`node scripts/mesure-ci-pr.cjs`, [détail](docs/fusion-rapide.md)).
- Expliquer chaque phase en une phrase, rendre le résultat, le lien de PR et
  la prochaine étape. Messages courts.
- **Un chantier par conversation** (règle de base de Léo, 14/12/2026) : chaque
  chantier part dans sa propre conversation ; les corrections demandées par la
  relecture restent dans la même.
- **Fin de conversation** (règle de base de Léo, rappelée le 14/12/2026) : une
  conversation ou un agent qui a fini son travail supprime ses propres fichiers
  et dossiers devenus inutiles (worktrees fusionnés ou propres et poussés,
  dossiers jetables, films, captures de travail), rend son rapport, puis
  s'archive. Seulement ce qu'il a créé, jamais un travail non poussé. S'il ne peut
  pas s'archiver lui-même, il l'écrit dans son rapport et la direction l'archive.
- **Propositions visuelles à l'allure du jeu** (règle de base de Léo, 14/12/2026 :
  « des images du jeu, ou alors des esquisses qui iront bien avec le jeu ») :
  toute proposition montrée à Léo a l'allure du jeu. De préférence une capture du
  vrai écran dans Godot avec la proposition ; une esquisse (HTML compris) n'est
  permise que si elle part de l'écran actuel et reprend ses couleurs, polices,
  menus et composants (`charte.gd`) au point de s'y fondre. Jamais de page au
  style web générique.
- **Réponses à Léo : courtes et côté jeu** (consigne permanente du 17/11/2026) :
  dire ce qui change à l'écran ou dans la partie, ce qui marche, ce qui reste à
  voir. Pas de noms de fichiers, fonctions, commits, runs ni chiffres de tests
  sauf demande ; le détail technique va dans la PR et sur #591.

- Évolution de gameplay ou d'interface : appliquer la
  [boucle courte](docs/developpement-jeu-boucle-courte.md) (décision de manager,
  reproduction Monde, rejeu ciblé, observation dans le vrai Godot, puis recette
  complète). [Pont local](tools/godot-agent/README.md) pour piloter et capturer ;
  voir `.agents/skills/rugby-legacy-boucle-courte/SKILL.md`. Un seul Godot à la fois.

## Kit Claude Code Game Studios

Rôles dans `.claude/agents/`, commandes dans `.claude/skills/` (Claude Code) et
`.agents/skills/` (Codex, qui lit d'abord `.agents/skills/ccgs-studio/SKILL.md`).
Ce fichier prime sur le kit. Mode autonome (`project.yaml`) : seules
suppressions, opérations destructives et dépenses demandent l'accord de Léo.
Toute commande ajoutée ou modifiée dans `.claude/skills/` l'est aussi dans
`.agents/skills/`.
Kit d'agents : CCGS seul (décision de Léo, 16/11/2026) ; ne pas utiliser ni
réinstaller Superpowers (ses plans passés sont dans `docs/plans-historiques/`).

## Modèles, effort et quota (règle permanente de Léo)

- Le modèle **et** l'effort de la session sont un plafond, sous-tâches comprises.
- Modèle léger pour le cadré et vérifiable (recherche, logs, tests,
  régénération, renommage, conflit simple) ; décisions et modifications
  importantes au modèle principal.
- Difficulté (conception, interface, moteur, économie, architecture, bug
  inexpliqué) : d'abord un moyen de vérifier, puis plus d'effort, puis seulement
  un modèle plus puissant, toujours sous le plafond.
- Pas de session parallèle supplémentaire sans accord de Léo.
- Lectures ciblées : `.ignore` exclut les grosses données des recherches ;
  ne pas lire `DEVELOPPEMENT.md` ni `README.md` en entier.
- Dans chaque compte rendu : modèle et effort réellement utilisés, et réglage
  recommandé pour la suite (Codex : effort GPT‑6.1 Sol ; Claude : modèle et
  effort Claude, voir `CLAUDE.md`). Ne pas inventer un réglage non exposé.

## Ressources

Avant toute recherche d'assets, bibliothèques ou inspirations, consulter le
[registre](docs/ressources-utiles.md) ; y consigner tout nouveau lien retenu
(provenance, utilité, coût/licence, statut, date, preuve). Ne pas prétendre
avoir lu ou intégré un contenu sur la seule présence de son URL.

Code du jeu (tout agent, Claude comme Codex) : lire `docs/carte-code/ECRANS.md`
d'abord, puis `node scripts/carte-code.cjs <fichier.gd>` (fonctions et lignes)
avant d'ouvrir un .gd de plus de 20 Ko, et ne lire que la plage utile ;
`node scripts/carte-code.cjs --cherche <motif>` pour chercher. Chantier sur
plusieurs écrans : rapport de l'éclaireur (`.claude/agents/eclaireur.md`,
`temp/eclairage-*.md`) avant les exécutants. Écran absent de la carte : l'y ajouter.

Économie de tokens (tout agent) : une tâche par agent, résumé et arrêt vers
60 tours ; lectures et commandes indépendantes groupées dans un même tour ;
fichier existant modifié par remplacement ciblé, jamais réécrit en entier ;
captures recadrées (`node scripts/diff-captures.cjs <a> <b>`) ; mesure
hebdomadaire : `node scripts/mesure-tokens.cjs`.

## Esprit critique

Partenaire critique, pas approbateur : dire un désaccord clairement avec ses
conséquences pour le jeu et proposer la solution recommandée, puis la
corriger. Signaler les incohérences même quand la demande est faisable.
Distinguer vérifié, proposé et à faire. Les choix explicites de Léo priment.

## Contraintes produit

- Match, effectif, discipline, compétition : lire d'abord
  [les références du rugby](docs/rugby-rules-reference.md) ; fixer la saison,
  vérifier lois officielles et dispositions françaises ; XV adulte d'élite
  seulement ; des tests verts ne prouvent pas la conformité aux règles.
- Données réelles : lire [les données du jeu](docs/donnees-du-jeu.md) ; garder
  la provenance dans les métadonnées. Vrais noms, photos, logos : uniquement
  dans le dépôt privé `rugby-reel-donnees`.
- Version portable : [doc hors ligne](offline/README.md) ; carrières hors du
  dossier de l'exécutable ; erreurs d'écriture visibles. « Testé sous Windows »
  seulement après exécution native vérifiée.
- Mode Monde uniquement (décision de Léo, 13/11/2026) : aucun test dans l'ancien
  mode France ni les autres anciens modes ; tout nouveau test crée une carrière
  world-champ. Les tests encore marqués CD_MODES_HERITES sont exclus de la CI
  jusqu'à leur migration ou suppression.
- Cap : consolider (améliorer l'existant) plutôt qu'ajouter.

## Immersion (10/11/2026)

Tout est présenté du point de vue du manager, avec le vocabulaire du club.
Aucun badge ni rappel « fictif », « généré par IA », « montant fictif ». Garder
coûts, risques, inconnues, vraies erreurs de sauvegarde ou de connexion,
réglages et crédits. Provenance et sources restent internes aux données et à
la doc technique.
