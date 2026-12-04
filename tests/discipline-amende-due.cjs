'use strict';
// Points de contrôle 1 à 3 (scénario commun : helpers/discipline-amende-scenario.cjs ; suites -2 et -3 pour la suite).
const { test } = require('node:test');
const { jouer } = require('./helpers/discipline-amende-scenario.cjs');

test('Monde : amendes dues, appels jugés à J+4 et courriers conservés (points 1 à 3)', { timeout: 900000 }, () => jouer({ du: 1, au: 3 }));
