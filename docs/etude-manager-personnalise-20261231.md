# Le manager : ce que ton passé change (étude du 31/12/2026)

Demande de Léo : rendre la personnalisation du départ plus évoluée et imaginer ses conséquences en carrière.
**Suite (31/12/2026)** : Léo a choisi 1 A, 2 A, 4 A. Les lots « Petit » et « Moyen » sont codés (`native/engine/passe-manager.cjs`,
marque `passeManager`, écrans `creation_passe.gd`). Sur le diplôme, il n'a pas suivi le conseil : il reste choisi au départ et le
suivant se passe en carrière (seconde PR). L'écran n'affiche ni « Plus tard » ni « Et ensuite ? ». Le reste du document est l'étude
telle qu'elle lui a été présentée.

**Étude seule : aucun code de jeu.** Prototype jetable retiré de la branche (dernier état : commit `83e4563b`).

Statuts : **vérifié** = lu dans le code ou vu à l'écran ; **proposé** = à trancher ; les durées et les effets chiffrés
proposés n'ont pas été simulés.

## 1. L'existant (vérifié)

Quatre écrans (Identité, Visage, Parcours, Personnage), puis Club et Carrière. `identite-manager.cjs` contrôle et
enregistre tout dans `S.identiteManager`, avec la mention « aucun effet de jeu ». Recherche dans tout `native/engine`,
`dist` et `native/godot` : **aucune règle de carrière ne lit ces choix**.

| Choix | Ce qu'il fait vraiment aujourd'hui |
| --- | --- |
| Homme / femme | Accords des textes et mots de la réputation ; filtre les visages. Aucun effet de jeu : à garder ainsi |
| Prénom, nom, visage | Organigramme, Carrière. Le visage pris n'est pas donné à un arbitre |
| Naissance | Âge sur la fiche Carrière, filtre des visages |
| Nationalité | Drapeau sur la fiche Carrière. Les sélections ne la regardent pas |
| Club de cœur | Une phrase possible de Gabi au vestiaire et de la presse à l'arrivée, puis plus rien |
| Passé et ancien poste | Même phrase possible, plus la fiche Carrière |
| Caractère | Même phrase possible, plus la fiche Carrière |
| Ton rugby | Fiche Carrière seulement (la « une » n'existe que dans l'aperçu de création) |
| Diplôme | Fiche Carrière seulement. Élite est gratuit : dès qu'il aurait un effet, ce serait le choix évident |
| Surnom | Organigramme |
| Ville, spécialités, « on t'appelle », tenue, couleurs, accessoire | **Jamais relus après la création.** Gabi répond « Bien reçu, patron » dans l'aperçu, puis ne le dit plus |

Les choix qui comptent sont à l'étape suivante : club ou sélection, club créé, défi de départ, date de départ, niveau
des joueurs varié, qualités précises ou en fourchette, championnats suivis. La réputation de départ vient du club, de la
confiance et du classement, jamais du passé du manager. La langue n'existe nulle part dans le moteur.

Image : `manager-actuel.jpg` (les quatre écrans d'aujourd'hui).

### Où brancher des conséquences

