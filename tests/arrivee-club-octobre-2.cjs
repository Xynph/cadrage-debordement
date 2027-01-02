'use strict';
// Même contrôle que tests/arrivee-club-octobre.cjs, autre graine et autre club (fichier à part : suites jouées séparément).
process.env.CD_SAISON_GRAINE = '4242';
process.env.CD_SAISON_CLUB = '102';
require('./arrivee-club-octobre.cjs');
