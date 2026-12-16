'use strict';
// Tranche 3/3 des issues de candidature du sélectionneur seul au club de la partie (voir tests/helpers/sans-passe-retour-club.cjs) : les trois
// tranches ensemble jouent exactement les cinq essais de l'ancien selection-retour-club-sans-passe.cjs, répartis pour tenir sous la limite d'une suite.
require('./helpers/sans-passe-retour-club.cjs').lancer(3, 3);
