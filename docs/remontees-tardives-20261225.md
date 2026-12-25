# Remontées en fin de match : l'équipe qui mène gère (25 décembre 2026)

Option B de [realisme-matchs-20261225.md](realisme-matchs-20261225.md), validée par Léo le 25/12/2026. Définition inchangée : match de
championnat, écart de 11 à 14 points à la 75e, 7 points ou moins à la fin. Réel : 20 à 25 %. Cible de Léo : environ 20 %.

Mesuré sur `2b0b474e` (avant), puis avec le réglage : six saisons Monde complètes chacun (graines 4242, 7, 2026, 99, 11, 555 ; club 102,
sélections comprises), 5 064 matchs des six championnats par série.

## Ce que l'échantillon permet de dire

Compter les remontées d'une saison (une centaine de cas) laisse ±8 points ; six saisons (environ 550 cas) laissent ±3 à ±3,5. La mesure a donc
gagné une option `--rejeux` : chaque match mené de 11 à 14 points à la 75e est rejoué 40 fois jusqu'au bout, avec l'ancien et le nouveau
réglage et les mêmes tirages, sans rien changer à la saison (vérifié : saison identique à `main`, graine 4242). Contrôle : 1 100 fins de match
jouées sur l'original (20,1 %) et sur la copie (20,2 %).

| | Avant | Maintenant | Marge (95 %) |
| --- | --- | --- | --- |
| Remontées comptées, six saisons | 15,5 % (575 cas) | 23,5 % (544 cas) | ±3 à ±3,6 |
| Rejeux, situations des saisons « avant » | 18,9 % | non rejoué avec ce réglage | ±1,2 |
| Rejeux, situations des saisons « maintenant » | 20,1 % | **22,9 %** | ±1,3 |

- **Sûr** : le réglage ajoute environ 3 points de remontées (mêmes situations, mêmes tirages).
- **Probable** : le vrai niveau d'avant était de 19 à 20 %, pas 15 % : les séries basses étaient en partie de la malchance. Le niveau est
  maintenant de 22 à 23 %, au milieu du réel et un peu au-dessus des 20 % visés.
- **Pas sûr** : le passage de 15,5 à 23,5 % au comptage exagère l'effet. Par championnat, le comptage seul (40 à 170 cas) ne dit rien.

Par championnat, aux rejeux (avant → maintenant, ±2 à ±4) : Top 14 20,0 → 23,0, Premiership 19,8 → 22,2, URC 25,5 → 26,9,
Pro D2 15,9 → 19,3, Super Rugby 21,7 → 25,4, Japon 21,4 → 24,5.

## Le réglage

`DEFENSE_REGROUPEE.deuxScores.avance` (`dist/tactical-plans.js`), à partir de la 72e et d'au moins 11 points d'avance, pour les deux équipes :

- l'équipe qui mène garde 90 % de sa défense regroupée à 11 points d'avance, 5 points de moins par point d'avance, 65 % au moins ;
- « Fin de match » du banc qui mène prime. « Jouer la montre » : défense entière, exactement comme avant. « Tout tenter » : 30 % de la
  défense, et l'attaque du meneur ne lève plus le pied (`gestionScore`, `dist/rugby.js`) ;
- aucun tirage ajouté, aucun texte, rien à l'écran n'annonce une remontée.

Sur le banc de `tests/match-gestion-avance.cjs` (score fixé, 1 152 fins par ligne) : avant 24,2 %, maintenant 28,3 %, « Jouer la
montre » 23,5 %, « Tout tenter » 32,7 %. Ce banc est plus haut que la saison ; seuls les écarts comptent.

Marque de journal `gestionAvance`, champ `avanceVersion` sur le match : une ligne d'avant, un match déjà commencé et les autres affiches
de son jour gardent l'ancien réglage.

Essayé aussi (gain aux rejeux) : 95 % puis 5 par point, +2,1 ; 85 %, +3,5 ; 70 %, +5,5 ; sans défense regroupée du tout, +10.

## Autres repères, six saisons, avant → maintenant

| | Top 14 | Premiership | URC | Pro D2 | Super Rugby | Japon | Les six |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Matchs par série | 1 092 | 540 | 864 | 1 440 | 480 | 648 | 5 064 |
| Points | 50,1 → 50,1 | 55,7 → 56,3 | 49,9 → 51,0 | 47,2 → 47,3 | 56,3 → 56,7 | 59,5 → 60,5 | 51,6 → 52,1 |
| Essais | 6,1 → 6,0 | 7,2 → 7,3 | 6,3 → 6,5 | 6,0 → 6,0 | 7,4 → 7,5 | 8,2 → 8,3 | 6,6 → 6,7 |
| 7 points ou moins (%) | 38,2 → 37,5 | 34,1 → 35,7 | 38,0 → 39,5 | 39,1 → 41,9 | 33,8 → 35,2 | 28,7 → 28,4 | 36,3 → 37,5 |
| Réel (%) | 40 | 36 | 41 | 42 | 35 | 30 | |
| Le favori gagne (%) | 58,4 → 56,6 | 67,4 → 70,7 | 70,7 → 72,5 | 56,7 → 55,8 | 74,5 → 71,2 | 79,1 → 75,8 | 65,3 → 64,6 |
| À domicile (%) | 71,6 → 73,4 | 61,3 → 60,6 | 61,0 → 60,3 | 72,4 → 70,8 | 64,6 → 64,2 | 47,4 → 50,6 | 65,2 → 65,3 |
| Cartons jaunes | 1,19 → 1,24 | 1,18 → 1,18 | 1,32 → 1,29 | 1,25 → 1,28 | 1,22 → 1,19 | 1,20 → 1,18 | 1,23 → 1,24 |

Rouges 0,07 → 0,08. Notes par maillot : chaque poste à 0,03 près. Favori : −0,7 point, dans la marge (±2). Le réglage n'y est presque pour
rien : il était déjà un point moins souvent devant à la 75e (66,2 → 65,1 %), et l'équipe menée ne rattrape son retard que dans 0,7 % des cas
rejoués (0,6 % avant).

## Limites

- URC (27 %) un peu au-dessus du réel et Pro D2 (19 %) un peu en dessous : pas corrigé, ce serait un réglage par championnat.
- Les championnats suivis de loin (résultat rapide) ne changent pas.
- `tests/match-remontees-tardives.cjs` mesure toujours la défense entière (réglage d'avant, celui de « Jouer la montre »).
