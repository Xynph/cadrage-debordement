# Parcours du joueur — Rugby Legacy 27

Décisions de Léo du 19/11/2026 intégrées : page Centre retirée et Suivi des jeunes fusionné dans Formation (écran 19 = une seule page) ; Échap ouvre le menu pause sur un écran principal (bouton « Menu » visible dans la coque en plus) ; densité « Football Manager » ; Budget de transferts distinct de la trésorerie ; zones de classement propres à chaque championnat.

Statut : proposé (ux-designer, 19/11/2026, mode autonome, rigueur minimale).
Source des écrans : inventaire du 19/11/2026 (19 écrans) et captures 1920 (bureau, effectif, direct).
Public : manager PC, souris/clavier, tutoiement, vocabulaire de manager, pas de manette.
Rappel produit : consolider l'existant, pas ajouter ; carrière Monde uniquement.

## 1. Les quatre temps du parcours

### 1.1 Première heure (de l'écran titre au premier coup de sifflet)

| Étape | Ce que fait le joueur | État émotionnel | Besoin |
|---|---|---|---|
| Écran titre | Regarde l'intro, choisit « Nouvelle carrière » | Curiosité, envie d'ambiance | Sentir le stade ; un choix évident sans lire |
| Création | Choisit division puis club | Excitation + peur de mal choisir | Voir ce que chaque club implique (niveau, budget, ambition) ; pouvoir revenir en arrière |
| Premier bureau | Découvre la coque, Gabi se présente | Désorientation (beaucoup d'infos) | Une seule chose à faire : « Préparer le match » ; Gabi comme guide, pas un tutoriel bloquant |
| Premier tour de l'effectif | Parcourt le groupe, ouvre une fiche | Appropriation, envie de connaître ses joueurs | Repérer les bons, les blessés, les contrats qui finissent |
| Première composition | Valide le XV, lit les consignes | Responsabilité, doute | Une composition proposée par défaut, modifiable en 2 clics ; conséquence visible |
| Premier match | Tunnel, direct, entracte, après-match | Tension, puis fierté ou frustration | Comprendre ce qui se passe, sentir qu'il a pesé sur le résultat |
| Fin de la première heure | Lit « Pourquoi », reprend le bureau | Envie de « une semaine de plus » | Un fil clair vers la semaine suivante |

Objectif de rétention : avoir joué un match complet et compris « pourquoi » dans la première heure, sans lire de doc.

### 1.2 Semaine type (boucle de 10 à 20 minutes)

Bureau (état de la semaine, avis de Gabi) → Réception (courrier, décisions) → Effectif / Recrutement / Finances (au besoin, une ou deux décisions) → Entraînement (séances de la semaine) → Préparation (dossier adverse) → Composition + plan de jeu → Continuer.
- État émotionnel : maîtrise tranquille, petites décisions, anticipation du match.
- Besoin : voir en un coup d'œil ce qui exige une décision et ce qui peut attendre ; jamais d'alerte noyée dans le bruit ; Continuer toujours disponible et honnête (il dit ce qui bloque).
- Risque : surcharge du bureau (v4 rejeté) ; corvées répétitives (contrats, courrier).

### 1.3 Jour de match

Avant-match (tunnel) → direct 3D → entracte 2D → direct → après-match.
- État émotionnel : tension, attention soutenue, plaisir de lire le jeu ; frustration si impuissance.
- Besoin : lire score, temps, phase et événement en moins de 2 secondes ; pouvoir agir (changement, consigne) sans perdre le fil ; arrêt/pause toujours accessibles ; ne jamais être éjecté en plein match (décision du 16/11).
- Risque : HUD qui masque l'action ; infos seulement en couleur ; texte du journal trop petit ou trop fugace.

### 1.4 Fin de saison

Classement final, phases finales, bilan, contrats qui s'arrêtent, jeunes à promouvoir, finances, objectifs du conseil → nouvelle saison.
- État émotionnel : bilan (fierté, regret), planification, attachement au « projet ».
- Besoin : un récit de la saison (histoire du club, rivalités), une liste de décisions à trancher avant l'hiver, la sensation de laisser un héritage.
- Risque : pile de décisions de contrats à la fois ; bilan sans lien avec les choix du joueur.

## 2. Les 19 écrans : arrivée et « 5 secondes »

Légende : « 5 s » = ce que le joueur doit pouvoir faire ou comprendre en 5 secondes sans lire de paragraphe.

| # | Écran | Quand il y arrive | Ce qu'il doit pouvoir faire en 5 s |
|---|---|---|---|
| 01 | Écran titre + Accueil | Au lancement du jeu, puis après chaque retour au menu | Reprendre sa carrière d'un clic (bouton par défaut au focus), ou en commencer une ; voir où il en est (club, saison) |
| 02 | Création de carrière | Après « Nouvelle carrière » ; au premier lancement | Choisir une division, puis un club ; savoir quel est le niveau du club ; lancer la carrière ; gérer les packs en secondaire |
| 03 | Chargement / attente | Pendant « Continuer » (calcul de la semaine) | Comprendre que le jeu travaille et ne plante pas ; voir une progression ou un message vivant ; la sauvegarde discrète ne distrait pas |
| 04 | Bureau | Après chargement, retour au centre à tout moment | Voir le prochain match, ce qui est urgent (3 priorités), et lancer l'action suggérée ; lire l'avis de Gabi |
| 05 | Réception | Badge de courrier du bureau ; chaque semaine | Repérer les messages qui demandent une réponse, ouvrir le premier, répondre ; filtrer par dossier |
| 06 | Presse | Quand le joueur veut lire la presse (entrée par le rail ou le Bureau) | Lire le journal du jour, l'historique et les portraits. Retiré le 29/11/2026 : voir s'il y a une conférence à donner et la lancer (les interviews arrivent par le courrier de la Réception) |
| 07 | Effectif | Depuis la barre latérale ; depuis une alerte du bureau | Trouver un joueur (recherche, filtres, tri), voir ses points forts et son état ; ouvrir sa fiche |
| 08 | Fiche joueur | Clic sur un joueur depuis l'effectif, la composition, le recrutement | Comprendre qui il est (poste, niveau, potentiel, état, contrat) ; agir : prolonger, comparer, retour |
| 09 | Recrutement / contrats | Alerte de contrats, profil à suivre, fenêtre de transferts | Voir les pistes prioritaires, comparer deux profils, ouvrir une négociation ; voir l'argent disponible |
| 10 | Composition + plan de jeu | Après la préparation, avant chaque match ; depuis le bouton « Préparer le match » | Voir si le XV est valide, changer un poste, voir l'impact ; régler les consignes ; valider |
| 11 | Préparation + entraînement | Début de semaine ; veille de match | Lire la forme de l'adversaire (V/N/D) et son danger principal ; régler la charge d'entraînement de la semaine |
| 12 | Avant-match | Juste avant le coup d'envoi | Comprendre que le match va commencer ; lancer ou passer le tunnel ; vérifier la composition (dernier recours) |
| 13 | Match en direct (HUD 3D) | Après le tunnel | Lire score, temps, phase, dernier événement ; changer de caméra ; mettre en pause ; ouvrir Équipe |
| 14 | Entracte 2D du match | Mi-temps ; arrêt demandé ; pause tactique | Comprendre qui domine (possession, occupation, momentum) ; faire un changement ; choisir une vitesse ; écouter Gabi |
| 15 | Après-match | Sifflet final | Voir le score et la note ; comprendre pourquoi (3 leviers max d'abord) ; continuer vers la semaine |
| 16 | Calendrier + classement + rivalités | Depuis le bureau (prochains matchs, classement) ; fin de saison | Voir la date et l'adversaire suivants, sa place au classement ; repérer les phases finales |
| 17 | Finances | Alerte du conseil ; avant un transfert ; en fin de saison | Savoir s'il est dans le vert, combien il peut dépenser ; repérer ce qui pèse (salaires) |
| 18 | Club (stade, installations, staff, direction, histoire) | Décisions à moyen terme ; objectifs du conseil ; fin de saison | Choisir un onglet ; voir ce qu'il peut améliorer et à quel prix ; lire l'état de la direction |
| 19 | Formation (page unique : Centre retiré, suivi des jeunes dans l'onglet Progression) | Cycle de formation ; fin de saison ; alerte « espoir » | Voir les jeunes à décider (promouvoir, garder, libérer) ; suivre un parcours |

## 3. Points de friction à traiter (par ordre d'effet)

1. Premier bureau trop dense pour un nouveau joueur : prévoir un état « première semaine » où une seule action est mise en avant (à valider avec la direction artistique).
2. Corps de texte trop petit au bureau et à l'effectif (voir accessibilité) : une lecture de 5 secondes y est impossible.
3. Chargement (03) : doit toujours dire ce qu'il fait ; si bloqué, une sortie claire.
4. Fin de saison : regrouper les décisions de contrats dans une file de tâches, pas dix alertes isolées.
5. Après-match (15) : montrer d'abord trois causes, le reste derrière « voir plus » (progressive disclosure).
6. Raccourcis du pied de page (« Espace Suite », « 1 à 9 Menus », « Échap Menu » sur un écran principal / « Échap Retour » dans une fiche, « Ctrl F Rechercher », « F1 Aide ») : à vérifier qu'ils fonctionnent partout et qu'ils s'affichent avec un contraste suffisant (voir accessibilité).

## 4. Suite

- Valider le parcours première heure avec un test de jeu non guidé (3 à 5 personnes, mesure : temps jusqu'au premier match complet, nombre d'abandons).
- Spécifier ensuite par écran avec `/ux-design <écran>`, en commençant par bureau, composition, direct et après-match.
