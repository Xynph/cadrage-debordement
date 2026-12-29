# Masse salariale des clubs gérés : aucun club au-dessus de sa limite (29 décembre 2026)

Décision de Léo : aucun club ne dépasse son plafond, sans que tous soient en déficit. Marque de journal `masseTenue`.
« Limite » : ce qu'un club s'autorise en salaires (`aiRosterWageLimit`, tirée de ses recettes), au plus le plafond de sa ligue.
Les petites divisions n'ont pas de plafond de ligue : c'est cette limite qui était dépassée.

## Causes (carrière Monde, club 29, graines 7 et 4242)

1. **Prolongations du 1er juillet (l'essentiel).** Un contrat renouvelé coûtait au moins 1 000 € par semaine, alors que le salaire
   moyen est d'environ 460 € en deuxième division anglaise ; et, sans plafond de ligue, un joueur utile était prolongé sans
   regarder la limite. Jusqu'à +60 %. L'intersaison remettait ensuite les contrats à niveau, et tout recommençait l'été suivant.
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

<!-- CHIFFRES -->
