'use strict';
// Léo, 08/12/2026 : aucune infobulle au survol, aucun son, aucun réglage de son. Vrai jeu Godot, vraie souris
// (événements poussés dans la fenêtre) sur plusieurs écrans ; la carte du (i) reste.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

function preparer(profil) {
  const bridge = createBridge({ dataDir: profil, seed: 4242, now: 1794315600000 });
  let id = 0;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  try {
    settleClubMeetings(call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }), call);
    call('save');
  } finally { bridge.close(); }
}

test('Silence : aucune infobulle ni carte au survol, réglages de son revenus', { skip: !godot && 'SDK Godot requis' }, () => {
  const projet = fs.readFileSync(path.join(racine, 'native/godot/project.godot'), 'utf8');
  assert.doesNotMatch(projet, /^driver\/driver="Dummy"\r?$/m, 'pilote audio réel dans le projet (son rendu le 20/12/2026)');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-silence-'));
  try {
    preparer(profil);
    const args = ['--headless', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-silence.gd')];
    const r = spawnSync(godot, args, { cwd: racine, encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('SILENCE '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('SILENCE '.length));
    console.log(JSON.stringify(rapport.survols));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Silence (Godot) : ' + rapport.checks + ' contrôles');
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
