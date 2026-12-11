'use strict';
process.env.CD_MATCH_3D = '1';
// Effectif en 1366×768 (et 1920×1080, 2560×1440) : la rangée recherche, puces, menu Poste et « Filtres & tri »
// ne se chevauche pas et tient dans la fenêtre. Carrière world-champ préparée ici, vrai jeu Godot.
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

test('Effectif : filtres sans chevauchement à 1366×768, 1920×1080 et 2560×1440', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-effectif-1366-'));
  try {
    preparer(profil);
    const args = ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-effectif-1366.gd')];
    const r = spawnSync(godot, args, { cwd: racine, encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SEED: process.env.CD_GODOT_SEED || '777', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('EFFECTIF1366 '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('EFFECTIF1366 '.length));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Effectif filtres (Godot) : ' + rapport.checks + ' contrôles');
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
