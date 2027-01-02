'use strict';
// La Composition ne perd plus personne (02/01/2027), dans le vrai jeu : le match affiché est celui qui vient (amical
// compris), une feuille vide propose deux choix sans rien remplir, ce qui manque est écrit et montré sur le terrain, un
// refus se lit en mots du club, l'échelle des lettres est à côté du terrain. Captures : CD_GUIDEE_CAPTURE=<dossier>.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { spawnSync } = require('node:child_process');
const Monde = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_GUIDEE_CAPTURE || '';

test('Composition guidée : bon match, feuille vide, manques et refus lisibles', { skip: !godot && 'SDK Godot requis' }, () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-composition-guidee-'));
  const jeu = Monde.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    let m = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
    jeu.regler(m);
    m = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    assert.ok((m.amicaux || []).some(a => !a.played), 'un amical à venir');
    assert.ok(m.selection.slots.every(s => s.playerId === null), 'feuille vide en « Je fais moi-même »');
    const ecrire = nom => fs.writeFileSync(path.join(root, nom + '.json'), jeu.call('export').meta.exportText);
    const lire = e => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + e + ')'));
    ecrire('vide');
    m = jeu.call('auto_lineup');
    assert.equal(m.selection.valid, true, 'proposition complète');
    const talonneur = m.selection.slots[1].playerId;
    jeu.call('set_lineup', { slot: 1, playerId: null });
    ecrire('manque');
    jeu.call('set_lineup', { slot: 1, playerId: talonneur });
    lire('(() => { for (const i of [2, 9]) player(S.lineup[i]).injury = 6; return 1; })()');
    jeu.regler(jeu.call('snapshot')); // point médical tenu : le manager peut changer sa feuille
    assert.deepEqual(lire('[2, 9].map(i => player(S.lineup[i]).injury > 0)'), [true, true]);
    ecrire('blesses');
  } finally { jeu.fermer(); }
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const result = spawnSync(godot, [...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-composition-guidee.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 420000,
    env: { ...process.env, APPDATA: path.join(root, 'appdata'), CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'), CD_GUIDEE_DOSSIER: root },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.rmSync(root, { recursive: true, force: true });
  if (result.error) { console.log(log); throw result.error; }
  assert.equal(result.status, 0, log);
  assert.match(log, /COMPOSITION_GUIDEE \d+ controles, 0 echec/, log);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/, log);
});
