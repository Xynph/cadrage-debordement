# Attributs du staff et du manager : conception (étape 1, 31/12/2026)

Décision de Léo : « Il faut que chaque membre du staff ait les mêmes attributs, juste plus ou moins élevés en fonction de leur rôle
et compétences, capacités ». Même grille pour le manager.

**Décisions de Léo du 31/12, 14 h 29 (elles priment sur la suite de cette note) :**

1. **Une grille fixe des 19 attributs**, même ordre et même place pour tout le monde (staff de tous métiers, manager, candidats,
   comparaison). Un sélecteur de rôle met en surbrillance les attributs utiles, comme les rôles de la fiche joueur : vert pour les
   clés (importance 3 et 4), bleu pour les utiles (2). Par défaut, le métier de la personne. Plus de grande colonne par métier.
2. **Entraîneurs en place** : effet sur la progression, ±3 % au plus.
3. **L'âge** change le profil, jamais le niveau ni le salaire.
4. **Candidats : chiffres exacts.** En fourchette seulement dans une carrière créée avec « Qualités des joueurs : En fourchette »
   (réglage existant, `S.qualitesJoueurs`), qui commande donc aussi le staff. « Juger le staff » garde un effet dans les deux cas : avis
   sur les candidats, et largeur des fourchettes quand elles existent.

## 1. La grille : 19 attributs, de 1 à 20

L'importance va de 0 à 4. En gras, les attributs du métier (3 et 4).

| Attribut | Manager | Adjoint | Avants | Arrières | Défense | Resp. prépa | Prépa | Réathlé. | Médecin | Kiné | Analyste | Recruteur | Formation | Team manager | Intendant |
| --- | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| Attaque | **3** | **3** | 1 | **4** | 1 | 0 | 0 | 0 | 0 | 0 | 2 | 1 | 2 | 0 | 0 |
| Défense | **3** | **3** | 2 | 1 | **4** | 0 | 0 | 0 | 0 | 0 | 2 | 1 | 2 | 0 | 0 |
| Conquête | **3** | 2 | **4** | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 1 | 1 | 1 | 0 | 0 |
| Jeu au pied | 1 | 1 | 0 | **3** | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 1 | 0 | 0 |
| Technique | 2 | 2 | **3** | **3** | 2 | 0 | 0 | 1 | 0 | 0 | 0 | 1 | **3** | 0 | 0 |
| Physique | 1 | 1 | 2 | 1 | 2 | **4** | **4** | **3** | 1 | 2 | 0 | 0 | 1 | 0 | 0 |
| Tactique | **4** | **4** | 2 | **3** | **3** | 0 | 0 | 0 | 0 | 0 | **4** | 2 | 1 | 0 | 0 |
| Travail avec les jeunes | 2 | 2 | 1 | 1 | 1 | 1 | 2 | 1 | 0 | 0 | 0 | 2 | **4** | 0 | 0 |
| Détermination | **3** | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 |
| Discipline | **3** | **3** | 2 | 1 | **3** | **3** | **3** | **3** | 2 | 2 | 2 | 1 | 2 | **3** | **4** |
| Adaptation | 2 | 2 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | **3** | 1 | **3** | **3** |
| Motivation | **4** | **3** | **3** | 2 | **3** | 2 | 2 | 2 | 1 | 1 | 0 | 0 | 2 | 1 | 1 |
| Gestion des hommes | **4** | **4** | 2 | 2 | 2 | **3** | 2 | **3** | **3** | **3** | 1 | 1 | **3** | **4** | 2 |
| Juger le niveau | **4** | **3** | **3** | **3** | **3** | 0 | 0 | 0 | 0 | 0 | **3** | **4** | **3** | 0 | 0 |
| Juger le potentiel | **3** | 2 | 1 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 1 | **4** | **4** | 0 | 0 |
| Juger le staff | **3** | 2 | 1 | 1 | 1 | 2 | 0 | 1 | **3** | 1 | 0 | 2 | 1 | 2 | 0 |
| Négociation | **3** | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | **3** | 1 | **4** | **3** |
| Soins | 0 | 0 | 0 | 0 | 0 | 2 | 1 | **4** | **4** | **4** | 0 | 0 | 0 | 0 | 0 |
| Analyse | 0 | 2 | 1 | 1 | 2 | **3** | **3** | 2 | 2 | 1 | **4** | 2 | 1 | 1 | 0 |

Un entraîneur sans spécialité compte comme un adjoint. Un poste hors de la liste (communication, secrétariat) compte comme un intendant.

## 2. D'où viennent les valeurs du staff

- La moyenne des attributs du métier, pondérée par l'importance, vaut le niveau actuel divisé par 5 : niveau 65 → 13. Le niveau,
  sa lettre et le salaire ne bougent pas.
