'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
// Réglages « Commandes en images » (choix 55 B du 07/12/2026) dans le vrai jeu Godot : carrière world-champ,
// chaque réglage se clique et s'enregistre, la page tient sans défilement à 1280×720, 1920×1080 et 2560×1440.
// Captures (affichage graphique) : CD_REGLAGES_GRAPHICS=1 CD_REGLAGES_OUTPUT=<dossier>.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

function preparer(profil) {
  const bridge = createBridge({ dataDir: profil, seed: 4242, now: 1794315600000, renvoiManager: true });
  let id = 0;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  try {
    const model = settleClubMeetings(call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }), call);
    assert.deepEqual(model.clubLife.leagueDetail.leagues.filter(l => l.detailed).map(l => l.id), ['elite']);
    call('save');
  } finally { bridge.close(); }
}

test('Réglages en images : commandes cliquables, préférences enregistrées, une seule page aux trois tailles', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reglages-'));
  try {
    preparer(profil);
    const graphique = process.env.CD_REGLAGES_GRAPHICS === '1';
    const ecran = process.platform === 'win32' ? [] : ['--display-driver', 'x11'];
    const args = [...(graphique ? [...ecran, '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-reglages-images.gd')];
    const virtuel = graphique && process.platform !== 'win32' && !process.env.DISPLAY;
    const r = spawnSync(virtuel ? 'xvfb-run' : godot, virtuel ? ['-a', '-s', '-screen 0 2560x1440x24', godot, ...args] : args, { cwd: racine, encoding: 'utf8', timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_REGLAGES_OUTPUT: process.env.CD_REGLAGES_OUTPUT || '' } });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
    const ligne = journal.split('\n').find(l => l.startsWith('REGLAGES '));
    assert.ok(ligne, 'rapport Godot : ' + journal.slice(-2000));
    const rapport = JSON.parse(ligne.slice('REGLAGES '.length));
    assert.deepEqual(rapport.failures, []);
    assert.equal(r.status, 0, journal.slice(-3000));
    console.log('Réglages en images (Godot) : ' + rapport.checks + ' contrôles');
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
