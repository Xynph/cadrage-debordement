# Contrôle sur dix saisons avec le `main` du 30/12 au soir (`83712d728`)

**Point d’étape : saisons 1 à 4, quatre carrières, aucun blocage, aucune erreur, aucun refus de sauvegarde.** Toulouse 4242 passe la saison 4 où #2170 se bloquait (correction #2171). Mesure en cours.

## Méthode

Celle de `docs/bilan-dix-saisons-20261230.md` (#2170), sans changement de script : Toulouse et Valence, graines 7 et 4242,
`scripts/mesure-equilibre-saisons.cjs --recrute --controle`, tout en ligne (run `52856146875`, branche temporaire
`mesure-monde/n30-dix-saisons`, résultats sur `resultats-en-ligne`, `runs/52856146875<carrière><saison>`). Seule différence : un job par
saison au lieu de deux, limite inchangée (355 min). La référence #2170 est recalculée depuis ses relevés bruts (run `52714538934`).

## Saisons 1 à 3 (moyenne des quatre carrières ; entre parenthèses #2170)

| Mesure | S1 | S2 | S3 |
| --- | --- | --- | --- |
| Niveau moyen après l'été | 67,2 (67,2) | 67,5 (67,6) | 67,8 (67,8) |
| Joueurs 90+ | 58 (58) | 54 (54) | 54 (54) |
| 85-89 | 330 (330) | 346 (345) | 343 (343) |
| 80-84 | 599 (599) | 583 (587) | 572 (573) |
| 75-79 | 628 (628) | 610 (611) | 633 (631) |
| Âge moyen | 26,2 (26,2) | 26,5 (26,5) | 26,5 (26,5) |
| Clubs sous zéro / endettés (sur 115) | 1,3/2,3 (1,3/2,3) | 1,3/7,3 (1,5/7,5) | 2,3/10,0 (3,3/9,8) |
| Clubs au-dessus de la limite salariale | 2,5 (2,5) | 0,3 (0,3) | 0,3 (0) |
| Effectif le plus court / le plus long | 37/71 (37/71) | 38/65 (36/66) | 36/60 (34/59) |
| Sauvegarde compressée en fin de saison (Mo) | 5,0 (5,0) | 5,6 (5,6) | 5,8 (5,7) |
| Renvois (4 carrières) | 0 (0) | 0 (0) | 0 (1) |
