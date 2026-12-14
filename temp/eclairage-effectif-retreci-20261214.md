# Éclairage — effectif du club géré qui rétrécit (14/12/2026)

Verdict : **comportement voulu, pas un défaut à corriger seul**. Aucune correction faite. La fonte découle de la décision de
Léo du 19/11/2026 (« club joué : plus de plancher de 40 professionnels », `docs/gdd/calendrier-mutations.md` § 3 quater, règle 2),
déjà chiffrée le 20/11 (`docs/balance/balance-check-calendrier-mutations-20261120.md` § 9 : 40 → 36 → 33 → 31 « à surveiller »).
Ce qui reste ouvert est un choix de règle de jeu (alerte plus tôt ? coût de maintien ?), donc à Léo.

## Méthode
Sonde `temp/sonde-effectif.cjs` : club 29, graines 7, 4242, 99, 3 saisons, manager passif (aucune signature, aucune prolongation,
aucune promotion d'espoir), cadence hebdomadaire, mode rapide. Après chaque tour de jeu, comparaison de l'effectif du club géré
(entrées et sorties, avec contrat, âge, âge de retraite, destination). Journaux complets : `temp/effectif-g<graine>.json`.
Machine cloud, ~16 min par saison et par graine.

## Chiffres
| Graine | Fin S1 → après bascule | Fin S2 → après bascule | Fin S3 → après bascule |
|---|---|---|---|
| 7 | 40 → 38 | 38 → 35 | 35 → 32 |
| 4242 | 40 → 36 | 36 → 33 | 33 → 28 |
| 99 | 40 → 37 | 37 → 28 | 28 → **23** |

- **Aucune sortie en cours de saison** : l'effectif est constant du début à la fin de chaque saison. Toute la baisse tombe à la bascule de fin de saison.
- **Aucune entrée, jamais** (0 sur 9 bascules) : ni promotion d'espoir, ni joueur de complément, ni retour de prêt.
- 37 sorties au total (8 / 12 / 17 selon la graine), **toutes à contrat fini** (aucun joueur sous contrat n'est parti) :
  - **19 retraites** (âge de retraite atteint : 34-37 ans, notes 60-79) ;
  - **11 fins de contrat non prolongées, signés par un autre club** (dont des joueurs de 22 à 29 ans, notes 58-74) ;
  - **7 fins de contrat non prolongées, partis libres ou non classés** (la sonde ne retrouve pas leur destination).
- Pic de la graine 99, saison 2 : 9 contrats finissent la même année (3 à 5 les autres années) → 37 → 28 d'un coup.
- Âge moyen : 28,0 → 29,1 en 3 saisons ; 21 à 25 contrats courent encore un an après chaque bascule.
- Centre de formation : 57 à 75 espoirs restent dans l'académie, non promus (promotion manuelle) : la relève existe, elle n'est pas montée.

## Comparaison avec les clubs IA
Les clubs IA ne rétrécissent pas : effectif moyen 51,7 → 49,0, **minimum 40 à chaque relevé** (plancher de 40 gardé pour les clubs
gérés, décision du 19/11 § 3). Ils renouvellent (jusqu'à 5 libérations par club et par an), recrutent aux fenêtres 0 et 13,
et promeuvent leur académie (`aiRosterMeritPromotions`). Le club du manager n'a aucun de ces trois mécanismes : voulu, c'est le
manager qui joue ce rôle.

## Pourquoi ce n'est pas un défaut moteur
1. Règle décidée et documentée (19/11, GDD § 3 quater ; mesure du 20/11 § 9). Les chiffres d'aujourd'hui retombent sur les siens
   (36/33/31 alors, 36-38/33-35/28-32 maintenant).
2. Le jeu avertit déjà par ses canaux : courriers `contrats`, `prolongation`, `precontrat_approche`/`precontrat_signe`, annonce de
   retraite en janvier (`calAnnoncesRetraite`), arrêt « Effectif trop juste ». La sonde, en mode rapide, ne génère ni ne lit
   aucun courrier : elle mesure un manager qui ignore tout, pas un joueur réel.
3. Aucune incohérence : pas de doublon, pas de joueur fantôme, sorties à contrat fini seulement.

## Réserve de fond (côté jeu)
L'alerte « Effectif trop juste » ne se déclenche que lorsque la feuille de 23 ne peut plus être remplie, c'est-à-dire **trop tard** :
la graine 99 arrive à 23 après sa 3e bascule et passerait à 22 avec une retraite de plus. Le bilan du 20/11 demandait déjà
« pas sous 31 sans alerte visible » (§ 9) ; **aucune alerte avant ce seuil n'existe encore** (non trouvée dans `continuer-arrets.json` :
seuls `effectif_court`, `mercato`, `recruteur` et les courriers). Non vérifié : si le courrier `contrats` couvre déjà la fin de saison
à l'écran (à regarder dans le vrai Godot, hors portée de cette sonde).

## Options (choix de règle pour Léo)
| Option | Effet pour le joueur | Conséquence |
|---|---|---|
| A. Ne rien changer | Passif = effectif réduit puis espoirs en dépannage | Cohérent avec la décision du 19/11 ; risque de feuilles complétées par des espoirs en saison 4 pour un manager qui ne lit pas ses courriers |
| B. Alerte précoce (recommandée) : arrêt « Continuer » ou courrier avant la bascule (« 6 départs au 1er juillet : effectif prévu 31 ») | Le manager voit la chute avant qu'elle tombe | Présentation seulement (pas d'économie touchée) ; à poser comme seuil configurable (ex. effectif prévu < 33) ; déterministe, sans changer le moteur de simulation hors alerte |
| C. Promotion automatique d'espoirs à la bascule jusqu'à un plancher (ex. 35) aux conditions de l'académie | Effectif tenu sans action | Touche l'économie (salaires des promus) et retire de la décision au manager : contraire à la décision du 19/11 ; à mesurer par balance-check sur 3 graines |
| D. Renouvellement automatique des joueurs de moins de 30 ans à contrat fini | Moins de départs sans préavis | Mêmes réserves que C, plus risque de masse salariale hors plafond |

**Recommandation : B**, après un coup d'œil à l'écran dans le vrai Godot sur ce que dit déjà le courrier `contrats` (si l'alerte
existe de fait, choisir A). Ne pas faire C ni D sans accord de Léo.

## Non couvert
Courriers, arrêts de « Continuer » et écran réel (sonde en mode rapide) ; carrière journalière ; autres clubs que le 29 ; manager actif.
Destination des 7 sorties « libres/non classées » non vérifiée individuellement (agent libre purgé de la liste ou signature ultérieure).
