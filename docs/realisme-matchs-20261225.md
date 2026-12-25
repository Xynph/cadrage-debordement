# Réalisme des matchs : mesure et deux corrections (25 décembre 2026)

Items P1-6 à P1-9 de `docs/passation/a-faire.md`. Mesuré sur `87d7fb68`, puis après corrections : trois saisons Monde
complètes (graines 4242, 7, 2026 ; club 102, sélections comprises), moteur complet, 2 532 matchs de championnat.
Outil : `scripts/mesure-realisme-matchs.cjs`. Le bilan d'équilibre du 24/12 ne signalait aucun problème de match plus grave.

## Avant → après, par match

| | Top 14 | Premiership | URC | Pro D2 | Super Rugby | Japon | Les six | Repère |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Matchs mesurés | 546 | 270 | 432 | 720 | 240 | 324 | 2 532 | |
| Renvois aux 22 m | 0,94 → 1,62 | 0,82 → 1,76 | 0,97 → 1,66 | 1,03 → 1,94 | 0,88 → 1,48 | 0,88 → 1,59 | 0,95 → 1,71 | |
| Renvois sur la ligne d'essai | 0,89 → 1,18 | 1,13 → 1,24 | 0,98 → 1,18 | 0,89 → 1,16 | 0,95 → 1,32 | 1,11 → 1,41 | 0,97 → 1,22 | |
| **Les deux** | 1,83 → 2,80 | 1,95 → 3,00 | 1,95 → 2,84 | 1,92 → 3,10 | 1,83 → 2,80 | 1,99 → 3,00 | **1,92 → 2,93** | ≈ 3 |
| **Cartons jaunes** | 1,06 → 1,18 | 1,16 → 1,23 | 1,11 → 1,37 | 1,09 → 1,26 | 1,07 → 1,20 | 1,09 → 1,18 | **1,09 → 1,24** | 1,1 à 1,5 |
| Mêlées | 12,2 → 12,2 | 11,3 → 11,1 | 12,3 → 12,1 | 12,8 → 12,7 | 11,3 → 11,4 | 10,1 → 10,2 | 11,9 → 11,9 | Top 14 12-15, ailleurs 10-12 |
| Points | 50,7 → 50,6 | 57,5 → 54,8 | 49,8 → 49,5 | 48,0 → 46,8 | 56,6 → 57,1 | 59,7 → 58,8 | 52,2 → 51,4 | 51 / 55 / 49 / 48 / 57 / 61 |
| Essais | 6,2 → 6,1 | 7,5 → 7,0 | 6,3 → 6,2 | 6,1 → 5,9 | 7,4 → 7,6 | 8,2 → 8,0 | 6,7 → 6,6 | inchangé |
| Écart de 7 points ou moins (%) | 37,9 → 35,5 | 35,9 → 34,4 | 39,1 → 36,1 | 38,8 → 40,3 | 35,0 → 34,2 | 24,7 → 29,6 | 36,2 → 36,0 | 40 / 36 / 41 / 42 / 35 / 30 |
| Remontées tardives (%) | 16,9 → 16,7 | 11,5 → 17,2 | 31,4 → 15,2 | 14,3 → 9,6 | 11,5 → 21,4 | 26,3 → 18,9 | 19,0 → 15,2 | 20 à 25 |
| Le favori gagne (%) | 58,5 → 57,3 | 78,1 → 64,8 | 71,9 → 72,4 | 58,4 → 57,7 | 72,7 → 79,3 | 76,0 → 79,9 | 66,5 → 65,9 | inchangé |
| Victoires à domicile (%) | 73 → 73 | 62 → 60 | 64 → 61 | 69 → 70 | 61 → 65 | 52 → 46 | 65 → 65 | 76 / 64 / 63 / 74 / 63 / 50 |

Rouges et exclusions : 0,08 → 0,07 par match. Notes par maillot : chaque poste à 0,05 près, moyennes de 6,4 à 6,8.
Marge d'erreur (95 %) : cartons ±0,08 à ±0,14 par championnat ; matchs serrés ±4 à ±6 points par championnat, ±2 sur l'ensemble ;
remontées ±4 à ±5 points sur l'ensemble, ±7 à ±19 par championnat (26 à 84 cas seulement).

Une série intermédiaire (mêmes renvois, cartons plus forts : 1,39 jaune) donnait 2,95 renvois, 51,9 points, 37,2 % de matchs
serrés et 18,4 % de remontées. Ce dosage dépassait la borne haute de `match-lois-completes` (1,78 pour 1,7) : il a été baissé.

## Ce qui a changé

1. **Renvois.** Dans le camp adverse, un coup de pied raté file plus souvent dans l'en-but, la défense laisse plus souvent
   rouler un rasant derrière sa ligne, et une pénalité manquée est presque toujours morte (85 %, avant 60 %). Lois 12 et 21 :
   ballon mort ou tir manqué, renvoi aux 22 m ; coup de pied d'attaque aplati par la défense, renvoi sur la ligne d'essai.
   Réglages : `JEU_PIED.renvois` (`dist/tactical-plans.js`).
2. **Cartons jaunes.** Les fautes répétées comptent de nouveau (0,02 → 0,05) et une faute ordinaire vaut un peu plus souvent un
   carton (0,0385 → 0,045). Réglages : `CARTONS_REALISTES` (`dist/rugby.js`).

Marque de journal `realismeMatchs`, champ `realismeVersion` sur le match : une ligne de journal d'avant et un match déjà
commencé gardent les anciens réglages, et les autres affiches du jour suivent ce match en cours. Contrôle : 120 matchs rejoués sans la marque, journaux et statistiques identiques au
bit près à `main`.

## Ce qui n'a pas été touché

- **Mêlées** : déjà dans les repères ; le relevé de 10 datait d'avant les lois manquantes. Le Japon est au plancher.
- **Remontées tardives** : sous la cible dans les trois séries (19,0, 18,4 puis 15,2 %). L'écart entre séries reste dans le bruit,
  mais le niveau est trop bas. Proposition à Léo ci-dessous, rien n'est changé.
- **Matchs serrés** : 36,0 % sur l'ensemble, stable. Top 14 et URC sont 4 à 5 points sous le réel dans la dernière série, à moins
  de 3 points dans les deux autres : à revoir sur plus de saisons.
- **Récit** : 150 matchs relus (`CD_RECIT_MATCHS=150 node tests/match-recit-coherent.cjs`), aucune incohérence d'avantage, de
  récupération ou de renvoi.

## À trancher par Léo : les remontées tardives

Tranché le 25/12/2026 : option B, faite et mesurée dans [remontees-tardives-20261225.md](remontees-tardives-20261225.md).

- **A. Laisser ainsi.** Mener de deux scores à la 75e met presque à l'abri.
- **B. Desserrer un peu la défense de l'équipe qui mène** (conseillé), pour viser 20 % ; à mesurer sur au moins six saisons.
- **C. Faire pousser plus fort l'équipe menée** : plus spectaculaire, mais le favori risque de perdre plus souvent.

## Limites

- Le repère de 3 renvois vient des relevés du chantier de novembre ; aucune statistique officielle n'a été trouvée.
- Les championnats suivis de loin gardent leur calcul rapide des cartons (0,35 jaune par équipe).
- Le moteur suit les lois 2025 ; les retouches de juillet 2026 sur l'en-but ne sont pas intégrées.
