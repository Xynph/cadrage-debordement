# Attributs du staff et du manager : conception (étape 1, 31/12/2026)

Décision de Léo : « Il faut que chaque membre du staff ait les mêmes attributs, juste plus ou moins élevés en fonction de leur rôle
et compétences, capacités ». Même grille pour le manager. **Aucun code de jeu écrit** : cette note, un calcul d'essai
(`scripts/esquisse-attributs.cjs`) et une mise en scène jetable des deux fiches.

Statuts : **vérifié** = lu dans le code ou calculé sur les 3 104 membres du staff du Monde ; **proposé** = à coder puis à mesurer.
Aucune carrière n'a encore été simulée avec ces règles.

## 1. La grille : 19 attributs, de 1 à 20

L'importance va de 0 à 4. En gras, les attributs du métier (3 et 4), montrés en premier.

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
  niveau compte déjà). Écart limité à 8 points de niveau sur 100 ;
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
| Juger le staff | avis sur les candidats | attributs d'un candidat montrés en fourchette, plus ou moins large | existant, puis nouveau |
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

- **Fiche du staff** : les attributs du métier en grand, avec un repère blanc (la moyenne du métier) et l'effet en clair ; les autres en
  petit. La carte remplace « Qualités », qui ne montrait que le niveau en lettre, déjà dans le bandeau. L'effet du service, l'avis des
  dirigeants et les postes pourvus quittent cette fiche ; ils restent dans Staff › Services.
- **« Ta fiche »** : les attributs au centre, avec ce que tes choix ont déplacé ; à droite, les appuis et les poids déjà validés, resserrés.
  La colonne « Durée » disparaît.
- Étape 2 : mêmes attributs du poste dans la liste des candidats, la comparaison, et en direct dans « Ton passé ».
- Un candidat se lit en fourchette, un membre du club en valeur exacte.

Images : vrai Godot, vraies fiches, proposition posée par-dessus ; contrôle automatique en 720, 1080 et 1440 (rien de coupé ni
superposé, 12 px au moins). Non vérifié : version féminine, autres métiers et autres passés, clic, liste des candidats et comparaison.

## 6. Étape 2, seulement après accord

Deux PR en brouillon (manager, puis staff), une marque de journal chacune, anciennes carrières identiques au bit près. Mesure en ligne,
plusieurs graines, trois saisons au moins : manager puis staff faible, moyen, fort (classement, points, progression, blessures, masse
salariale) ; le Monde entier avec et sans la règle (niveaux, dettes, domination). Critère : l'écart entre deux effectifs pèse nettement
plus que manager et staff réunis ; sinon les bornes baissent. **Chiffres montrés à Léo avant toute fusion.**

## 7. Choix pour Léo

1. Les entraîneurs en place font-ils progresser les joueurs ? **A oui, ±3 % au plus (conseillé)** ; B non, les attributs n'agissent que
   là où le staff agit déjà, et cinq d'entre eux seraient presque décoratifs.
2. L'âge du staff : **A change le profil, pas le niveau ni le salaire (conseillé)** ; B vrai déclin après 60 ans, salaires compris.
3. Candidats du staff : **A en fourchette, resserrée par « Juger le staff » (conseillé)** ; B valeurs exactes.
