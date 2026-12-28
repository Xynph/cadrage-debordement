# Le moral du vestiaire suit les résultats (26/12/2026)

Option B de [la saison jouée comme un joueur](saison-joueur-20261225.md), choisie par Léo le 26/12/2026.
Règle : `native/engine/moral-vestiaire.cjs`. Réglages et phrases : `native/engine/moral-vestiaire.json`.

## La règle

- Chaque lundi, le moral revient d'un quart vers ce que disent les cinq derniers matchs officiels de la saison.
- Un match vaut selon son résultat, corrigé de ce qu'on attendait : force des deux effectifs (vingt meilleurs joueurs, au jour du
  calcul) et terrain. Une défaite de 7 points ou moins pèse un peu moins.
- Le jour du match, une victoire rend 2 points et une défaite en coûte 2 (avant : +6 et −5). Le reste passe par les cinq matchs.
- Conférences, causeries, promesses et entretiens gardent tous leurs effets. Le retour du lundi les use en quelques semaines.
- Semaine sans match : le moral peut remonter, jamais baisser. Les amicaux ne comptent pas.
- Même règle pour les clubs gérés par l'ordinateur ; elle remplace leur retour vers 75.
- Marque de journal `moralResultats` : une ligne d'avant se rejoue avec l'ancien calcul. Rien de plus dans la sauvegarde.

## Ce que voit le manager

Au Vestiaire, à côté de « Le groupe », et dans la bulle du moral (Club, Entraînement, Effectif) : une phrase, par exemple
« Trois défaites de suite pèsent sur le groupe. » Ni chiffre d'effet, ni courrier.

## Mesure

Vraies saisons complètes, jour par jour, matchs confiés au staff, réponses à la presse au hasard (mêmes graines avant et après).

| Club | Graine | Règle | V-N-D | Rang | Moral moyen | Plus bas | Autres clubs (bas-haut) | Favori vainqueur | Confiance finale | Avertissements / renvois | Plaintes de temps de jeu / départs annoncés | Progression du XXIII | Blessures |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Valence (petit) | 7 | avant | 17-2-13 | 4 | 95,3 | 82 | 75,4 (61-90) | 60,5 % | 85 | 0 / 0 | 19 / 1 | 0,57 | 29 |
| Valence (petit) | 7 | après | 17-1-13 | 5 | 86,6 | 76 | 70,7 (59-79) | 57,4 % | 93 | 0 / 0 | 15 / 1 | 0,52 | 29 |
| Toulouse (gros) | 7 | avant | 23-1-11 | 2 | 95,8 | 89 | 75,5 (61-90) | 57,5 % | 43 | 0 / 0 | 24 / 15 | -0,35 | 41 |
| Toulouse (gros) | 7 | après | 21-2-10 | 1 | 87 | 77 | 71,3 (61-81) | 56,3 % | 88 | 0 / 0 | 26 / 15 | -0,35 | 47 |
| Valence (petit) | 4242 | avant | 16-0-14 | 7 | 95,4 | 82 | 75,5 (64-89) | 52,1 % | 85 | 0 / 0 | 24 / 1 | 0,39 | 32 |
| Valence (petit) | 4242 | après | 15-0-15 | 7 | 82,1 | 74 | 70,8 (58-81) | 56,8 % | 76 | 0 / 0 | 24 / 1 | 0,48 | 26 |
| Toulouse (gros) | 4242 | avant | 22-0-14 | 6 | 95,4 | 86 | 76,1 (63-90) | 55,6 % | 67 | 0 / 0 | 26 / 13 | -0,83 | 38 |
| Toulouse (gros) | 4242 | après | 23-1-12 | 3 | 86 | 78 | 71 (62-82) | 55,5 % | 66 | 0 / 0 | 29 / 16 | -0,83 | 43 |
| Valence (petit) | 99 | avant | 16-0-14 | 11 | 95 | 79 | 75,5 (62-89) | 54,1 % | 79 | 0 / 0 | 18 / 1 | 0,87 | 32 |
| Valence (petit) | 99 | après | 13-1-16 | 13 | 81 | 74 | 70,9 (60-81) | 54,8 % | 47 | 0 / 0 | 12 / 1 | 0,78 | 37 |
| Toulouse (gros) | 99 | avant | 13-0-18 | 9 | 90,1 | 69 | 76 (64-90) | 53,5 % | 16 | 2 / 1 | 32 / 14 | -0,61 | 41 |
| Toulouse (gros) | 99 | après | 21-3-11 | 6 | 85,5 | 69 | 71,1 (60-84) | 55,2 % | 21 | 3 / 0 | 33 / 15 | -0,65 | 37 |

Lecture :
- Moral moyen : 95 → 83 pour le petit club, 94 → 86 pour le gros. Avec 15 victoires et 15 défaites, 82. Avec des réponses à la
  presse prudentes, environ 6 points de moins (douze premiers matchs d'une carrière, 6 victoires et 6 défaites : 76).
- Les autres clubs passent de 75,5 à 71 en moyenne. Seul l'écart entre les deux équipes joue sur un match : l'avantage du club du
  manager, d'environ 20 points, tombe à 12 ou 15.
- Petit club : 16,3 → 15 victoires en moyenne. Gros club : 19,3 → 21,7. Trois saisons par club : l'écart reste dans le hasard des matchs.
- Un renvoi avant, aucun après. Dans la même carrière (Toulouse, graine 99), le club en crise s'est relevé après un avertissement ;
  « avant », le manager renvoyé a changé de club, dont les chiffres comptent dans la ligne.
- Victoires du favori, départs, progression et blessures : pas de changement net.

Refaire la mesure : `scripts/sonde-moral-vestiaire.cjs` (mode d'emploi en tête).

## Montée freinée près de 100 (28/12/2026, marque `plafondMoral`)

Au-delà de 80, un gain compte d'autant moins que le moral est haut ; les baisses restent entières (`moral-vestiaire.cjs`,
`freiner`, sur le gain net de chaque commande, club du manager). Une saison complète, réponses à la presse les plus favorables
au moral, matchs confiés au staff ; moyennes et parts sur les jours.

| Club (graine) | Moral moyen avant → après | Jours à 100 | Jours à 95 ou plus |
| --- | --- | --- | --- |
| Petit club (7) | 88,9 → 85,0 | 6,7 % → 0 % | 16,4 % → 0,8 % |
| Gros club (4242) | 88,6 → 85,4 | 6,8 % → 0 % | 12,4 % → 1,3 % |

« Avant » : `--sans-plafond` de `scripts/sonde-moral-vestiaire.cjs`. Les deux saisons divergent dès le premier gain freiné.
