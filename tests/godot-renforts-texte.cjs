'use strict';
// Renforts d'urgence : le texte de la sous-page suit le réglage de feuille. En « Je fais moi-même », les recrues ne
// sont placées par personne : aucune place n'est annoncée. Quand le staff complète ou compose (et sur les anciennes
// carrières), elles prennent les places annoncées. Captures (bureau caché) : CD_RENFORTS_TEXTE_CAPTURES=<dossier>.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { spawnSync } = require('node:child_process');
const Monde = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXE || process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_RENFORTS_TEXTE_CAPTURES || '';

test('Renforts d\'urgence : le texte du vrai jeu suit le réglage de feuille', { skip: !godot && 'SDK Godot requis' }, () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-renforts-texte-'));
  const jeu = Monde.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    Monde.creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    run('for (const p of club().players) if (slotEligible(p, 0) || benchEligible(p, 1)) p.injury = 12; repairSheet();');
    // « historique » d'abord (carrière sans réglage), puis les trois réglages proposés au manager.
    for (const mode of ['historique', 'manuel', 'vides', 'staff']) {
      // Les blessures ouvrent des points médicaux : réglés avant de toucher au réglage de feuille.
      jeu.regler(jeu.call('snapshot'));
      if (mode !== 'historique') jeu.call('set_delegation', { key: 'feuille', mode });
      jeu.regler(jeu.call('snapshot'));
      assert.ok(JSON.parse(run('JSON.stringify(nativeModel().selection.coverage?.slots ?? [])')).length >= 2, mode + ' : devis de renforts');
      fs.writeFileSync(path.join(root, mode + '.json'), jeu.call('export').meta.exportText);
    }
  } finally { jeu.fermer(); }
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const result = spawnSync(godot, [...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-renforts-texte.gd')], {
    windowsHide: true, encoding: 'utf8', timeout: 240000,
    env: { ...process.env, APPDATA: path.join(root, 'appdata'), CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'), CD_RENFORTS_DOSSIER: root },
  });
  const log = (result.stdout || '') + (result.stderr || '');
  fs.rmSync(root, { recursive: true, force: true });
  if (result.error) { console.log(log); throw result.error; }
  assert.equal(result.status, 0, log);
  assert.match(log, /RENFORTS_TEXTE \d+ controles, 0 echec/, log);
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/, log);
});
