# Une saison jouée comme un joueur (25/12/2026)

Carrière Monde neuve, Castres (objectif du conseil : top 8), jouée dans le vrai jeu (Godot 4.7.2 sous Linux, rendu logiciel, vrais
clics) sur `c8b10b8`. **Saison jouée en entier** : création, point avec la direction, reprise, trois amicaux, 26 journées, coupe
d'Europe, fins de contrat, récap de saison, ouverture de 2027-2028. Résultat : 12e, 7 victoires, conseil à 25/100.

Ce qui n'a pas été joué à la main : la 1re journée a été dirigée en direct ; les autres matchs sont confiés au staff, les réponses au
courrier et à la presse tirées au hasard à partir de la mi-septembre, le rythme « Express » choisi fin septembre. Aucune recrue. Rien
n'a été essayé sous Windows ; les durées ressenties ne sont donc pas celles d'un PC de joueur.

## Corrigé

1. **La reprise bloquait la première minute de jeu.** Les trois amicaux étaient déjà cochés, un clic dessus ne faisait rien et
   « LA REPRISE → » ramenait au même écran. Ils sont maintenant marqués « À valider », et un clic valide.
2. **Semaine de doublon : les internationaux au mauvais poste.** La 3e ligne star et le centre partis en sélection étaient annoncés
   comme deuxièmes lignes, l'ouvreur comme numéro 8, avec des remplaçants de ces postes-là. Chacun est à son poste.
