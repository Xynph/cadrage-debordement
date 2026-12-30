# Le jeu tient-il sur dix saisons ? (30 décembre 2026)

**Pas encore : on ne peut pas promettre un cap sur plusieurs années.** Une carrière sur quatre s'est bloquée à la saison 4, et le
reste n'est mesuré que jusqu'à la saison 6. Le monde, lui, tient dans les grandes lignes. Quatre carrières (Toulouse et Valence,
graines 7 et 4242), **19 saisons complètes**, mesurées sur `2a75b6bb` (avant les PR #2156, #2160 et #2161). Aucune règle changée.

## Constats, par effet sur le plaisir de jeu

1. **Bug bloquant : la carrière ne peut plus avancer.** Toulouse, graine 4242, août de la saison 4 : chaque « Continuer » répond
   « Ta partie ne pourrait plus être enregistrée », sans dire pourquoi. Le centre de formation passe à 76 jeunes pour 75 permis :
   la nouvelle génération le remplit jusqu'à 75 sans compter un jeune alors appelé avec les pros, qui revient ensuite. Rejoué avec
   le moteur de la vraie partie sur le `main` du 30/12 au matin (`955ad4fb`, sans l'écran) : même refus, même jour. Les autres
   carrières ont elles aussi un centre chargé (60 à 70 jeunes en début de saison) : le cas peut revenir chez tout manager qui
   garde ses jeunes. **À corriger en premier.** (`settleIntake`, `academy-groups.cjs` ; `returnOwn`, `espoirs-match.cjs` ;
   contrôle des 75 dans `dist/saves.js`.)
2. **Les textes tournent en rond dès la première saison.** Environ 830 lettres par saison (18 par semaine), dont 460 différentes
   une fois noms et chiffres effacés. La même phrase d'anniversaire, d'analyse vidéo ou de bilan médical revient 15 à 30 fois par
   saison. Détail plus bas.
3. **Des dettes qui montent sans redescendre.** Clubs endettés (hors le nôtre, sur 115) : 2 en saison 1, 8, 10, 12, 14 puis
   16 en saison 6 ; dette totale 0,3 → 6,1 M€. Clubs sous zéro : 1 → 10. Aucun en Top 14 ni en Pro D2 (relevé d'une carrière en
   saison 6 : Angleterre, URC, Japon D2, 2e division anglaise, un de Nationale ; plus gros trou 1,1 M€). Visible à partir de la saison 4.
4. **Le milieu du panier se creuse.** Les 85 et plus sont stables (390 à 400), mais les 80-84 passent de 599 à 493 et les 75-79
   de 628 à 886. Net à partir de la saison 4. La Nationale monte (64,6 → 68,1), le Top 14 bouge à peine (83,7 → 83,3).
5. **Des dynasties à l'étranger.** Sur 19 titres : Dublin 15 en URC, Northampton 13 en Angleterre, les Lances de la Baie 10 au
   Japon. En Top 14 et en Pro D2, les champions changent. Les quatre carrières partent du même monde : elles se ressemblent.

**Ce qui tient** : salaires (presque aucun club géré au-dessus de sa limite après la saison 1, aucun au-dessus du plafond),
écarts au classement, blessures (26 par club et par saison, 4 blessés à la fois), effectif du gros club qui délègue (61 → 40
puis stable : la correction du 27/12 tient), montées (6 promus sur 21 redescendent aussitôt, contre 16 sur 27 le 27/12).

## Chiffres, saison par saison

Moyennes. Saisons 1 à 3 : quatre carrières ; saison 4 : trois ; **saisons 5 et 6 : deux (Valence seulement)**.

| Mesure | S1 | S2 | S3 | S4 | S5 | S6 |
| --- | --- | --- | --- | --- | --- | --- |
| Niveau moyen du monde, après l'été | 67,2 | 67,6 | 67,8 | 68,1 | 68,7 | 69,2 |
| Joueurs 90+ / 85-89 | 58/330 | 54/345 | 54/343 | 56/346 | 54/348 | 57/342 |
| Joueurs 80-84 / 75-79 | 599/628 | 587/611 | 573/631 | 534/692 | 516/788 | 493/886 |
| Clubs au-dessus de la limite, fin de saison | 2,5 | 0,3 | 0 | 0,3 | 0 | 0 |
| Clubs sous zéro / endettés (sur 115) | 1/2 | 2/8 | 3/10 | 7/12 | 9/14 | 10/17 |
| Promus redescendus aussitôt | | 1 sur 6 | 2 sur 6 | 1 sur 3 | 0 sur 4 | 2 sur 2 |
| Top 14, points du 1er / du dernier | 79/36 | 82/37 | 82/37 | 80/40 | 82/43 | 77/37 |
| Nationale, points du 1er / du dernier | 85/26 | 87/36 | 81/36 | 90/34 | 83/40 | 84/37 |
| Blessures par club | 26,0 | 26,2 | 25,4 | 25,8 | 26,4 | 26,4 |
| Sauvegarde compressée, fin (Mo) | 5,0 | 5,6 | 5,8 | 6,0 | 6,0 | 6,0 |
| Lettres / différentes | 793/449 | 824/449 | 852/467 | 828/458 | 834/473 | 855/488 |
| Questions de conférence / différentes | 37/31 | 42/36 | 51/40 | 67/47 | 81/54 | 62/43 |

- **« Continuer »**, un jour sans match, moteur seul sur les machines en ligne, médiane : 1,5 à 2,5 s en saison 1, 2,3 à 3,4 s en
  saison 3, 2,5 à 3,2 s en saison 5 (au pire 8 à 11 s). Le ralentissement s'arrête après la saison 3.
- **Sauvegarde non compressée** : 16 → 22,6 → 24,3 Mo en début de saisons 1, 3 et 5, près du plafond de 24 Mio. D'après le code,
  le jeu compresse au-delà et le plafond vaut alors pour le fichier compressé : pas de blocage attendu, non essayé.
- **Sélectionneur, internationaux** : non relevés.

### Le club joué (tout délégué)

| Carrière | Places, saison après saison | Confiance au plus bas | Renvois |
| --- | --- | --- | --- |
| Toulouse 7 (objectif 1er) | 1, 5, 2, 1 | 42 | 0 |
| Toulouse 4242 (objectif 1er) | 1, 3, 1, puis blocage | 46 | 0 |
| Valence 4242 | Pro D2 1, 2 ; Top 14 14e ; Pro D2 5, 1 ; Top 14 14e | 25 | 0 |
| Valence 7 | Pro D2 5, 4, 15 (renvoyé) ; Suresnes (Nationale), renvoyé en saison 5 ; Perpignan (Top 14) 13, 7 | 17 | 2 |

Valence 4242 fait l'ascenseur deux fois. Après deux renvois, le manager de Valence 7 retrouve aussitôt un club de Top 14 : à surveiller.

## Les 20 tournures les plus répétées (nombre moyen par saison où elle paraît)

| Fois | Tournure | Fois | Tournure |
| --- | --- | --- | --- |
| 30 | Il manquera le prochain match contre [club] : prévois son remplaçant. | 16 | Un mot de toi pour le groupe serait bien reçu en interne. |
| 17 | Le gâteau est prêt au vestiaire, il ne manque que toi. | 16 | Le silence, le journaliste le remarquera. |
| 17 | Point médical sur [nom]. | 15 | Point du lundi, coach. |
| 16 | [nom] fête son anniversaire aujourd'hui. | 15 | Les soins suivent leur cours, pas de mauvaise surprise. |
| 16 | Regarde ta feuille et tes consignes en conséquence. | 15 | Ceux qui reviennent sont encore raides. |
| 16 | Il attend une réaction. | 15 | Si on garde le programme, je surveille les plus fragiles. |
| 16 | Saluer le travail du groupe fera plaisir au vestiaire… | 16 | Il est sorti touché à domicile contre [club]. |
| 16 | N-N face à [club]. | 16 | Forme récente : [nom]. |
| 16 | On a regardé [club] à la vidéo. | 14 | Les gars sont à N % avant la séance, mode « normal ». |
| 16 | À toi de voir si la composition doit bouger. | 16 | Le papier est plutôt juste sur le contenu, un peu dur… |

Fil d'actualité : environ 290 lignes relevées par saison, 110 à 160 différentes ; « Homme du match : … » et « Victoire : … »
dominent. **La presse a été retravaillée pendant la mesure (#2160) : ses lettres et ses questions sont à remesurer.**

## À corriger (rien n'est fait ici)

1. **Le centre à 76** : compter les jeunes appelés avec les pros dans les 75, à la nouvelle génération comme au retour ; dire la
   vraie raison quand une action est refusée. Règle de déroulé : marque de journal.
2. **Les lettres hebdomadaires** (anniversaire, analyse vidéo, infirmerie, séance, météo, arbitre) : huit tournures au moins
   chacune, et en écrire moins.
3. **Les dettes** : à regarder avant de promettre des carrières longues.

## Méthode et limites

- `scripts/mesure-equilibre-saisons.cjs` (`--recrute --controle`) : jour par jour, règles de la vraie partie, tout délégué,
  aucun jeune promu ni libéré. Résumé : `scripts/resume-dix-saisons.cjs`. Semaines : `scripts/mesure-semaines-types.cjs`.
- **Dix saisons non atteintes** : une saison coûte 25 à 35 minutes en ligne, pas 6 à 7 ; 19 saisons complètes au lieu de 40.
  La mesure continue en ligne (résultats sur la branche `resultats-en-ligne`, `runs/5271453893403` et suivants).
- Avec deux carrières en saisons 5 et 6, une petite tendance ne se distingue pas du hasard. Les noms et chiffres sont effacés par
  un repérage approché : le nombre de textes différents est un peu surestimé.
- Non mesuré : l'interface Godot, Windows, le PC de Léo, la parade au blocage pour un joueur.
