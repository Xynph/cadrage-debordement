'use strict';
// Essais des onglets « façon FM » du Recrutement : Godot réel + worker réel, carrière Monde (world-champ).
// Captures (rendu graphique) : CD_RECRUTEMENT_FM_CAPTURES=<dossier>, taille CD_RECRUTEMENT_FM_TAILLE=1280x720.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

module.exports = function essai(titre, script, marque) {
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  test(titre, { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recrutement-fm-'));
    try {
      const captures = process.env.CD_RECRUTEMENT_FM_CAPTURES || '';
      if (captures) fs.mkdirSync(path.resolve(captures), { recursive: true });
      const r = spawnSync(godot, [
        ...(captures ? ['--windowed', '--rendering-driver', 'opengl3'] : ['--headless']),
        '--audio-driver', 'Dummy', '--max-fps', '120',
        '--path', path.resolve(__dirname, '../../native/godot'),
        '--script', path.resolve(__dirname, '..', script),
      ], {
        encoding: 'utf8', windowsHide: true, timeout: 420000, maxBuffer: 64 * 1024 * 1024,
        env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
          CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_GODOT_DATA_DIR: profil,
          CD_HARNAIS_COURRIER_LU: '1', CD_RECRUTEMENT_FM_CAPTURES: captures ? path.resolve(captures) : '' },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      console.log(journal.split('\n').filter(l => /RECRUTEMENT_|MESURE|FAIL|SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-6000));
      assert.match(journal, new RegExp(marque + ' \\d+ contrôles, 0 échec'), journal.slice(-6000));
      assert.equal(r.status, 0, journal.slice(-4000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
};
