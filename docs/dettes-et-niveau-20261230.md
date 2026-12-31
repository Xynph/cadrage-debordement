# Clubs endettés et joueurs de 80 à 84 : pourquoi (30 décembre 2026)

**En deux phrases.** Les « clubs endettés » sont surtout des clubs à qui leur actionnaire **prête** de quoi couvrir la perte : c'est
voulu, et leur nombre se stabilise vers 16 ; mais cinq petits clubs, toujours les mêmes, finissent à zéro à cause d'un **défaut**.
Les 80-84 traversent un **creux de générations** (plus bas en saison 6) puis reviennent seuls ; le vrai glissement durable est ailleurs :
les 85-89 baissent et les 75-79 gonflent.

Aucune règle n'est changée ici. Suite de `docs/bilan-dix-saisons-20261230.md`, même moteur (`2a75b6bb`).

## La mesure a dépassé la saison 6

Moyennes sur 4 carrières (S1 à S3), 3 (S4 à S8), 2 (S9 et S10) ; club du manager exclu des dettes.

| Après la saison | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Clubs endettés | 2 | 8 | 10 | 12 | 14 | 16 | 16 | 16 | 17 | 18 |
| Dette totale (M€) | 0,3 | 0,9 | 2,1 | 3,4 | 5,1 | 5,8 | 6,0 | 6,5 | 6,4 | 7,3 |
| Caisse moyenne d'un club (M€) | 3,1 | 3,6 | 3,8 | 3,8 | 3,8 | 3,9 | 4,0 | 4,1 | 4,2 | 4,4 |
| Joueurs 85-89 | 330 | 345 | 343 | 346 | 349 | 344 | 333 | 319 | 290 | 275 |
| Joueurs 80-84 | 599 | 587 | 573 | 534 | 515 | **502** | 519 | 526 | 554 | 566 |
| Joueurs 75-79 | 628 | 611 | 631 | 692 | 792 | 884 | 934 | 979 | 997 | 1049 |

À corriger dans le bilan précédent : il y a bien des clubs français endettés, jusqu'à trois en deuxième division et, dans deux carrières,
un promu dans l'élite. La troisième carrière s'arrête à l'ouverture de la saison 9 : l'outil de mesure échoue à la reprise (cause non cherchée).

## 1. Les dettes

**Comptes des 17 clubs endettés après la saison 8** (graine 4242, moyenne par club, k€), relevés écriture par écriture :

| | Recettes et prime | Joueurs et cotisations | Staff | Fonctionnement, centre | Train de vie, investissements, frais | Transferts, primes, travaux | **Résultat** | Versé par l'actionnaire | Remboursé | Dette en fin d'année |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 12 797 | -4 813 | -1 140 | -5 558 | -938 | -123 | **+224** | 24 | 0 | 21 |
| S3 | 12 713 | -5 206 | -1 174 | -5 352 | -940 | -102 | **-61** | 116 | 24 | 129 |
| S5 | 11 220 | -5 112 | -1 186 | -4 835 | -308 | -146 | **-367** | 246 | 65 | 316 |
| S7 | 11 109 | -5 206 | -1 272 | -4 451 | -243 | -100 | **-163** | 192 | 154 | 432 |

1. **Voulu : la perte est au budget, et l'actionnaire prête.** Un club de groupe actionnaire ou de mécène vise une perte que son
   propriétaire comble (`GESTION_DEFAUT`, `club-budget.cjs`) ; un groupe sur deux et un mécène sur sept prêtent au lieu de donner
   (`PRET`, `club-owner.cjs`, choix du 18/11). Environ **26 clubs sur 116** sont prêteurs : c'est le plafond. Le prêt suivant arrive avant
   la fin du premier, donc la dette ne s'éteint pas. Jusqu'à la saison 6, 98 à 100 % de la dette est faite de ces prêts.
2. **Voulu : le délai de trois ou quatre saisons.** Le propriétaire ne verse que sous la réserve du club. Les grands clubs partent avec 4 M€
   pour 2 à 3,3 M€ de réserve : ils mangent d'abord ce coussin. D'où l'arrivée tardive de l'Angleterre, de l'URC et du Japon.
3. **Conséquence : les recettes baissent, pas les salaires.** Entre S1 et S8, dans les trois carrières, les clubs endettés perdent 15 à 23 %
   de recettes (les autres : +1 à +3 %) et 0 à 10 % de masse salariale. Sept grands clubs passent de 22,5 à 17,2 M€ (S1 à S7). Les
   recettes suivent le rang du club dans sa division ; il glisse, elles aussi.
4. **Défaut : l'échéance du prêt n'est financée par personne.** L'actionnaire verse exactement la perte, puis le club rembourse le
   prêt d'avant sur sa caisse, qui baisse chaque année du montant de l'échéance. Exemple, un club de deuxième division anglaise, saison 3 : perte 233 k€, versé 233 k€,
   remboursé 66 k€, caisse 447 → 381 k€ ; quatre ans plus tard, 97 → 13 k€. À zéro, le découvert devient une vraie dette, à 4 % par
   an. **Cinq clubs** (quatre de la deuxième division anglaise, un du Japon D2) y sont dans les deux carrières de dix saisons : 1,7 M€ après S10, contre moins de 0,1 M€ après S6.
   C'est la seule part qui s'emballe.
