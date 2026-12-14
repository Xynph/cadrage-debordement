# Mémoire des lignes du marché des libres — essai sans gain (14/12/2026)

Suite de `temp/eclairage-saison-lente-20261214.md` (option 1). Modèle : Sonnet 5.5. Machine cloud 4 cœurs, 2 graines en
parallèle (7 et 4242), Monde, club 29, cadence hebdomadaire, mode rapide. **Aucune PR** : le correctif est correct mais ne rend rien.

## Ce qui a été essayé (VÉRIFIÉ)
Branche `claude/memoire-lignes-marche-20261214` (commit « perf(projection) : lignes du marché des libres reprises… ») :
- `model.cjs` : les lignes du marché sont calculées dans une fonction ; si la projection par sections le demande
  (`nativeMarcheDiffere`), elles restent en attente (`null` à leur place, ordre des clés gardé) ;
- `worker.cjs` (`nativeMarche`) : après le relevé des versions, les lignes sont calculées par
  `nativeStateVersions.memoText('marche-libres', …)` : reprises tant que les sections de S lues au dernier calcul (relevé
  fin, mandataires de `state-versions.cjs`) et une clé des valeurs locales du modèle (places, trésorerie, budget de
  transferts, calendrier, mention de négociation close) sont identiques. `CD_MEMO_MARCHE=0` / `memoMarche:false` coupe ;
- `state-versions.cjs` : `memoText` accepte une clé facultative ;
- test `tests/projection-marche-entre-reponses.cjs` : (1) trois lectures de suite = un calcul, une section lue qui change ou la
  trésorerie qui change = un recalcul (échoue sans la mémoire : 0 calcul compté) ; (2) mêmes lignes à chaque réponse avec et
  sans la mémoire sur 2 lectures + 6 journées jouées (vert).

## Identité (VÉRIFIÉ)
`scripts/carriere-chrono.cjs --sortie` sur `main` (89343f5) puis avec le correctif, `--comparer`, graines 7 et 4242, saisons 1 et 2 :
**identique** (95 à 104 sections de S, soldes, effectifs, graine du hasard) en fin et après « Saison suivante », 4 contrôles sur 4.
Non exécuté : `CD_VERIFIER_PROJECTION=1` sur une saison complète (inutile une fois le gain nul).

## Mesure : aucun gain net (VÉRIFIÉ)
| Graine | S1 avant → après (s) | S2 avant → après (s) |
| --- | --- | --- |
| 7 | 997 → 1 002 | 1 446 → 1 509 |
| 4242 | 1 009 → 998 | 1 420 → 1 492 |

Phases du moteur, 2 saisons cumulées (s) : graine 7 `p.model` 343 → 163 **+ `p.marche` 177** (= 340) ; graine 4242 334 → 162 + 184
(= 346). La projection totale passe de 1 451 à 1 487 s (graine 7) et 1 438 à 1 485 s (4242) : +2 à +3 % (dans le bruit de la
charge, mais certainement pas −12 %).

## Pourquoi (cause établie)
- Taux de reprise réel (`temp/sonde-reprise-marche-20261214.cjs`, graine 7, saison 2) : **207 commandes sur 355 (58 %)** gardent
  les lignes ; ce sont les réunions (108), les conférences de presse (46), les accusés de réunion (37), 16 protocoles médicaux.
  `finish_round` (46), coup d'envoi (31), causerie (31) et délégation (31) changent toujours une entrée (date, direct, effectif).
- Mais calculer sous le relevé des lectures coûte ≈ 2× le calcul direct (micro-mesure : 670-1 100 ms contre 270-590 ms par
  réponse à 971 libres ; une reprise coûte 8-19 ms). 148 recalculs × ≈ +0,35 s annulent presque exactement les 207 reprises × ≈ 0,35 s.
  Seuil de rentabilité ≈ 50 % de reprises ; on est à 58 % : gain théorique ≈ 1-2 %, bruit compris.
- Le retard du relevé (`memoTextLater`, qui calcule direct puis relève après la réponse) ne change rien dans le harnais
  synchrone (le relevé s'exécute au début de la commande suivante) ; il aiderait seulement la latence dans le vrai jeu (temps mort).

## Recommandations
1. **Ne pas fusionner cette branche** : risque (clé d'invalidation, ordre des clés, état des mandataires) sans gain.
2. **Marché paresseux (option 2 de l'enquête)** reste la seule voie qui supprime vraiment le coût : ne projeter les lignes que sur
   demande de l'écran Recrutement/Recherche (commande dédiée), compte seul sinon. Gain attendu −143 s de `p.model` et une part des
   ≈ 70 s de `p.clubLife` par saison 2+, sans toucher à la suite de la carrière. Demande un accord avec l'interface Godot (tous
   les lecteurs de `model.market`) : décision de Léo / du directeur.
3. Si la mémoire des lignes est reprise un jour, il faut d'abord **diviser le surcoût du relevé** (relever un seul échantillon de
   lignes ne suffit pas : certaines lisent d'autres clubs ou une négociation) ; sinon viser plus de 70 % de reprises.
4. Pistes sans risque non essayées : réduire le nombre de projections complètes par tour (option 4), sections `history`/`economy`/`market`
   en sections suivies (≈ −12 s/saison).

## Non vérifié
- Saison 3 et suivantes ; mode complet (sans `rapide`) ; PC de Léo / vrai Godot.
- Écart de ± 3 % entre deux séries : une seule série « avant » et une « après » par graine, sous la même charge (2 simulations).