3. **Réponse au courrier refusée pendant une conférence de presse en attente** (fenêtre « Ta décision n'a pas été appliquée »).
   Courrier, dilemme et imprévu restent possibles ; le rendez-vous reste dû avant d'avancer.
4. **Dilemme sans sortie visible** une fois le choix fait. Bouton « Fermer ».
5. **Quatre prochains matchs différents avant la saison.** La barre annonçait la 1re journée à 35 jours, le Bureau « Mon XV pour
   samedi » à deux mois du match, son calendrier oubliait les amicaux, et l'amical de 18 h se jouait à 16 h. Une seule réponse partout.
6. **« Aucun blessé », puis deux joueurs « Gêne · À évaluer ».** C'était de la fatigue : c'est écrit.
7. **Direct.** Gabi disait « Début de match équilibré » à 23-7 en seconde période ; un essai encaissé s'affichait comme un essai marqué,
   avec le liseré de l'autre équipe. L'équipe est écrite, la phrase suit le score.
8. **Courriers flous.** « Entretien individuel : le joueur veut… » ne disait pas qui ; le bilan de la direction était signé du centre
   de formation.

## À trancher par Léo

- **Nombre de courriers.** 25 à 35 par semaine de championnat, 41 la semaine du 14 septembre, à ouvrir un par un pour avancer.
  A : tel quel, « Express » pour qui veut aller vite. B : les courriers sans réponse à donner (affluence, pelouse, résultats des
  autres, homme du match) réunis en une « revue du lundi ». C : B, et un même sujet n'arrive qu'une fois (une blessure en donne quatre).
  Conseil : C.
- **Dilemme « Formation ou équipe première ».** Les trois choix coûtent 818 k€, 22 % de la caisse de Castres, sans pouvoir refuser.
  A : tel quel. B : « Couper en deux » coûte moitié moins. C : une 4e carte « Ni l'un ni l'autre », gratuite, qui fâche les deux.
  Conseil : B.
- **Avant-saison sans entraînement.** Reprise le 13 juillet, mais « Repos » presque partout jusqu'au 31 août, semaines d'amicaux comprises.
  A : tel quel, en écrivant « Préparation » au lieu de « Repos ». B : le staff programme aussi ces semaines dès l'ouverture du
  17 août. C : l'entraînement s'ouvre le jour de la reprise. Conseil : B.

## Les 18 gênes restantes, reprises le 25/12 au soir

Chaque point a été revu sur `main` après #2067, #2068, #2069 et #2070 : aucun n'avait disparu. Les numéros sont ceux de la première
liste. Les corrections du moteur portent la marque de journal `genesSaison` ; une carrière en cours se rejoue comme avant.

### Corrigé

1. **International qui se plaint de « 0 minute ».** Les matchs du club manqués en sélection ne comptent plus, ni dans le courrier
   « temps de jeu », ni dans l'entretien demandé. Il n'écrit pas non plus tant qu'il est avec sa sélection.
2. **Classement à zéro du samedi soir au lundi.** Il compte les rencontres déjà jouées dès le résultat validé, match confié au staff
   compris, et ne change plus à la clôture. La presse et le courrier du week-end lisent le même. Les autres championnats restent mis à
   jour le lundi.
4. **« Avant le 11 septembre » pour un match du 5.** Un courrier sur le prochain adversaire se répond « avant le match du 5 sept. ».
5. **Petits terrains du direct.** En petite fenêtre, six rangées régulières : numéro et note, sans recouvrement. Le nom, déjà coupé à
   trois lettres, se lit au survol ou d'un clic.
6. **Point avec la direction.** Le guichet et le soutien attendus ont leur tuile, à côté des recettes et des charges.
7. **Bulle « La feuille ».** Elle ne couvre plus « Proposition du staff » ni « Valider la feuille ».
8. **Ligne du bas.** La dernière décision ne s'y affiche que le jour même ; elle reste dans « Dernières décisions ».
9. **Objectifs publics en conférence de presse.** Les lignes se resserrent et le cadre suit.
10. **Citations du récap en 1280 × 720.** Carte plus haute, trois lignes, rien ne sort.
11. **Signature d'un jeune refusée.** La raison est écrite : du coup de sifflet final au lundi, il faut attendre la fin de la journée.
12. **« S23 ».** Des dates pour les échéances du conseil, les promesses, le carnet du vestiaire, les débuts d'un jeune et les matchs d'un
    joueur. Restent en semaines : la position dans la saison (« S5 / S46 ») et les axes des courbes.
13. **Stage.** Quatre grandes cartes, avec leurs effets écrits avant le choix.
14. **Amicaux.** « Fatigue faible, moyenne, forte ».
15. **Retours de sélection.** Un seul courrier par joueur et par jour ; « le staff le remet en route » pour un seul.
16. **Courrier du staff.** Il nomme la personne et son poste.
17. **Gabi après la réunion.** « Le conseil a parlé. Au Club, tu suis où tu en es. »
18. **Création.** Une trésorerie positive n'est plus rouge ; « Saison passée » ne se montre que si la moitié des clubs l'ont ; Gabi ne
    parle de maintien qu'à un club qui le vise. « Compétiteur » avec son accent partout.

**Direct à 1280 × 720, bas de « Mon XV » coupé.** Cause : deux conseils de Gabi, repliés sur quatre lignes, demandent plus de hauteur
que la colonne de gauche n'en a. La page grandissait et poussait la bande sous l'écran, de 24 à 50 px selon le moment où les lignes se
repliaient, d'où l'intermittence. En petite fenêtre, chaque conseil tient sur une ligne (la valeur actuelle au survol) ; s'il manque
encore de la place, le second attend. Même chose quand on réduit la fenêtre pendant que Gabi
parle : la page gardait son ancienne hauteur, elle est maintenant reposée. Le contrôle vérifie que la page tient dans son cadre, avec les conseils les plus longs.

### Le moral du vestiaire (point 3)

**Tranché le 26/12/2026 : option B**, livrée et mesurée dans [le moral du vestiaire suit les résultats](moral-vestiaire-20261226.md).

Mesuré sur quatre débuts de saison (septembre à décembre, matchs confiés au staff), rien n'est changé :

| Carrière | Réponses à la presse | Bilan | Moral moyen | Plus bas |
| --- | --- | --- | --- | --- |
| Castres | prudentes | 7 V, 1 N, 6 D | 92 | 84 |
| Castres | les meilleures pour le moral | 6 V, 1 N, 5 D | 95 | 90 |
| Castres | au hasard | 5 V, 7 D | 93 | 88 |
| Béziers Orb XV | au hasard | 6 V, 7 D | 93 | 85 |

Les conférences ne sont qu'une partie du sujet : même avec des réponses prudentes (+2 à +6), le vestiaire est presque toujours au-dessus
de 85. Une défaite coûte 5 points, une victoire en rend 6, et chaque match en redonne environ 2, même perdu. Rien ne ramène le moral
vers les résultats.

- **A : la conférence plafonnée à +3.** Simple, mais le moral resterait autour de 95 (calcul sur les mêmes séries de résultats).
- **B : chaque lundi, le moral revient d'un quart vers ce que disent les cinq derniers matchs.** Autour de 80 pour ces clubs, 67 après
  une mauvaise série, 95 quand tout gagne. Les conférences et les causeries comptent toujours, mais s'usent en quelques semaines.

Conseil : B. C'est un calcul, à confirmer par de vraies saisons si Léo la choisit, car le moral joue sur les matchs.

## Ce qui donne envie de continuer

Le point avec la direction, la causerie, l'écran du direct à 1920 × 1080, l'infirmerie, l'après-match et surtout le récap de saison.
