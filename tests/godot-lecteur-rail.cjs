'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
// Lecteur de musique du menu gauche (variante « dock », 20/12/2026) : présent à 720/1080/1440 p, sous le groupe central et
// au-dessus de Carrière, titre ≥ 11 px, volume à zone cliquable haute, commandes actives.
// Captures : CD_LECTEUR_GRAPHICS=1 CD_LECTEUR_OUTPUT=<dossier>.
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
    const model = settleClubMeetings(call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }), call);
    assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l => l.detailed).map(l => l.id), ['elite']);
    call('save');
  } finally { bridge.close(); }
}

test('Lecteur musique : sonde et captures', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-lecteur-'));
  try {
    preparer(profil);
    const args = [...(process.env.CD_LECTEUR_GRAPHICS === '1' ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, process.env.CD_LECTEUR_SCRIPT || 'godot-lecteur-rail.gd')];
    const r = spawnSync(godot, args, { cwd: racine, encoding: 'utf8', timeout: 400000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil } });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie);
    assert.match(sortie, /LECTEUR_ECHECS 0/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