| Système existant | Ce qu'il permet |
| --- | --- |
| Entretiens (`conversations.cjs`) | réaction de chaque joueur bornée, caractères, paroles rompues, mémoire |
| Causeries (`match-talks.cjs`) | six tons, usure d'un ton répété |
| Presse (`press.cjs`) | conférence d'arrivée, affiches, promesses |
| Directions des clubs (`club-directions.cjs`) | l'entraîneur nommé de chaque club, avec ses traits ; il peut être renvoyé |
| Connaissance des joueurs (`player-knowledge.cjs`) | fourchettes plus ou moins larges selon l'observation |
| Réputation et parcours (#2165) | titres, montées, renvois ; un club peut écrire l'été |
| Mémoire longue (#2172), mémoire des joueurs | anciens joueurs, souvenirs, départs |
| Dilemmes, imprévus, courrier | un choix, une suite plus tard |
| Renvoi, cap du président | à **ne pas** toucher : le passé ne doit jamais faire renvoyer |

## 2. Ailleurs

| Jeu | Ce qu'il fait | Leçon |
| --- | --- | --- |
| Football Manager 26 | Le niveau de joueur et les rôles tenus fixent la réputation, les diplômes les qualités d'entraîneur ; styles et traits donnent des tendances, gagnées ou perdues en carrière ([création](https://www.footballmanager.com/the-dugout/creating-your-manager-fm26), [présentation](https://www.footballmanager.com/node/987)) | **À prendre** : les tendances qui évoluent. **Piège** : passé et diplômes sont une difficulté déguisée |
| FM24, essai d'un joueur | Meilleur dossier : diplôme le plus haut et passé d'international mondial ([Sortitoutsi](https://sortitoutsi.net/content/70799/experiment-coaching-badges-vs-past-playing-experience-what-actually-matters)) | Un choix gratuit et toujours meilleur n'est pas un choix |
| Motorsport Manager | Un passé de politicien pèse sur les votes du règlement ; dilemmes aux issues toutes coûteuses ([TV Tropes](https://www.tvtropes.org/pmwiki/pmwiki.php/VideoGame/MotorsportManager), source secondaire) | **À prendre** : un passé ouvre une action, pas un pourcentage |
| Tennis Manager 2024 | On crée son personnage et ses domaines maîtrisés, puis une académie, dont la taille fait la difficulté ([Softpedia](https://www.softpedia.com/reviews/games/pc/tennis-manager-2024-review-537585.shtml)) | La difficulté se choisit avec le club, à part |
| Pro Cycling Manager 2021 | Le guide de la carrière parle du choix ou de la création de l'équipe, pas d'un passé de manager ([guide](https://web.cyanide-studio.com/games/cycling/2021/pcm/guide/career)) | Rien à reprendre. Absence dans le guide, pas preuve d'absence dans le jeu |
| Bannerlord | Histoire en étapes, chaque réponse ajoute des points affichés ([Prima Games](https://primagames.com/gaming/mount-blade-ii-bannerlord-guide-character-creation-cultures-and-skills)) | **À prendre** : effet montré avant de choisir. **Piège** : on finit par additionner des points |
| EA FC 24 | Côté personnage, surtout des vêtements et accessoires ([EA](https://ea.com/games/ea-sports-fc/news/fc-24-career-deep-dive)) | Décor : agréable, facultatif |

Règles retenues : un passé amène **des gens et des situations**, pas des points ; l'effet est montré avant le clic ; chaque
appui a son poids ; les actes finissent par compter plus que la création.

## 3. Proposition

### Le parcours

1. **Identité** : inchangé (nom, âge, pays, club de cœur). 2. **Visage** : inchangé.
3. **Ton passé** : passé, poste, rugby défendu, caractère ; à droite, ce que ça change.
4. **Ta fiche** : portrait et cinq lignes « appui / poids / durée ». « Surnom et tenue » devient un bouton facultatif.

Tout est présélectionné : il reste à taper un nom, choisir un visage et un club. Objectif de moins de deux minutes,
**à chronométrer avec Léo** (non mesuré). Le début rapide (#2168) ne change pas. L'escalier du diplôme quitte l'écran (il
ne sert à rien) ; la donnée reste enregistrée.

### Règles d'équilibre

- Un cran au plus, dans les bornes que le système touché a déjà. Jamais sur la note d'un joueur, le score, l'argent, la
  réputation de départ, la confiance du président ou le renvoi.
- Pas plus de trois scènes liées au passé par saison. Choix stable après rechargement, sans toucher au hasard de la carrière.
- Le sexe et la nationalité ne donnent **aucun** appui ni poids. Seule une langue parlée, choisie, peut compter.
- Tout le monde nommé existe déjà dans la carrière (entraîneur ou joueur en poste) : rien d'inventé après coup.

### Le passé

| Choix | Au début | En saison | Après plusieurs saisons | Appui / poids |
| --- | --- | --- | --- | --- |
| International | Première causerie écoutée ; première question de presse sur ton nom | Les jeunes viennent te voir ; après deux défaites, « il jouait mieux qu'il n'entraîne » | La fiche ne garde le titre d'ancien que si le banc n'a rien donné | Écoute immédiate / presse plus vite sur toi |
| Pro | Un ancien coéquipier, entraîneur d'un club de ton championnat, t'écrit | Deux retrouvailles, une habitude de son équipe dans le dossier du match | Remercié, il te demande une place dans ton staff | Tu le connais / il te connaît |
| Amateur | Les cadres te testent au premier entretien | Tribunes patientes ; le bénévole de ton ancien club te signale un joueur à voir | Une montée : ton ancien club t'invite | Public indulgent / cadres à convaincre |
| Formateur | Un joueur formé par toi évolue ailleurs, et le dit | Il prête l'oreille si tu l'appelles ; un cadre te reproche de préférer les jeunes | Il devient cadre, ou arrive chez toi en fin de contrat | Un joueur t'écoute / les cadres comptent leurs minutes |
| Préparateur | Tu parles charge avec le staff dès la reprise | Le signe de fatigue arrive un jour plus tôt ; le préparateur en place n'aime pas être corrigé | Il s'affirme ou s'en va : dilemme | Fatigue vue tôt / staff susceptible |
| Analyste | Dossier du premier adversaire plus fourni | Une ligne de plus avant les affiches ; « viens nous voir sur le terrain » | Les adversaires changent leurs habitudes contre toi | L'adversaire lu / vestiaire à apprivoiser |

Scènes :

- **Lettre (pro)** : « Alors ça y est, tu prends un banc ? Huit ans dans le même vestiaire, je sais déjà ce que tu diras à la pause. »
- **Dilemme (pro, saison 3)** : ton ancien coéquipier est libre et demande un poste. *L'engager* : ton adjoint en place le
  prend mal. *Lui dire non en face* : il reviendra t'affronter ailleurs. *Lui proposer les jeunes* : il accepte, ou se vexe.
- **Joueur (formateur)** : « Coach, à dix-sept ans vous m'avez mis sur le banc pour un sac mal rangé. Je le range encore. »
- **Vestiaire (amateur)** : le capitaine, au premier entretien : « Ici, on ne vous connaît pas. Montrez-nous un entraînement. »
- **Presse (international)** : « Vous n'avez perdu que deux fois de suite dans votre carrière de joueur. Ça fait quoi, ici ? »
  seulement si le fait est vrai dans la carrière ; sinon une tournure sans chiffre.

### Les autres choix

| Choix | Au début | En saison | Après plusieurs saisons | Appui / poids |
| --- | --- | --- | --- | --- |
| Poste joué | Les joueurs du poste te guettent | Fourchette plus serrée sur ce poste chez les autres clubs | Un jeune du poste te cite comme modèle | Œil sûr / remplaçants du poste plus pressés |
| Rugby défendu | La presse l'annonce, les postes concernés suivent | Comparé à ce que l'équipe joue **vraiment** | La fiche garde le rugby joué, pas l'annoncé | Adhésion rapide / rappel si tu fais l'inverse |
| Équilibre | Personne à convaincre | Aucun rappel | Un style finit par apparaître | Liberté / aucun camp derrière toi |
| Calme | Ton rassurant crédible | Il s'use moins vite ; ta colère porte moins | Remplacé si tu cries souvent | Rassure / colère peu crue |
| Passionné | Ton colérique crédible | Il s'use moins vite ; ton calme rassure moins | Idem | Secoue / rassure moins |
| Méthodique | Ton exigeant crédible | Il s'use moins vite ; l'enthousiasme sonne faux | Idem | Cadre / enflamme moins |
| Franc | Les refus passent mieux | Une parole rompue coûte un cran de plus | « Tient parole », ou l'inverse | Refus acceptés / promesses surveillées |
| Club de cœur, dirigé ailleurs | La presse le relève | Ses deux matchs sont des affiches | Il t'écrit de préférence si son banc se libère et que ton parcours le permet | Une porte / défaites qui font jaser |
| Club de cœur, dirigé | Tribunes chaleureuses | Elles sont plus déçues d'un derby perdu | Partir est une vraie lettre d'adieu | Accueil / attente |

Scènes : un remplaçant à ton ancien poste, « vous savez ce que c'est, attendre derrière un titulaire » ; en novembre, la
presse, « vous annonciez du jeu, vous tapez plus que tous les autres » ; à la veille du match contre ton club de cœur,
Gabi : « Ce soir, tu gardes tes souvenirs dans la voiture. »

### Gardés pour le gros lot

- **Diplôme « en poche » ou « à passer cette saison »** : à passer, quelques séances sont dirigées par ton adjoint et un
  tuteur t'écrit ; en juin, le diplôme compte dans ton parcours. En poche : saison tranquille, rien à gagner. Le règlement
  français prévoit bien l'exercice en cours de formation, pour la durée de la convention, et exige un DESJEPS ou un BE 2
  en Top 14 et Pro D2 ([article 351, saison 2023-2024](https://api.liguenouvelleaquitaine.ffr.fr/wp-content/uploads/2023/07/article-351_2023-2024.pdf), à relire pour 2026-27).
- **Une deuxième langue** : le joueur qui la parle se confie plus tôt ; les autres remarquent qui tu reçois. L'anglais
  serait le meilleur choix partout : le donner à tous et faire choisir une autre langue. Celle du pays s'apprend en y travaillant.

### Écartés

Points à répartir, bonus en %, budget ou réputation selon le passé, région (déjà portée par le club de cœur et les enfants
du pays), entente automatique avec les compatriotes, effets de la tenue, spécialités (elles doublent le passé).

### Le manager évolue

Chaque été, la fiche se relit sur des faits déjà mémorisés : *Lance les jeunes*, *Tient parole*, *Homme des derbys*, *Fidèle*,
*Bâtisseur*. Trois traits au plus, avec appui et poids. Un trait né de la création s'efface si deux saisons le contredisent.
Le manager renvoyé garde sa fiche : elle le suit dans le club suivant.

## 4. Trois lots

| Lot | Contenu | Gain | Effort | Risques | Marque de journal |
| --- | --- | --- | --- | --- | --- |
| **Petit** : on t'écoute | Gabi t'appelle comme demandé, surnom et rugby repris par la presse, diplôme retiré de l'écran, spécialités et ville masquées | Les choix déjà faits se voient enfin | 1 PR | Faible : textes répétés | Aucune (affichage) |
| **Moyen** : ton passé te suit | Écrans « Ton passé » et « Ta fiche », cinq lignes appui / poids, première lettre, retrouvailles, club de cœur | Deux carrières ne démarrent plus pareil | 2 à 3 PR | Équilibre des entretiens et causeries ; vérité des textes ; vie d'un entraîneur adverse renvoyé | `passeManager`, posée à la création |
| **Gros** : tu deviens quelqu'un | Fiche réécrite chaque été, coéquipier qui demande une place, diplôme à passer, langue, dilemmes | La carrière raconte ton manager sur dix saisons | 4 à 6 PR | Répétition, saisons longues à simuler, cumul avec la réputation | `managerVivant`, distincte |

**Conseil : petit et moyen ensemble, puis jouer une saison avant le gros.** Le petit seul resterait du décor. Le gros
d'abord construirait une évolution sans base. Les lignes « Plus tard » et « Et ensuite ? » des images n'apparaissent dans
le jeu qu'avec le gros lot : l'écran ne promet jamais ce qui n'existe pas.

Preuves à demander au lot moyen : même carrière au bit près sans la marque ; six passés sur trois graines et deux
saisons, écarts de classement et de confiance dans le bruit ; aucun passé meilleur partout ; rechargement identique.

## 5. Choix pour Léo

1. Ampleur : **A petit + moyen ensemble (conseillé)** ; B petit seul.
2. Force : **A petits effets montrés (conseillé)** ; B histoires seulement, aucun effet.
3. Diplôme : **A retiré de l'écran, il revient plus tard en « à passer » (conseillé)** ; B gardé en escalier, décoratif.
4. Surnom et tenue : **A bouton facultatif sur la fiche (conseillé)** ; B étape à part comme aujourd'hui.

Le point 3 et le point 4 reviennent sur des maquettes validées le 07/12/2026 : rien ne change sans accord.

## 6. Images

Vrai Godot, vrais composants, noms inventés, rendu en ligne ; contrôle automatique à 1280×720 et 1920×1080 : aucun texte
coupé ni hors de son panneau. Clics, version féminine, 2560×1440 et les cinq autres passés : non vérifiés.

- `manager-choix-1080.jpg`, `manager-choix-720.jpg` : « D'où viens-tu ? »
- `manager-fiche-1080.jpg`, `manager-fiche-720.jpg` : « Ce que ton passé change »
- `manager-actuel.jpg` : les quatre écrans d'aujourd'hui
