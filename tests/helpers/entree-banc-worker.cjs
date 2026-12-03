'use strict';
// Pont de recette avant création : refus réel, puis réponse retenue hors du tube.
const fs = require('node:fs');
const path = require('node:path');
const readline = require('node:readline');
const { createBridge } = require('../../native/engine/worker.cjs');

const dataDirIndex = process.argv.indexOf('--data-dir');
const dataDir = dataDirIndex < 0 ? '' : (process.argv[dataDirIndex + 1] ?? '');
if (!path.isAbsolute(dataDir)) throw new Error('Dossier de recette absolu attendu.');
const bridge = createBridge({ dataDir });
const input = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
const temoin = path.join(dataDir, 'mesure-retenue.json');

input.on('line', line => {
  const demande = JSON.parse(line);
  if (demande.command === 'league_benchmark' && demande.payload.refresh === true) {
    const reponse = bridge.handle(demande);
    // Publier le témoin après calcul, sans donner la réponse au lecteur Godot.
    // L'ancienne connexion sera coupée pendant que son lecteur attend encore.
    fs.writeFileSync(temoin + '.tmp', JSON.stringify({ payload: demande.payload, ok: reponse.ok }));
    fs.renameSync(temoin + '.tmp', temoin);
    return;
  }
  if (demande.command === 'league_benchmark') {
    demande.payload.memoryGb = 6144;
  }
  const reponse = bridge.handle(demande);
  process.stdout.write(JSON.stringify(reponse) + '\n');
  if (demande.command === 'shutdown' && reponse.ok) {
    input.close();
    process.stdin.destroy();
  }
});

input.on('close', () => bridge.close());
