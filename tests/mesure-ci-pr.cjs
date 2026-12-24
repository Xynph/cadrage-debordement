'use strict';
// Mesure de la vitesse de la CI des PR (scripts/mesure-ci-pr.cjs) : centiles, runs écartés.
const assert = require('node:assert/strict');
const { centile, minutes, OBJECTIF_MIN } = require('../scripts/mesure-ci-pr.cjs');

assert.equal(centile([], 90), null);
assert.equal(centile([5], 90), 5);
assert.equal(centile([10, 1, 9, 2, 8, 3, 7, 4, 6, 5], 90), 9, 'neuf valeurs sur dix sont ≤ 9');
assert.equal(centile([10, 1, 9, 2, 8, 3, 7, 4, 6, 5], 50), 5);
const run = (duree, run_attempt = 1) => ({ run_attempt, run_started_at: '2026-12-24T10:00:00Z', updated_at: new Date(Date.parse('2026-12-24T10:00:00Z') + duree * 60000).toISOString() });
assert.deepEqual(minutes([run(20), run(1), run(45, 2), run(3)]), [20, 3], 'brouillons et relances écartés');
assert.equal(OBJECTIF_MIN, 20);
console.log('mesure de la CI des PR : OK');
