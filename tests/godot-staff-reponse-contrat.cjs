'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Staff : rouvrir le devis pendant une prolongation et réessayer après un refus', { skip: !(process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE) && 'SDK Godot requis' }, () => {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  assert.ok(godot, 'Renseigner CD_GODOT_EXECUTABLE');
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-reponse-'));
  const racine = path.resolve(__dirname, '..');
  try {
    const jeu = Monde.ouvrir({ dataDir: profil, testVm: true });
    let staffId;
    try {
      let model = Monde.creer(jeu, 0);
      if (!model.clubLife.staffCareer.active) {
        model = jeu.call('staff_career_enable', { confirmed: true, context: model.clubLife.staffCareer.context });
      }
      assert.equal(Boolean(model.clubLife.staffEmployment?.enabled), false, 'contrat descriptif');
      const equipe = model.clubLife.staffCareer.teams.find(team => team.id === model.club.id);
      staffId = equipe.members.find(personne => personne.maxYears >= 3).id;
      // Échéance cette saison pour exposer les deux durées, sans avancer le calendrier.
      jeu.bridge.vm.run(`S.staffCareer.people.flat().find(p => p.id === ${JSON.stringify(staffId)}).contractEnd = S.season; nativeSectionsFresh = false; nativeStateVersions.reset();`);
      model = jeu.call('save');
      const membre = model.clubLife.staffCareer.teams.find(team => team.id === model.club.id).members.find(personne => personne.id === staffId);
      assert.ok(membre.canRenew && membre.minYears === 2 && membre.maxYears === 3, 'deux et trois saisons proposées');
    } finally {
      jeu.fermer();
    }
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.join(__dirname, 'godot-staff-reponse-contrat.gd')], {
      cwd: racine,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_STAFF_REPONSE_ID: staffId },
      encoding: 'utf8', windowsHide: true, timeout: 180000,
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/, journal);
    assert.equal(r.status, 0, journal);
    assert.match(journal, /STAFF_REPONSE_CONTRAT: 0 échec/);
  } finally {
    fs.rmSync(profil, { recursive: true, force: true });
  }
});
