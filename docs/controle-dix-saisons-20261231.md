# Contrôle sur dix saisons avec le `main` du 30/12 au soir (31 décembre 2026)

**Les quatre carrières sont allées au bout : 40 saisons sur 40, contre 31 complètes dans les relevés de #2170.** Il a fallu relancer
deux carrières sur un correctif (#2183) et contourner un défaut dans l'outil pour une troisième. Le monde évolue comme dans #2170 :
les ajouts du 30/12 n'ont pas déplacé les grands équilibres. Aucun refus de sauvegarde. Aucune règle changée ici.

## Arrêts rencontrés

1. **« Cette décision de préparation est déjà arrêtée. »** Toulouse 4242 au 18/08/2031 (saison 6), Valence 4242 au 15/08/2033
   (saison 8), sur `83712d728`. Manager renvoyé la saison d'avant puis repris par un club. **Corrigé par #2183** ; relancées depuis
   l'état gardé sur `54663aad`, les deux vont jusqu'à la saison 10. (Un rejeu sans le mode rapide depuis le début de saison de
   Toulouse n'avait pas reproduit le refus.) Le même message arrêtait une carrière de #2170 en août 2034.
2. **Renforts d'urgence refusés (à corriger).** Toulouse graine 7, **22/09/2035** (saison 10, semaine 5), feuille composée par le
   staff : 43 joueurs, 34 aptes, remplaçants 22 et 23 vides. La feuille automatique ne les remplit pas ; le jeu propose deux jokers
   (8 630 € par semaine) ; `promote_cover` répond **« La promotion ne permet pas de compléter une feuille qualifiée. »**
   (`native/engine/gestion.cjs`, contrôle après `promoteCover()`). Le joueur **n'est pas bloqué** : le coup d'envoi passe et signe
   lui-même les deux renforts. Vu sur `83712d728` et sur le `main` du 31/12 au matin.
   Reproduction : jouer la saison 10 depuis l'état `etat-s10-g7-c0` du run `52856146875` (gardé trois jours) jusqu'au 22/09,
   puis `promote_cover {confirmed: true}`. Non vu à l'écran. La saison a été finie en laissant le coup d'envoi signer.

Le blocage de saison 4 de #2170 (centre de formation à 76) ne revient pas.

## Dix saisons : ce soir, puis (entre parenthèses) #2170

Moyennes de quatre carrières. #2170, recalculé depuis ses relevés bruts : quatre carrières jusqu'à la saison 3, trois jusqu'à la 8,
deux ensuite.

| Mesure | S1 | S3 | S5 | S7 | S9 | S10 |
| --- | --- | --- | --- | --- | --- | --- |
| Niveau moyen après l'été | 67,2 (67,2) | 67,8 (67,8) | 68,8 (68,7) | 69,4 (69,4) | 69,7 (69,8) | 69,8 (69,8) |
| Joueurs 90+ | 58 (58) | 54 (54) | 52 (53) | 55 (53) | 53 (55) | 56 (55) |
| 85-89 | 330 (330) | 343 (343) | 350 (349) | 331 (333) | 293 (290) | 280 (275) |
| 80-84 | 599 (599) | 572 (573) | 523 (515) | 529 (519) | 561 (554) | 563 (566) |
| 75-79 | 628 (628) | 633 (631) | 778 (792) | 929 (934) | 1003 (997) | 1039 (1049) |
| Âge moyen | 26,2 (26,2) | 26,5 (26,5) | 26,2 (26,3) | 26,2 (26,2) | 26,2 (26,3) | 26,2 (26,2) |
| Clubs sous zéro (sur 115) | 1,3 (1,3) | 2,3 (3,3) | 7,0 (8,0) | 10,0 (10,7) | 10,8 (9,0) | 10,3 (9,0) |
| Clubs endettés | 2,3 (2,3) | 10,0 (9,8) | 14,5 (14,0) | 16,8 (15,7) | 16,5 (16,5) | 16,8 (17,0) |
| Dette totale (M€) | 0,3 (0,3) | 2,3 (2,1) | 6,0 (5,1) | 7,1 (6,0) | 6,8 (6,4) | 6,7 (7,1) |
| Clubs au-dessus de la limite salariale | 2,5 (2,5) | 0,3 (0) | 0 (0) | 1,5 (1,0) | 1,5 (0) | 0 (0) |
| Effectif le plus court / le plus long | 37/71 (37/71) | 36/60 (34/59) | 37/59 (36/65) | 37/60 (36/63) | 39/59 (38/59) | 33/62 (39/59) |
| Sauvegarde compressée, fin (Mo) | 5,0 (5,0) | 5,8 (5,7) | 6,0 (6,0) | 5,8 (5,7) | 5,6 (5,6) | 5,5 (5,5) |
| Lettres par saison | 795 (793) | 863 (852) | 928 (878) | 936 (917) | 924 (887) | 911 (914) |
| Lettres différentes | 610 (449) | 652 (467) | 687 (491) | 700 (518) | 703 (507) | 707 (529) |

- **Effectifs** : aucun club sous 30 joueurs ; une trentaine dépassent 55, comme dans #2170.
- **Masse du manager sur la limite** : à la fin de 8 saisons sur 40.
- **Renvois** : 6 en 40 saisons (3 en 31 dans #2170) ; aucun manager ne reste sans club à la fin.
- **« Continuer »** (jour sans match, moteur seul, médiane) : 1,8 à 3,8 s de la saison 1 à la saison 11, au pire 12,7 s
  (#2170 : 1,5 à 4,3 s, au pire 13,2 s). Pas de ralentissement après la saison 3.
- **Sauvegarde non compressée** : 16 Mo, puis 22,6 (S3), 24,4 (S5) et jusqu'à 25 Mo (S11). Une carrière passe le plafond de
  24 Mio : l'export sort compressé (6,0 Mo), sans erreur.
- **Plafond salarial** : Lyon (géré par l'ordinateur) finit au-dessus deux fois (12,3 et 11,5 M€ pour 11,3), saisons 7 et 9 de
  Toulouse 4242, après la relance sur `54663aad`. Aucun cas dans #2170. Cause non cherchée.

## Domination (40 titres par championnat ; #2170 : 31)

| Championnat | Club le plus titré | #2170 |
| --- | --- | --- |
| URC | Dublin 19 (48 %) | 20 (65 %) |
| Top 14 | Toulouse 17 (43 %) | 11 (35 %) |
| Angleterre, 1re division | Northampton 15 (38 %) | 16 (52 %) |
| 2e division anglaise | Kingsey 15 (38 %) | 7 (23 %) |
| Japon D1 | Saitama 9 (23 %) | Lances de la Baie 11 (35 %) |

Toulouse dirigé par l'ordinateur (carrières Valence) : 9 titres sur 20 (6 sur 18 dans #2170). À suivre, sans conclure : les
carrières partent du même monde.

## Méthode et limites

- Celle de `docs/bilan-dix-saisons-20261230.md` : Toulouse et Valence, graines 7 et 4242,
  `scripts/mesure-equilibre-saisons.cjs --recrute --controle`, en ligne. Un job par saison au lieu de deux, limite inchangée.
- Runs : `52856146875` (`83712d728`), `52885237258` (Toulouse 4242, S6-10) et `52893283765` (Valence 4242, S8-10) sur
  `54663aad`, `52914919400` (Toulouse 7, S10, `83712d728`, sans l'appel `promote_cover` de l'outil). Résultats sur la branche
  `resultats-en-ligne`, gardés sept jours.
- **Versions mêlées** : les saisons relancées incluent aussi les changements arrivés dans `main` entre-temps, dont la règle des
  clubs endettés (#2181). Les dettes et le plafond à partir de la saison 6 ne sont donc pas une mesure pure de l'un ou l'autre.
- Non mesuré : interface Godot, Windows, PC de Léo, internationaux, questions de conférence en détail.
