# Masse salariale des clubs gérés : aucun club au-dessus de sa limite (29 décembre 2026)

Décision de Léo : aucun club ne dépasse son plafond, sans que tous soient en déficit. Marque de journal `masseTenue`.
« Limite » : ce qu'un club s'autorise en salaires (`aiRosterWageLimit`, tirée de ses recettes), au plus le plafond de sa ligue.
Les petites divisions n'ont pas de plafond de ligue : c'est cette limite qui était dépassée.

## Causes (carrière Monde, club 29, graines 7 et 4242)

1. **Prolongations du 1er juillet (l'essentiel).** Un contrat renouvelé coûtait au moins 1 000 € par semaine, alors que le salaire
   moyen est d'environ 460 € en deuxième division anglaise ; et, sans plafond de ligue, un joueur utile était prolongé sans
   regarder la limite. Jusqu'à +87 %. L'intersaison remettait ensuite les contrats à niveau, et tout recommençait l'été suivant.
2. **Fenêtre de recrutement.** La marge de 3 % accordée pour signer un libre laissait 34 à 35 clubs jusqu'à 3 % au-dessus dès la
   rentrée de la saison 2, puis toute la saison.
3. **Renforts d'urgence.** Un jeune signé en pleine saison pour compléter la feuille coûtait 2 000 € par semaine : trois d'entre
   eux ajoutaient 30 % à la masse d'un club de Nationale.
4. Arrondis et salaires au plancher à la création et à l'intersaison : 0 à 0,3 %.

Les descentes et les jeunes du centre promus au mérite ne sont pas en cause.

## Ce que fait maintenant un club géré

- Il prolonge au tarif de sa division. S'il dépasse, il réduit les hausses (15 % de baisse au plus), puis laisse partir les moins
  utiles de ses joueurs en fin de contrat, puis libère un ou deux remplaçants (davantage seulement si cela ne suffit pas). Jamais un titulaire, jamais un poste à découvert.
- À la fenêtre, une recrue qui ne tient pas sous la limite entre contre un ou deux remplaçants ; sinon elle ne signe pas.
- Un renfort d'urgence signe à ce qui reste sous la limite, au moins au plancher ; un joueur hors de la feuille lui laisse sa place.
- Un reste de quelques euros (1 % au plus) se reprend sur les plus gros salaires.

Mesure : `node scripts/mesure-masses-clubs.cjs --graine 7 --saisons 3 --sortie m.json` ; test : `tests/masse-clubs-geres.cjs`.

## Chiffres, fin de saison (moyenne des graines 7 et 4242)

| Clubs gérés | Au-dessus, avant (graine 7 / 4242) | Pire écart avant | Au-dessus, après | Effectif avant → après | Niveau des 23 meilleurs |
| --- | --- | --- | --- | --- | --- |
| S1, tous (115) | 33 / 37 | 87 % | 0 / 0 | | |
| S1, 2e division française | 2 / 5 | 15 % | 0 / 0 | 46,0 → 46,7 | 73,9 → 73,9 |
| S1, 3e division française | 10 / 10 | 87 % | 0 / 0 | 43,1 → 43,7 | 63,6 → 63,8 |
| S1, 2e division anglaise | 11 / 10 | 59 % | 0 / 0 | 44,0 → 44,4 | 61,6 → 61,8 |
| S1, 2e division japonaise | 4 / 4 | 19 % | 0 / 0 | 47,8 → 47,9 | 64,2 → 64,2 |
| S2, tous (115) | 46 / 43 | 71 % | 0 / 0 | | |
| S2, 2e division française | 9 / 7 | 27 % | 0 / 0 | 44,6 → 45,2 | 73,5 → 74,0 |
| S2, 3e division française | 11 / 11 | 67 % | 0 / 0 | 41,9 → 42,6 | 64,5 → 65,1 |
| S2, 2e division anglaise | 12 / 12 | 71 % | 0 / 0 | 42,0 → 42,0 | 61,8 → 62,2 |
| S2, 2e division japonaise | 7 / 8 | 36 % | 0 / 0 | 46,6 → 46,1 | 64,4 → 64,4 |

- **Déficits.** Clubs dont la caisse ne couvre pas la dette : 1 et 2 en fin de S1 (avant comme après) ; en fin de S2, 1 et 0 avant,
  0 et 0 après. Caisse nette moyenne stable en S1. En S2 elle varie dans les deux sens (3e division française 0,74 → 0,92 M€,
  2e division japonaise 1,23 → 0,82 M€) : après une saison les carrières ne sont plus les mêmes clubs ni les mêmes résultats.
- **Dettes, à surveiller.** En 2e division anglaise, 3 et 4 clubs portent une petite dette en fin de S2 contre 2 et 2 avant
  (0,23 et 0,17 M€ au total, 0,13 M€ au plus par club), toujours couverte par leur caisse.
- **Semaine par semaine**, saison 2 : 0 semaine sur 47 avec un club au-dessus (avant, graine 4242 : 46 sur 46, 35 clubs au pire).
  Saison 1 : un seul club de Nationale restait 10 à 20 € par semaine au-dessus ; repris depuis (« reste de quelques euros »),
  sans nouvelle mesure de la saison 1.
- **Saison 3** (graine 7, après seulement) : 0 club au-dessus, 0 semaine sur 47 ; 3 caisses sous zéro sur 115 et 9 petites dettes
  (2e divisions anglaise et japonaise surtout). Pas de saison 3 « avant » pour comparer.
- La tenue sur dix saisons n'est pas mesurée.
