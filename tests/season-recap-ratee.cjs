'use strict';
// Récap de la saison passée (model.seasonRecap) et compteur des blessures de la saison (S.blessuresSaison) sur une vraie
// saison Monde jouée jusqu'à l'arrêt : saison ratée (club 13, relégué du Top 14, graine 4242).
// Contrôles : absent avant l'arrêt, cohérence des chiffres, barème recalculé, verdict, citations, déterminisme,
// S intact après le calcul, sauvegarde exportée puis importée (même récap, même compteur), ancienne sauvegarde sans
// compteur acceptée (compteur à zéro), blessure comptée, compteur remis à zéro à la saison suivante.
// Partie de l'ancienne suite tests/season-recap.cjs (découpée le 04/12/2026, contrôles identiques : tests/helpers/season-recap-commun.cjs).
require('./helpers/season-recap-commun.cjs').testClub(13);
