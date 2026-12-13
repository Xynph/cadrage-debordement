'use strict';
// Onglet « Rapport » de la fiche d'un club (maquette A « Terrain et bandes ») dans le vrai jeu Godot, carrière Monde :
// fiche du prochain adversaire, actions, joueurs cliquables, états pauvres, rien qui chevauche ni ne défile en
// 1280 × 720 et 1920 × 1080. Données du moteur : tests/rapport-adverse-monde.cjs.
// CD_RAPPORT_CAPTURES=<dossier> : rendu fenêtré et captures aux trois tailles (2560 × 1440 comprise).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE;
const racine = path.resolve(__dirname, '..');

// Même préparation que tests/godot-fiche-club.cjs : trois journées déléguées par le vrai moteur.
function preparer(profil, journees = 3) {
  const bridge = createBridge({ dataDir: profil, seed: 4242, now: 1794315600000 });
  let id = 0, model;
  const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); model = r.model; return model; };
  try {
    call('new_career', { mode: 'world-champ', club: 0 });
    for (let j = 0, garde = 0; j < journees && garde < 40; garde++) {
      model = settleClubMeetings(model, call) || model;
      if (model.next) {
        if (!model.selection.valid) call('auto_lineup');
        model = skipMatchTalk(call('begin_match'), call);
        call('delegate'); j++;
        model = skipMatchTalk(model, call);
        model = settleClubMeetings(model, call) || model;
      }
      const r = bridge.handle({ id: ++id, command: 'finish_round', payload: {} });
      if (r.ok) model = r.model;
    }
    call('save');
    return model;
  } finally { bridge.close(); }
}

function lancer(profil, taille, captures) {
  const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
  const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(racine, 'native/godot'), '--script', path.resolve(__dirname, 'godot-rapport-club.gd')], {
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_RAPPORT_CAPTURES: captures || '', CD_RAPPORT_TAILLE: taille },
    encoding: 'utf8', windowsHide: true, timeout: 440000,
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-5000));
  const ligne = journal.split('\n').find(l => l.startsWith('RAPPORT_CLUB '));
  assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
  console.log(ligne);
  assert.deepEqual(JSON.parse(ligne.slice('RAPPORT_CLUB '.length)).failures, [], journal.slice(-2000));
  assert.equal(r.status, 0, journal.slice(-3000));
}

test('Fiche club › Rapport (Godot, Monde) : actions, XV cliquable, états pauvres, 720p et 1080p', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-rapport-ui-'));
  const copies = [];
  try {
    preparer(profil);
    const captures = process.env.CD_RAPPORT_CAPTURES ? path.resolve(process.env.CD_RAPPORT_CAPTURES) : '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    for (const taille of captures ? ['1920x1080', '1280x720', '2560x1440'] : ['1920x1080', '1280x720']) {
      const copie = profil + '-' + taille;
      copies.push(copie);
      fs.cpSync(profil, copie, { recursive: true });
      lancer(copie, taille, captures);
    }
  } finally { for (const d of [profil, ...copies]) fs.rmSync(d, { recursive: true, force: true }); }
});