- Le reste vient de l'identifiant (toujours le même tirage pour la même personne), de l'âge et du passé de joueur. Les plus jeunes
  s'adaptent mieux et tiennent la salle ; les anciens jugent et mènent mieux les hommes. Un ancien pilier garde de la Conquête, un
  ancien ouvreur du Jeu au pied et de la Tactique.
- **Rien dans la sauvegarde** : tout se recalcule à la demande.
- **Vérifié par le calcul d'essai** : moyenne du métier égale au niveau à 0,04 point près dans chacun des 14 métiers, 12 à 13 en
  moyenne dans le métier, 7 à 9 ailleurs. Sur 2 665 paires de même métier et de même niveau, aucun profil identique et 1,8 point d'écart
  moyen par attribut du métier. Exemple : deux entraîneurs des avants de niveau 62, Motivation 11 pour l'un, 13 pour l'autre.

**Progrès et déclin.** Aujourd'hui l'âge ne change **pas** le niveau d'un membre du staff (vérifié) : seuls montent la clause de formation
(+2) et les investissements du club (+1 à la fois). Proposé : garder ce rythme pour le niveau, donc les salaires ; l'âge déplace le
profil d'environ un demi-point en dix ans, à moyenne égale. Un vrai déclin du niveau changerait les salaires : choix à part.

## 3. Ce que chaque attribut change

Deux repères, pour que le jeu moyen reste celui d'aujourd'hui :

- effets **existants** : l'attribut remplace le niveau dans le calcul. Repère : un collègue moyen du même métier et du même niveau (le
  niveau compte déjà). Écart limité à 4 points de niveau sur 100 (8 dans la première mesure : un staff fort pesait trop) ;
- effets **nouveaux** (séances) : le niveau n'y comptait pas. Repère : la moyenne du métier dans un club du même rang. Un meilleur
  entraîneur y gagne donc vraiment. Les images montrent, elles, la moyenne du métier dans tout le Monde.

| Attribut | Staff | Manager (10 = neutre) | Branchement |
| --- | --- | --- | --- |
| Attaque | séances de lancements et de jeu de ligne : ±3 % | ±1,5 % | nouveau pour le staff de base |
| Défense | séances de plaquage et de placement : ±3 % | ±1,5 % | nouveau |
| Conquête | séances de mêlée et de touche : ±3 % | ±1,5 % | nouveau |
| Jeu au pied | séances de jeu au pied : ±3 % | ±1,5 % | nouveau |
| Technique | séances de passes et de mains : ±3 % (jeunes du centre pour la formation) | ±1,5 % | nouveau |
| Physique | force et vitesse ±3 % ; prévention des postes en plus : 4 à 6 % au lieu de 5 % | ±1,5 % | nouveau, puis existant |
| Tactique | lecture du plan adverse (analyste, sinon adjoint) | risque d'erreur ±20 % | existant |
| Travail avec les jeunes | qualité des jeunes qui arrivent au centre, borne actuelle ±1,5 | 21 ans et moins : ±2 % | existant |
| Détermination | clause de formation : +1 à +3 au lieu de +2 | moral perdu après une défaite : ±0,5 point | existant |
| Discipline | oublis et erreurs dans la tâche confiée | le ton exigeant s'use de ±15 % | existant |
| Adaptation | dans un nouveau club, son écart compte à moitié pendant 2 à 8 semaines | confiance d'un joueur qui te découvre : ±3 sur 100 | nouveau, puis existant |
| Motivation | causerie quand il dirige le match à ta place | causerie : ±0,25 sur une échelle de -3 à 3 | existant |
| Gestion des hommes | mentorat (entraîneurs, formation), entretiens avec toi (autres) | un match de plus ou de moins avant qu'un joueur réclame | existant |
| Juger le niveau | feuille du staff, lettres, rapports et délai du recruteur | largeur du premier rapport | existant |
| Juger le potentiel | erreur sur le potentiel affiché | erreur ±10 % | existant |
| Juger le staff | avis sur les candidats (et largeur des fourchettes si la carrière en a) | de même | existant |
| Négociation | estimation des prix (recruteur), billetterie (team manager, intendant) | demande de l'agent : ±1 % | existant |
| Soins | postes en plus : 8 à 12 % au lieu de 10 % ; minutes conseillées au retour | **aucun** | existant |
| Analyse | fiabilité du dossier adverse ; fatigue vue plus tôt (préparateurs) | **aucun** | existant |

**Manager sans effet branchable : Soins et Analyse.** Personne ne demande au manager de soigner ou de faire la vidéo ; Analyse
doublerait Tactique. Ils restent sur sa fiche, en gris, **hors du total**, et ne servent jamais de contrepartie.

**Bornes d'ensemble.** Manager, diplôme et staff réunis : au plus ±6 % sur le travail d'une semaine, dans la borne de ±12 % qu'a déjà
le contenu des séances. Jamais le score, la note d'un joueur, l'argent, la confiance du président ni le renvoi.

