# Fautes réparties par poste (22/12/2026)

Marque de rejeu : `attributionMatch` (carrières nouvelles ; une carrière d'avant garde l'attribution d'avant, au fait près).

## Le problème

Le moteur ne nommait pas le fautif d'une pénalité. La feuille de match le tirait de son côté, la note le déduisait du
sien (presque toujours le talonneur en jeu courant), et le carton tombait sur un joueur au hasard parmi les quinze :
un arrière pouvait être exclu pour une faute de mêlée, et un joueur noté pour des fautes que la feuille donnait à un autre.

## La règle

Le moteur nomme le fautif dans le fait du journal (`offender`), une seule fois ; le récit, la feuille et la note lisent
ce nom, et le carton éventuel est pour lui (`dist/rugby.js`, `penaltyOffender`).

- Le fautif est choisi parmi les joueurs sur le terrain, avec un poids par maillot et par cause détaillée de la faute
  (les treize causes de l'arbitrage fin, `dist/arbitrage.js`), multiplié par l'indiscipline du joueur
  (`1,5 − discipline / 110`, comme la feuille le faisait).
- Mêlée, touche, ballon porté : avants seulement (première ligne pour la mêlée, sauteurs pour l'alignement).
- Ballon non libéré : le porteur de la course qui précède pèse cinq fois plus.
- Un joueur déjà sanctionné dans le match se surveille : son poids est divisé par 1 + le nombre de pénalités qu'il a
  déjà concédées.
- Aucun tirage ajouté : le choix se dérive du tirage du carton, déjà fait, de la minute et du compteur de pénalités.
  Le match est donc le même qu'avant jusqu'au premier carton ; ensuite le joueur exclu n'est plus le même, et la suite
  diffère (même niveau de scores, de pénalités et de cartons).

Poids par maillot (1 à 15), `POIDS_FAUTE` :

| Cause | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Hors-jeu au ruck | 9 | 6 | 9 | 8 | 8 | 12 | 13 | 10 | 5 | 2 | 2 | 5 | 5 | 2 | 1 |
| Hors-jeu de ligne | 5 | 4 | 5 | 5 | 5 | 9 | 9 | 7 | 5 | 6 | 6 | 12 | 11 | 6 | 5 |
| Entrée sur le côté | 10 | 8 | 10 | 10 | 10 | 13 | 14 | 11 | 2 | 1 | 1 | 4 | 4 | 1 | 1 |
| Mains dans le ruck | 7 | 9 | 7 | 6 | 6 | 15 | 17 | 11 | 3 | 1 | 1 | 7 | 7 | 1 | 2 |
| Ballon tenu au sol | 7 | 9 | 7 | 6 | 6 | 14 | 17 | 11 | 2 | 1 | 2 | 8 | 7 | 2 | 1 |
| Ballon non libéré | 8 | 7 | 8 | 7 | 7 | 9 | 9 | 12 | 2 | 4 | 7 | 9 | 8 | 7 | 6 |
| Scellement | 11 | 8 | 11 | 10 | 10 | 11 | 11 | 9 | 1 | 1 | 2 | 5 | 5 | 2 | 3 |
| Obstruction | 7 | 6 | 7 | 7 | 7 | 8 | 8 | 7 | 4 | 4 | 5 | 9 | 9 | 5 | 3 |
| Plaquage dangereux | 7 | 7 | 7 | 8 | 8 | 9 | 9 | 8 | 3 | 5 | 4 | 8 | 8 | 4 | 5 |
| Mêlée | 32 | 12 | 32 | 7 | 7 | 4 | 4 | 2 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Obstruction dans l'alignement | 8 | 10 | 8 | 22 | 22 | 12 | 10 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Écroulement du maul | 12 | 8 | 12 | 18 | 18 | 12 | 10 | 10 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| Entrée illégale dans le maul | 10 | 8 | 10 | 14 | 14 | 16 | 16 | 12 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

## Sources et hypothèses

Aucun relevé public ne donne la part exacte de chaque maillot. Repères retenus :

- les avants concèdent environ deux fois plus de pénalités que les arrières, et les maillots 7, 1 et 8 sont les plus
  sanctionnés, flanker côté ouvert et pilier gauche à égalité en tête, le n° 8 et le talonneur juste derrière ; une
  équipe concède une douzaine de pénalités par match ([Frame Sports, « What Indiscipline Actually Costs You »](https://framesports.ai/blog/what-indiscipline-costs-you/),
  page lue le 22/12/2026 : « des milliers de matchs » analysés, poste déduit du numéro de maillot, aucun chiffre par poste
  ni taille d'échantillon) ;
- sur un Tournoi des Six Nations, le pack d'une équipe a concédé 80 % de ses pénalités : 23 pour la première ligne,
  18 pour la deuxième, 13 pour la troisième ([RugbyPass, « Law and disorder »](https://www.rugbypass.com/plus/law-and-disorder/),
  article du 30/04/2021 sur le Tournoi 2021, lu le 22/12/2026 ; une seule équipe, fournisseur de données non nommé).

Le reste est une hypothèse de jeu, à partir de ce que chaque poste fait sur le terrain : le gratteur (6, 7, 8) est
sanctionné au sol, les piliers en mêlée et au soutien, les deuxièmes lignes en touche et sur ballon porté, les centres
en hors-jeu de ligne et à l'obstruction, les demis, ailiers et arrière rarement. Cible : avants autour de 70 %,
troisièmes lignes et piliers entre 9 et 11 % chacun, aucun maillot au-dessus de 15 %.

## Notes

La note retirait à chaque maillot un « attendu » étalonné sur l'ancienne déduction (le talonneur portait la plupart des
fautes de jeu courant). Avec le fautif nommé, l'attendu de chaque maillot est décalé (`ATTENDU_ATTRIBUE`,
`native/engine/match-notes.cjs`) pour que la note moyenne de chaque poste reste celle d'avant. Étalonnage : sur les
mêmes matchs, note avec le fautif nommé contre note d'avant (fautifs retirés du journal, carton rendu à un joueur au
hasard). Un journal sans fautif nommé (ancienne carrière) n'est pas décalé.

Reprise du 24/12/2026, maillot 6. Le premier étalonnage portait sur des matchs joués en direct, où l'ancienne déduction
(plaqueur choisi d'après le rang du fait dans le journal) lui donnait trop de fautes ; dans les matchs simulés, presque tous
ceux d'une carrière, elle ne le faisait pas. Son décalage de 0,18 le notait donc trop bas : 6,17 sur 600 matchs de carrière,
contre 6,44 à 6,77 pour les autres maillots. Sur 86 matchs de carrière notés des deux façons : 6,38 avec l'ancienne
déduction, 6,01 avec 0,18, 6,39 avec −0,4 (retenu ; 9,3 % d'hommes du match, 8 % visés). Autres maillots : écart ≤ 0,14.

## Mesures

2 000 matchs du calendrier Monde (carrière neuve, graine 827381), chacun joué depuis le même état et le même tirage
sur `main` (8c97d3b0e) et sur la branche ; « avant » : premier état de la PR #2017 (fautif repris de la règle de la note),
240 matchs à la suite, parts seulement.

Pénalités concédées par maillot (feuille de match) :

| Maillot | main | avant | après |
| --- | --- | --- | --- |
| 1 | 10,4 % | 4,5 % | 11,1 % |
| 2 | 7,7 % | 31,3 % | 8,1 % |
| 3 | 10,8 % | 10,9 % | 10,8 % |
| 4 | 8,1 % | 9,6 % | 7,7 % |
| 5 | 8,2 % | 2,1 % | 8,1 % |
| 6 | 9,8 % | 20,3 % | 9,7 % |
| 7 | 9,6 % | 3,5 % | 10,4 % |
| 8 | 8,0 % | 3,2 % | 8,9 % |
| 9 | 4,9 % | 2,1 % | 2,8 % |
| 10 | 3,1 % | 1,9 % | 2,4 % |
| 11 | 3,2 % | 2,4 % | 2,7 % |
| 12 | 4,9 % | 1,8 % | 6,1 % |
| 13 | 5,1 % | 2,5 % | 5,9 % |
| 14 | 2,9 % | 1,8 % | 3,0 % |
| 15 | 3,1 % | 1,9 % | 2,5 % |

Sur `main`, ces parts sont celles de la feuille seule : la note, elle, comptait les fautes à d'autres joueurs (la
colonne « avant » montre sa règle), et le carton à un troisième. Après : avants 74,8 %, un seul nom partout.

| Mesure (2 000 matchs) | main | après |
| --- | --- | --- |
| Pénalités sifflées | 41 486 | 41 484 |
| Cartons jaunes | 2 842 | 2 878 |
| Points par match | 43,32 | 43,34 |
| Essais par match | 6,29 | 6,29 |
| Titulaires à 4 pénalités ou plus dans un match | 399 | 84 |
| Plus grand nombre de pénalités d'un joueur dans un match | 7 | 5 |
| Cartons sur faute de mêlée donnés à un avant | 155 sur 301 | 309 sur 309 |
| Carton donné au fautif nommé | sans objet | 3 056 sur 3 056 |
| Déroulé identique à `main` jusqu'au premier carton | | 2 000 sur 2 000 |
| Matchs sans carton identiques à `main` de bout en bout | | 428 sur 428 |

Note moyenne par maillot, tous joueurs notés (entre parenthèses : 40 minutes et plus), écart après − main :
1 : +0,02 (+0,04) ; 2 : −0,03 (−0,01) ; 3 : 0,00 (+0,02) ; 4 : −0,01 (−0,01) ; 5 : 0,00 (0,00) ; 6 : +0,04 (+0,04) ;
7 : +0,01 (+0,02) ; 8 : 0,00 (0,00) ; 9 : −0,01 (−0,01) ; 10 : 0,00 (+0,01) ; 11 : −0,02 (−0,03) ; 12 : +0,01 (0,00) ;
13 : 0,00 (0,00) ; 14 : +0,01 (+0,02) ; 15 : +0,02 (+0,02). Note générale 6,411 contre 6,413. Sans le décalage de
l'attendu, le talonneur gagnait 0,5 point et le n° 7 en perdait 0,23.

Test gardien : `tests/fautes-par-poste.cjs` (200 matchs joués avec et sans la marque).

Hors périmètre, signalé : les essais de pénalité (7 points, sans marqueur) ne sont pas des points de joueur sur la
feuille, et quelques ballons perdus n'ont pas de fautif nommé (175 sur 2 000 matchs, environ un match sur douze).

## Suite du 24/12/2026 : feuille toujours exacte

- Essai de pénalité (loi 8) : 7 points à l'équipe, datés (`essaisPenalite` de la feuille), jamais à un joueur ; les lignes
  « Essais », « Dont essais de pénalité », « Transformations », « Tirs de pénalité » et « Drops réussis » font le score.
- Ballons perdus sans fautif : ils venaient tous d'une pénalité jouée vite à la main puis grattée (16 matchs sur 120), plus le
  ballon injouable dans un maul arrêté, nommé dans le récit mais pas dans le fait. Marque de journal `perteNommee` : le fait
  porte le joueur pris ; sans elle, journal d'avant. Même match dans les deux cas. Test : `tests/feuille-exacte.cjs`.
