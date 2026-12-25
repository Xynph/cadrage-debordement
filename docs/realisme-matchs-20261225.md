# Réalisme des matchs : mesure et deux corrections (25 décembre 2026)

Items P1-6 à P1-9 de `docs/passation/a-faire.md`. Mesuré sur `87d7fb68`, puis après corrections : trois saisons Monde
complètes (graines 4242, 7, 2026 ; club 102, sélections comprises), moteur complet, 2 532 matchs de championnat.
Outil : `scripts/mesure-realisme-matchs.cjs`. Le bilan d'équilibre du 24/12 ne signalait aucun problème de match plus grave.

## Avant → après, par match

| | Top 14 | Premiership | URC | Pro D2 | Super Rugby | Japon | Les six | Repère |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Matchs mesurés | 546 | 270 | 432 | 720 | 240 | 324 | 2 532 | |
| Renvois aux 22 m | 0,94 → 1,66 | 0,82 → 1,56 | 0,97 → 1,63 | 1,03 → 1,90 | 0,88 → 1,49 | 0,88 → 1,64 | 0,95 → 1,69 | |
| Renvois sur la ligne d'essai | 0,89 → 1,19 | 1,13 → 1,47 | 0,98 → 1,26 | 0,89 → 1,16 | 0,95 → 1,27 | 1,11 → 1,40 | 0,97 → 1,26 | |
| **Les deux** | 1,83 → 2,85 | 1,95 → 3,03 | 1,95 → 2,89 | 1,92 → 3,06 | 1,83 → 2,76 | 1,99 → 3,04 | **1,92 → 2,95** | ≈ 3 |
| **Cartons jaunes** | 1,06 → 1,35 | 1,16 → 1,32 | 1,11 → 1,53 | 1,09 → 1,42 | 1,07 → 1,40 | 1,09 → 1,24 | **1,09 → 1,39** | 1,1 à 1,5 |
| Mêlées | 12,2 → 12,2 | 11,3 → 11,0 | 12,3 → 12,2 | 12,8 → 12,8 | 11,3 → 11,2 | 10,1 → 10,0 | 11,9 → 11,9 | Top 14 12-15, ailleurs 10-12 |
| Points | 50,7 → 50,2 | 57,5 → 55,5 | 49,8 → 50,5 | 48,0 → 47,8 | 56,6 → 57,3 | 59,7 → 58,4 | 52,2 → 51,9 | 51 / 55 / 49 / 48 / 57 / 61 |
| Essais | 6,2 → 6,1 | 7,5 → 7,2 | 6,3 → 6,4 | 6,1 → 6,1 | 7,4 → 7,4 | 8,2 → 8,0 | 6,7 → 6,6 | inchangé |
| Écart de 7 points ou moins (%) | 37,9 → 39,7 | 35,9 → 31,5 | 39,1 → 38,2 | 38,8 → 41,5 | 35,0 → 34,2 | 24,7 → 29,3 | 36,2 → 37,2 | 40 / 36 / 41 / 42 / 35 / 30 |
| Remontées tardives (%) | 16,9 → 20,9 | 11,5 → 11,8 | 31,4 → 21,8 | 14,3 → 16,7 | 11,5 → 22,2 | 26,3 → 17,4 | 19,0 → 18,4 | 20 à 25 |
| Le favori gagne (%) | 58,5 → 61,4 | 78,1 → 72,7 | 71,9 → 71,5 | 58,4 → 59,2 | 72,7 → 72,1 | 76,0 → 79,9 | 66,5 → 67,3 | inchangé |
| Victoires à domicile (%) | 73 → 70 | 62 → 59 | 64 → 65 | 69 → 70 | 61 → 63 | 52 → 49 | 65 → 65 | 76 / 64 / 63 / 74 / 63 / 50 |

Rouges et exclusions : 0,08 par match, inchangé. Notes par maillot : chaque poste à 0,04 près, moyennes de 6,4 à 6,8.
Marge d'erreur : cartons ±0,08 à ±0,14 par championnat ; matchs serrés ±4 à ±6 points ; remontées ±5 points sur l'ensemble,
±9 à ±20 par championnat (18 à 84 cas seulement).

## Ce qui a changé

1. **Renvois.** Dans le camp adverse, un coup de pied raté file plus souvent dans l'en-but, la défense laisse plus souvent
   rouler un rasant derrière sa ligne, et une pénalité manquée est presque toujours morte (85 %, avant 60 %). Lois 12 et 21 :
   ballon mort ou tir manqué, renvoi aux 22 m ; coup de pied d'attaque aplati par la défense, renvoi sur la ligne d'essai.
   Réglages : `JEU_PIED.renvois` (`dist/tactical-plans.js`).
2. **Cartons jaunes.** Les fautes répétées comptent de nouveau (0,02 → 0,08) et une faute ordinaire vaut un peu plus souvent un
   carton (0,0385 → 0,05). Réglages : `CARTONS_REALISTES` (`dist/rugby.js`).

Marque de journal `realismeMatchs`, champ `realismeVersion` sur le match : une ligne de journal d'avant et un match déjà
commencé gardent les anciens réglages. Contrôle : 120 matchs rejoués sans la marque, journaux et statistiques identiques au
bit près à `main`.

## Ce qui n'a pas été touché

- **Mêlées** : déjà dans les repères ; le relevé de 10 datait d'avant les lois manquantes. Le Japon est au plancher.
- **Remontées tardives** : 18 à 19 % sur l'ensemble, juste sous la cible. L'échantillon ne permet pas de juger un championnat.
- **Matchs serrés** : cinq championnats sur six à moins de 3 points du réel. La Premiership est à 31,5 % pour 36, dans la marge
  d'erreur (±6) : à revoir sur plus de saisons.
- **Récit** : 150 matchs relus (`CD_RECIT_MATCHS=150 node tests/match-recit-coherent.cjs`), aucune incohérence d'avantage, de
  récupération ou de renvoi.

## Limites

- Le repère de 3 renvois vient des relevés du chantier de novembre ; aucune statistique officielle n'a été trouvée.
- Les championnats suivis de loin gardent leur calcul rapide des cartons (0,35 jaune par équipe).
- Le moteur suit les lois 2025 ; les retouches de juillet 2026 sur l'en-but ne sont pas intégrées.
