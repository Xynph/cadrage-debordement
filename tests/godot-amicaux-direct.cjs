'use strict';
// Jouer un amical de bout en bout sur le vrai jeu, vrais clics, « Moi » puis « Gabi » (tests/godot-amicaux-direct.gd).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const fin = process.env.CD_AMICAUX_DIRECT_FIN === '1';
test('Jouer un amical : avant-match, Moi ou Gabi, direct, après-match, Bureau (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: fin ? 2200000 : 1200000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-direct-godot-'));
  // CD_AMICAUX_DIRECT_FIN=1 : seulement l'amical dirigé jusqu'au bout, le direct relevé (et capturé) aux trois tailles.
  // CD_AMICAUX_DIRECT_GRAPHICS=1 + CD_AMICAUX_DIRECT_CAPTURES=<dossier> : rendu graphique et captures (bureau caché).
  const graphique = process.env.CD_AMICAUX_DIRECT_GRAPHICS === '1';
  try {
    const env = { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_MATCH_TEMPS_FORTS_VITESSE: '4' };
    delete env.CD_MATCH_TEMPS_FORTS;
    delete env.CD_MATCH_TEMPS_FORTS_NIVEAU;
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-amicaux-direct.gd'),
    ], { env, encoding: 'utf8', windowsHide: true, timeout: fin ? 2100000 : 1100000, maxBuffer: 64 * 1024 * 1024 });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR|DIAG/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /AMICAL EN DIRECT : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
