'use strict';
// Sauvegarde principale abîmée, précédente intacte, dans le vrai jeu (Godot sans fenêtre) : l'accueil propose
// « Reprendre la sauvegarde du JJ/MM à H h MM », et le clic ramène la carrière. Le moteur seul est couvert par
// tests/sauvegarde-secours.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Godot : sauvegarde abîmée, la précédente est proposée à l’accueil puis reprise', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot absent : définir CD_GODOT_EXECUTABLE pour ce contrôle.',
}, () => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'cd-godot-sauvegarde-precedente-'));
  let garde = false;
  try {
    // Carrière Monde aux options du vrai jeu (calendrier journalier), sauvegardée deux fois, puis fichier principal coupé.
    const jeu = ouvrir({ dataDir, journal: true });
    const dir = jeu.call('new_career', { mode: 'world-champ', club: 102 }).meta.dataDir;
    const club = jeu.call('save').club.name;
    jeu.bridge.close();
    const principal = path.join(dir, 'donnees.json');
    assert.ok(fs.existsSync(path.join(dir, 'donnees-precedentes.json')), 'sauvegarde précédente écrite');
    const entier = fs.readFileSync(principal);
    fs.writeFileSync(principal, entier.subarray(0, entier.length >> 1));

    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-sauvegarde-precedente.gd')], {
      cwd: path.resolve(__dirname, '..'),
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: dataDir, CD_TEST_CLUB_ATTENDU: club },
      encoding: 'utf8', timeout: 150000, windowsHide: true,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log('exit=' + result.status + '\n' + output.trim());
    if (result.error) console.error(result.error);
    garde = result.status !== 0 || /SCRIPT ERROR|Parse Error|ERROR:/.test(output);
    if (garde) { fs.writeFileSync(path.join(dataDir, 'godot.log'), output); console.log('Profil conservé : ' + dataDir); }
    assert.equal(result.status, 0, 'Godot : reprise de la sauvegarde précédente échouée');
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/, 'aucune erreur de script');
    assert.match(output, /^LIEN Reprendre la sauvegarde du /m);
    // La sauvegarde principale est de nouveau lisible sur le disque.
    assert.doesNotThrow(() => JSON.parse(fs.readFileSync(principal, 'utf8')), 'sauvegarde principale relisible');
  } finally {
    if (!garde) fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
