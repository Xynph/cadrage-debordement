'use strict';
// Points de contrôle 4 et 5 (scénario commun : helpers/discipline-amende-scenario.cjs).
const { test } = require('node:test');
const { jouer } = require('./helpers/discipline-amende-scenario.cjs');

test('Monde : amendes dues, appels jugés à J+4 et courriers conservés (points 4 et 5)', { timeout: 900000 }, () => jouer({ du: 4, au: 5 }));