5. **Bruit** : un ou deux clubs d'écart d'une carrière à l'autre, selon les montées et les mauvaises saisons.

**Corrections essayées** (réglage local non livré, reprises en cours de carrière, deux saisons, même départ que le témoin) :

| Correction | Dette après 2 saisons (témoin → essai) | Clubs à zéro | Effet sur le jeu, risque |
| --- | --- | --- | --- |
| **A. Tant qu'il doit, le club vise l'équilibre, échéance comprise** (recommandée) | 7,6 → **2,6 M€** ; 5,1 → **2,7** ; 7,5 → **4,9** | 3 → **0** ; 1 → **0** ; 0 → 0 | 1 à 4 clubs endettés de moins. Il économise sur son fonctionnement ; niveaux et salaires du monde inchangés à environ 1 % près. Les prêts deviennent passagers. |
| B. L'échéance attend si la caisse est sous la moitié de la réserve | 7,6 → 8,0 M€ | 3 → 0 | Supprime le défaut, mais la dette grossit un peu. |
| C. Ne rien changer, ne compter que la vraie dette | inchangée | inchangés | Honnête pour la mesure, mais les cinq clubs continuent de couler. |

## 2. Les joueurs de 80 à 84

**Entrées et sorties d'une année** (moyenne par carrière ; S1 : une carrière, ensuite deux) :

| Saison | Stock | Montés de moins de 80 | Redescendus de 85+ | Arrivés | Montés à 85+ | Tombés sous 80 | Retraites et départs | Solde |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| S1 | 590 | **107** | 21 | 0 | 60 | 32 | 28 | +8 |
| S3 | 587 | **50** | 34 | 1 | 37 | 40 | 27 | -18 |
| S5 | 531 | **66** | 30 | 1 | 39 | 34 | 35 | -12 |
| S7 | 504 | **85** | 30 | 5 | 24 | 36 | 42 | +19 |

- **Ce sont les entrées qui manquent, pas les sorties qui débordent.** Les départs « par le bas » restent entre 60 et 78 par an ; 74 à 85 %
  concernent des joueurs de 31 ans et plus. À 27-29 ans le niveau est stable, à 33 ans il baisse de 0,6 à 0,9 par an.
- **Par championnat, S1 → S3** : l'Élite française passe de 212 à environ 155 joueurs de 80 à 84, l'URC monte de 136 à 165. Ensuite l'Élite remonte
  à 170 et l'URC redescend à 124 ; l'Angleterre finit à 106 (95 au départ), le Japon D1 à 22 (42 au départ).

1. **Cause du creux : le monde de départ manque de jeunes (défaut des données, passager).** Joueurs de club au potentiel de 80 et plus : 117
   à 140 par âge entre 25 et 29 ans, mais 59 à 21 ans, 35 à 20 ans, 11 à 19 ans. Le vivier (75-79, 27 ans ou moins, potentiel de
   80 et plus) tombe de **244 à 125** en deux saisons, et les montées avec lui. #2150 a comblé ce trou pour les 90 et plus seulement.
2. **Cause du gonflement des 75-79 : les jeunes créés par le jeu s'arrêtent là.** Entre S1 et S7, ils passent de 3 à environ 445 dans
   cette tranche, pendant que les joueurs d'origine passent de 702 à environ 480. En saison 7, 321 des 454 joueurs de 75-79 de 27 ans ou
   moins ont un potentiel **sous 80**. Ce ne sont pas des 80-84 qui ont baissé : 25 à 47 par an font ce chemin, contre 113 à
   202 qui montent de plus bas. Borner le potentiel des jeunes est voulu (`pyramide.json`, 28/12) ; un tel gonflement ne l'était
   sans doute pas. La part exacte de cette règle n'est pas mesurée.
3. **Perte au passage : les centres.** Chaque année, 70 à 115 jeunes au potentiel de 80 et plus sortent du centre à 22 ans sans contrat, et
   presque tous quittent le jeu un an après (règle du 14/12, voulue pour alléger le marché). Leur niveau est d'environ 60 : peu
   auraient percé vite, mais une trentaine avaient déjà 66 et plus en saison 7.
4. **La suite est connue.** Les 16 saisons simulées de #2150 disent la même chose : les 80-84 reviennent à 575-582, les 85-89 tombent à
   222-242 (292-297 au départ) et les 75-79 montent vers 1 200.

**Corrections essayées**, deux saisons, même méthode :

