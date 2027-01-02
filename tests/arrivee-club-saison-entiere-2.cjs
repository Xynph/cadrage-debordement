'use strict';
// Même contrôle que tests/arrivee-club-saison-entiere.cjs, autre graine et autre club (fichier à part : une saison par suite).
process.env.CD_SAISON_GRAINE = '4242';
process.env.CD_SAISON_CLUB = '102';
require('./arrivee-club-saison-entiere.cjs');
