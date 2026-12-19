'use strict';
// Une défaite laisse une histoire (19/12/2026) : le vrai moteur écrit le récit, le vrai Godot l'affiche à trois endroits
// (variante A : fiche du courrier ; C : Club › Histoire › Souvenirs). États : CD_RECIT_ETATS (vide,normal,plein ; défaut normal,plein).
// Captures : CD_RECIT_CAPTURES=<dossier> (1920×1080, 2560×1440, 1280×720). La variante B (carte de l'après-match) :
// godot-defaite-recit-soir.gd, sur une projection de fin de match.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { preparer } = require('./helpers/defaite-recit-etats.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const etats = (process.env.CD_RECIT_ETATS || 'normal,plein').split(',');

if (process.env.CD_RECIT_SEUL_B !== "1") for (const etat of etats) {
  test('Défaite : le récit s’affiche dans le courrier et dans les souvenirs du club (' + etat + ')', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recit-'));
    try {
      const donnees = path.join(profil, 'data');
      preparer(donnees, etat);
      const captures = process.env.CD_RECIT_CAPTURES || '';
      if (captures) fs.mkdirSync(captures, { recursive: true });
      const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-defaite-recit.gd')], {
        encoding: 'utf8', windowsHide: true, timeout: 600000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: donnees, CD_RECIT_ETAT: etat },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      console.log(journal.split('\n').filter(l => /^(FAIL|RECIT)/.test(l)).join('\n'));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      assert.match(journal, /RECIT \d+ controles, 0 echec/, journal.slice(-4000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}

// Variante B : carte de l'après-match, sur une projection de fin de match (godot-defaite-recit-soir.gd).
test('Défaite : la carte du soir dans l’après-match (vide, normal, plein)', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const captures = process.env.CD_RECIT_CAPTURES || '';
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
  const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-defaite-recit-soir.gd')], {
    encoding: 'utf8', windowsHide: true, timeout: 600000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath },
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  console.log(journal.split('\n').filter(l => /^(FAIL|RECIT)/.test(l)).join('\n'));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
  assert.match(journal, /RECIT \d+ controles, 0 echec/, journal.slice(-4000));
});
