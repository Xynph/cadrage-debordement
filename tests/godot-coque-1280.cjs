'use strict';
// Coque (barre du haut, menu de gauche, lecteur de musique) à 1280×720, 1366×768, 1920×1080 et 2560×1440, sur deux écrans (cinq avec captures),
// avec les noms de la carrière puis des noms très longs : rien ne sort de la barre ni du menu, rien ne se chevauche.
// Captures : CD_COQUE_CAPTURES=<dossier> (fenêtre réelle).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_COQUE_CAPTURES || '';

function preparer(profil) {
  const bridge = createBridge({ dataDir: profil, seed: 4242, now: 1794315600000 });
  let id = 0;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  try {
    settleClubMeetings(call('new_career', { mode: 'world-champ', club: 102, detailedLeagues: [] }), call);
    call('save');
  } finally { bridge.close(); }
}

test('Coque : barre du haut et menu de gauche propres dès 1280×720', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-coque-1280-'));
  if (captures) fs.mkdirSync(captures, { recursive: true });
  try {
    preparer(profil);
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-coque-1280.gd')],
      { encoding: 'utf8', timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_COQUE_CAPTURES: captures } });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.trim());
    if (r.error) throw r.error;
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /COQUE_1280 : \d+ contrôles, 0 échec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
