'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { gunzipSync } = require('node:zlib');

// Curseurs relevés sur les cinq carrières complètes avant le lot, dans l'ordre de la mesure.
const CURSEURS = new Map([[827381, 1405703130], [4242, 4205805329], [1729, 3538265977],
  [271828, 3269154980], [314159, 3490955903]]);
const GRAINES = [...CURSEURS.keys()];

const fichierTemoin = graine => path.join(__dirname, '../fixtures/banc', graine + '.json.gz');

function checkpointBanc(graine) {
  const { rng, etat } = JSON.parse(gunzipSync(fs.readFileSync(fichierTemoin(graine))));
  return { seed: rng, text: JSON.stringify(etat) };
}

module.exports = { GRAINES, CURSEURS, fichierTemoin, checkpointBanc };
