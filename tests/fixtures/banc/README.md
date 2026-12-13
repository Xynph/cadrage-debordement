# Témoins du banc à la 50e minute

Mesure du 3 décembre 2026. Les cinq carrières Monde proviennent du moteur
`5be6ded35`, club 102, graines 827381, 4242, 1729, 271828 et 314159.
Le harnais crée chaque carrière avec la base fictive du jeu et un profil vide,
puis avance jusqu'à la première semaine de match du club.

Chaque JSON gzip contient le curseur aléatoire du moteur et la partie de la
sauvegarde nécessaire aux affiches d'élite. Les effectifs gardent leur ordre,
leurs qualifications, leur préparation, les Espoirs appelables et les dernières notes du staff. Le calendrier
inclut les semaines européennes qui influencent la rotation. Les résultats d'élite
servent à calculer l'enjeu du bonus en fin de match. Les dates sont celles du jeu.

Depuis la racine du dépôt, avec une copie locale du commit de référence,
exécuter en série les deux commandes suivantes (remplacer `<base>` par son dossier).

```text
node --max-old-space-size=1500 scripts/regenerer-temoins-banc.cjs "<base>"
node --max-old-space-size=1500 tests/banc-temoins-figes.cjs
```

Le test `match-remplacants.cjs` rejoue 80 tirages par sauvegarde. Pour la
contre-épreuve, `RL27_TEST_BANC_SANS_FRAICHEUR=1` donne à l'entrant les minutes
et la condition du sortant et annule son élan au moment de ce remplacement.
