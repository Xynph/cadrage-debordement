'use strict';
// Fenêtre d'imprévu (maquette B) : interface Godot réelle + worker réel, carrières Monde menées jusqu'à un car bloqué,
// un terrain gelé et une polémique d'arbitrage (tests/helpers/imprevu-en-attente.cjs), reprises par le jeu.
//   CD_IMPREVU_CAPTURES=<dossier> : captures 1280, 1920 et 2560 (rendu fenêtré requis).
//   CD_IMPREVU_PROFILS=<dossier>  : carrières préparées gardées et réutilisées (mise au point).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_IMPREVU_CAPTURES;
const gardes = process.env.CD_IMPREVU_PROFILS;

for (const type of ['car', 'gel', 'polemique']) {
  test(`Fenêtre d’imprévu « ${type} » : ouverte seule, sans défilement, un clic décide`, { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => {
    const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-imprevu-ecran-'));
    const profil = path.join(racine, 'profil');
    try {
      const garde = gardes && path.join(gardes, type);
      if (garde && fs.existsSync(garde)) fs.cpSync(garde, profil, { recursive: true });
      else {
        process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '1';
        const { preparer } = require('./helpers/imprevu-en-attente.cjs');
        fs.mkdirSync(profil);
        preparer(type, { dataDir: profil }).jeu.fermer();
        if (garde) fs.cpSync(profil, garde, { recursive: true });
      }
      const args = [...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-imprevu-fenetre.gd')];
      const result = spawnSync(godot, args, {
        env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_IMPREVU_TYPE: type }, encoding: 'utf8', windowsHide: true, timeout: 240000,
      });
      const output = (result.stdout || '') + (result.stderr || '');
      console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
      if (result.error) throw result.error;
      assert.equal(result.status, 0, output.slice(-6000));
      assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
      assert.match(output, /Fenêtre d’imprévu Godot · \d+ contrôles réussis/);
    } finally { fs.rmSync(racine, { recursive: true, force: true }); }
  });
}
