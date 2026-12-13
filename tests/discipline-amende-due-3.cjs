'use strict';
// Points de contrôle 6 et 7, puis changement de club (scénario commun : helpers/discipline-amende-scenario.cjs).
const { test } = require('node:test');
const { jouer } = require('./helpers/discipline-amende-scenario.cjs');

test('Monde : amendes dues, appels jugés à J+4 et courriers conservés (points 6 et 7, changement de club)', { timeout: 900000 }, () => jouer({ du: 6, au: 7 }));
