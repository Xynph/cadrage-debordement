# Programme de pré-saison (25/12/2026)

Décision de Léo (`docs/saison-joueur-20261225.md`, options A, B et C refusées) : « tout un programme de pré saison dès le
début ». Du jour de reprise du club à la 1re journée, chaque semaine a ses séances ; le staff propose tout, le programme
s'applique seul, le manager le retouche s'il veut.

## Football Manager, pour référence

L'adjoint envoie le programme de reprise ; deux semaines de physique, puis de plus en plus de jeu ; premier amical en
semaine 3 ; récupération le lendemain de chaque amical ; dernière semaine plus légère ; tout se règle sur le même calendrier
que la saison ([guide Passion4FM](https://www.passion4fm.com/football-manager-pre-season-training-guide/)). On garde
l'idée, sans double séance ni réglage obligatoire.

## Phases

Remise en route et tests physiques → gros travail physique → technique et conquête → plan de jeu et automatismes → matchs
amicaux → fraîcheur. Leur durée suit la date de reprise et la 1re journée du championnat : 3 semaines (reprise du 10 août en
Élite) à 13 (Super Rugby, avec une coupure pour les fêtes). Le bloc d'amicaux part de la semaine du dernier amical avant la
semaine de fraîcheur. Semaines types, attribution des phases et valeurs : `native/engine/programme-presaison.json`.

- Amical : mise en place légère la veille, repos le lendemain, récupération le surlendemain. Stage : la semaine du stage prend
  la semaine type de l'orientation choisie. Dates des amicaux et décisions inchangées.
- Un ou plusieurs vrais jours de repos par semaine. Avant la reprise : congés, aucune séance ne se pose.
- Internationaux : même date de retour qu'avant (reprise-choisie-20261113.md) ; rien ne leur est compté avant, puis deux
  semaines de programme allégé.

## Ce que ça change dans la partie

- Avant l'ouverture du calendrier, chaque semaine close est simulée pour tous les clubs qui ont repris : condition, charge,
  progression, petit risque de blessure, blessés soignés. Après l'ouverture (deux semaines en France, cinq en Angleterre,
  jusqu'à décembre au Japon et février dans le Pacifique), les clubs gérés reçoivent les mêmes effets que le manager.
- Clubs gérés : ils jouent aussi leurs amicaux (fatigue, minutes, blessures d'un match simulé) ; avant, seul le club du
  manager en payait le prix.
- Programme du manager comparé à celui du staff, en séances : trop peu de physique, retard de condition et blessures aux quatre
  premiers matchs ; trop, jambes lourdes et risque ; trop peu de jeu, automatismes en retard. Une ou deux séances d'écart ne
  comptent pas. L'écran ne montre jamais cet écart (`S.reprise.travail`).
- Progression : le travail d'une saison est réparti sur les semaines d'été en plus, le total annuel ne monte pas.
- « Effectuer la séance » marche dès la reprise et ne fait plus sauter l'été.

## Carrières déjà commencées

`S.preSaison`, posé à la création ou à « Nouvelle saison » (marque de journal `preSaison` sur ces deux lignes). Une partie en
cours garde ses règles jusqu'à sa prochaine saison ; un ancien journal se rejoue comme avant.

## Mesure

Sonde : `node scripts/sonde-presaison.cjs --graine 7 [--sans]` (club 6, une saison, matchs délégués, programme du staff).
Sans → avec le programme :

| Graine | Condition à la 1re journée (nous ; clubs de l'Élite) | Blessés par club (nous ; Élite) | Progression sur la saison (nous ; monde) | Victoires sur 5 |
| --- | --- | --- | --- | --- |
| 7 | 84,5 → 82,6 ; 97,2 → 96,2 | 2 → 3 ; 0 → 0,9 | 1,52 → 1,52 ; 0,822 → 0,819 | 3 → 1 |
| 4242 | 84,7 → 82,7 ; 97,2 → 96,1 | 0 → 0 ; 0 → 0,9 | 1,70 → 1,68 ; 0,824 → 0,817 | 2 → 2 |
| 99 | 84,9 → 82,9 ; 97,2 → 96,1 | 1 → 1 ; 0 → 1,1 | 1,64 → 1,59 ; 0,833 → 0,825 | 3 → 3 |

Le niveau général ne monte pas. Les clubs gérés ont désormais leurs blessés d'amical, comme nous. Notre condition plus basse
que la leur existait déjà : dernier amical le 29 août, en cadence hebdomadaire. Quinze matchs ne disent rien des résultats.