**Vérifié, et important** : les entraîneurs en place n'ont aujourd'hui **aucun** effet sur la progression ; seuls les postes en plus en
donnent, et leur bonus ne regarde pas la qualité de la personne. Les cinq premières lignes sont donc de **nouveaux** effets. C'est ce
qui fait d'une embauche un vrai choix, et c'est le point à mesurer en premier.

**Les autres clubs** suivent la même règle : grâce au repère du même rang, un grand club ne gagne rien du seul fait d'être grand.

## 4. Le manager

- Base 9 partout. Passé, poste, rugby et caractère **déplacent** des points : la somme de chaque choix est nulle. Pas de points à
  répartir.
- Le passé pro donne Tactique et Technique +2, Attaque, Défense et Conquête +1 ; il coûte Négociation -3, Jeunes et Juger le staff -2.

| Diplôme de départ | Total (17 attributs) | Valeur la plus haute possible en carrière |
| --- | :-: | :-: |
| Fédéral | 153 | 14 |
| National | 160 | 16 |
| Supérieur | 167 | 18 |
| Haut niveau | 174 | 20 |

Vérifié sur les 864 combinaisons de chaque diplôme : total unique, valeurs de départ entre 4 et 16. Trois totaux sur quatre sont sous le neutre (170) :
le manager débutant part un peu en dessous du jeu d'aujourd'hui, le plus diplômé un peu au-dessus.

- **Progression** : un diplôme passé donne 7 points. Sinon, au plus 3 points par saison, chacun né d'actes déjà mémorisés (jeunes
  lancés, promesses tenues, causeries réussies, contrats signés, style joué). Plus la valeur est haute, plus il en faut. Chaque hausse est
  annoncée avec sa raison. Aucune baisse.
- **Un haut diplôme** relève les attentes de la presse et des joueurs (déjà en place) et laisse moins à gagner.

## 5. À l'écran

- La grille fixe (quatre colonnes : Terrain, Mental, Jugement, Spécialités) sert partout. Seule la surbrillance change avec le rôle choisi.
- L'effet en clair d'un attribut s'affiche dans une ligne fixe, au survol et au focus.
- **Fiche du staff** : la grille remplace « Qualités », qui ne montrait que le niveau en lettre, déjà dans le bandeau.
- **« Ta fiche »** : la même grille, avec ce que tes choix ont déplacé ; en direct dans « Ton passé ».

## 6. Étape 2

Deux PR en brouillon (manager, puis staff), une marque de journal chacune, anciennes carrières identiques au bit près. Mesure en ligne,
plusieurs graines, trois saisons au moins : manager puis staff faible, moyen, fort (classement, points, progression, blessures, masse
salariale) ; le Monde entier avec et sans la règle (niveaux, dettes, domination). Critère : l'écart entre deux effectifs pèse nettement
plus que manager et staff réunis ; sinon les bornes baissent. **Chiffres montrés à Léo avant toute fusion.**

## 7. Mesures (31/12/2026)

En ligne, club 29, `scripts/mesure-attributs.cjs --vite`. Une même graine bouge de ± 10 points dès qu'une feuille change.

| Écart fort − faible | 1re saison | 2e saison |
| --- | --- | --- |
| Effectif (76,9 contre 68,9 de note, 2 graines) | +35 points, 12,5 places | non comparable (montée ou descente) |
| Staff (niveau 80 contre 56 : le meilleur et le pire du Monde, 8 graines) | −0,6 point, 0 place | +5,9 points, 2 places |
| Séances de notre club à +3 % contre −3 %, sans autre effet (2 graines) | 0 | +2,5 points |

- Staff, deux saisons ensemble : **+2,6 points ± 2,7 et 1 place**. Le même échange sans la règle : −2,5 points ± 2,5 (12 saisons comparables).
  Les 22-25 ans gagnent environ 0,3 point de note de plus par saison ; blessures et masse salariale : pas d'écart net.
- Première borne des effets de jugement (±8 points de niveau) : +8,8 points la 1re saison (4 graines). Ramenée à **±4**.
- Monde avec et sans la règle : mêmes nombres de joueurs par tranche à moins de 3 % près, même domination, 0 à 3 clubs en dette.
- Non mesuré ainsi : causeries, plan adverse, négociation (le mode rapide ne les joue pas) ; leurs bornes sont testées.

**Manager à 16 partout contre 5 partout** (valeurs figées, même staff) : 7 graines, +0,4 point la 1re saison (0 dans six cas sur sept) et
+1,6 la 2e, 0,7 place ; 3 graines sur une 3e saison, +10 ± 10, trop bruité pour conclure. Manager à 10 partout : carrière identique au bit
près à une carrière sans attributs (`tests/attributs-manager-neutre.cjs`).