| Correction | Résultat (témoin → essai) | Effet sur le jeu, risque |
| --- | --- | --- |
| **D. Relève plus large** : chaque été, au moins 95 joueurs par âge de 20 à 24 ans au potentiel de 80 et plus (recommandée, dosée plus bas) | 80-84 : 525 → **567**, 519 → **572**, 488 → **538** ; 85-89 : 319 → **353**, 347 → **364**, 346 → **370** ; 75-79 : 963 → 899, 880 → 822, 856 → 801 | Un seul été suffit à refermer le creux et à freiner la baisse des 85-89. Trop fort d'un coup : 160 à 177 éclosions le premier été. À étaler (15 par âge et par an) et à mesurer sur dix saisons. |
| E. Compléter les 19-22 ans dès la création de la carrière | non essayée (il faut six saisons) | Corrige la cause exacte du creux ; nouvelles carrières seulement ; effet sur les 85-89 inconnu. |
| F. Les clubs gardent leurs jeunes prometteurs à 20 et 21 ans | aucun changement (2 joueurs concernés) | Les places manquent dans les effectifs. À écarter sous cette forme. |

## Méthode, limites

- Points de reprise S3, S5, S7, S9 et S11 de la grande mesure ; sept saisons rejouées en ligne avec une sonde qui note chaque
  écriture. **Contrôle : les sept rendent exactement les mêmes caisses, dettes et notes que la mesure d'origine.**
- Essais : huit reprises de deux saisons en ligne, une à trois par correction. Une règle posée à l'été n'agit que sur une saison (D) : l'effet à dix saisons
  n'est **pas** mesuré. Écarts de 10 à 20 joueurs entre carrières : bruit.
- Non vérifié : effet sur le club du manager (exclu des essais A et B), écrans, `main` d'aujourd'hui (les règles de dettes et de progression n'y
  ont pas bougé, sauf retouches du recrutement et du centre).
- Toute correction change le déroulé : marque de journal, et suites de rejeu.

## Suite : éclosions d'été, dose mesurée (marque `eclosionsJeunes`)

Décision de Léo du 30/12 : un peu plus de jeunes de 20 à 24 ans éclosent chaque été, à petite dose. Réglages : `pyramide.json`
« eclosion ». Chaque été, un âge qui compte moins de 95 joueurs de club au potentiel de 80 et plus en voit éclore au plus `parAn`, les mieux
notés (potentiel de 81 à 87, niveau du jour inchangé). Carrières créées après seulement. **Dose retenue : 5.**

Mesure : trois carrières (graine 4242 club 29, graine 7 clubs 0 et 29), reprises au début de la saison 5 et menées jusqu'au début de la
saison 11 (runs 52823050619, 52828344592, 52833483955 et 52865737844). Moyennes par carrière ; première éclosion à l'été qui ouvre la saison 6.

| Au début de la saison 11 | Sans la règle | Dose 5 (retenue) | Dose 8 | Début S5 |
| --- | --- | --- | --- | --- |
| 90 et plus | 55 | **57** | 57 | 56 |
| 85-89 | 278 | **345** | 362 | 346 |
| 80-84 | 550 | **520** | 535 | 534 |
| 75-79 | 1051 | **992** | 953 | 692 |
| Note moyenne du monde | 69,82 | **69,87** | 69,88 | 68,11 |

| 85-89 au début de la saison | 5 | 6 | 7 | 8 | 9 | 10 | 11 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Sans la règle | 346 | 349 | 341 | 334 | 319 | 291 | 278 |
| Dose 5 | 346 | 349 | 348 | 348 | 354 | 346 | **345** |
| Dose 8 | 346 | 349 | 352 | 358 | 366 | 364 | 362 |

Dispersion à la saison 11 avec la dose 5 : 351, 363 et 320 (283, 287 et 263 sans). Les 75-79 montent toujours : la règle freine cette
montée sans l'arrêter. Mesure faite sans la règle des dettes (`dettesEquilibre`), sur le code d'avant la fusion de `main`.

## Suite : correction A livrée (marque `dettesEquilibre`)

Décision de Léo du 30/12 : un club géré qui doit de l'argent vise l'équilibre, échéance du prêt et vraie dette (250 000 € par an au plus)
comprises, jusqu'à avoir remboursé. Réglages : `native/engine/dettes-clubs.json`. Il économise sur son fonctionnement et son train de vie
(15 % des recettes au plus) ; sa limite de salaires ne change pas. Club du manager non concerné ; carrières créées après seulement.

Mesure : trois carrières (graine 4242 club 29, graine 7 clubs 0 et 29), reprises au début de la saison 5, quatre saisons chacune,
avec et sans la règle. Moyennes au début de la saison 9, club du manager exclu (runs 52823050619, 52828344592 et 52833483955) :

| | Début S5 | S9 sans | S9 avec |
| --- | --- | --- | --- |
| Dette totale (M€) | 3,4 | 6,3 | **3,1** |
| Clubs endettés | 12 | 15,7 | **12** |
| Clubs à zéro | 0 | 3,7 (3, 4, 4) | **0** (0, 0, 0) |
| Niveau des 23 meilleurs, clubs endettés au départ | 66,0 | 66,3 | 66,5 |
| Effectif moyen des mêmes clubs | 46,3 | 45,8 | 46,3 |

La règle ne supprime pas les prêts : un club qui a remboursé vise de nouveau la perte que son propriétaire comble, et emprunte encore.
