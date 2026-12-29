'use strict';
// Fenêtre d'imprévu (maquette B) : interface Godot réelle + worker réel, carrières Monde menées jusqu'à un car bloqué,
// un terrain gelé et une polémique d'arbitrage (tests/helpers/imprevu-en-attente.cjs), reprises par le jeu.
//   CD_IMPREVU_CAPTURES=<dossier> : captures 1280, 1920 et 2560 (rendu fenêtré requis).
//   CD_IMPREVU_PROFILS=<dossier>  : carrières préparées gardées et réutilisées (mise au point).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { describe, test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const captures = process.env.CD_IMPREVU_CAPTURES;
const gardes = process.env.CD_IMPREVU_PROFILS;

// Une carrière menée jusqu'à l'imprévu, dans son propre processus (--preparer <type> <profil>).
if (process.argv[2] === '--preparer') {
  process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '1';
  const { jeu, modele } = require('./helpers/imprevu-en-attente.cjs').preparer(process.argv[3], { dataDir: process.argv[4] });
  // Rendez-vous du club tombés le même jour (presse, point médical, conseil) : ils passent avant l'imprévu dans « Action à
  // faire » (ui/action_obligatoire.gd). Le manager les tient d'abord ; l'imprévu reste seul en attente.
  assert.ok(jeu.regler(modele).clubLife.imprevus?.attente, 'imprévu toujours en attente après les rendez-vous du jour');
  jeu.fermer();
} else {
  // Trois imprévus indépendants (carrière, profil et jeu à eux), deux à la fois (25/12/2026) ; la polémique, la plus longue, d'abord.
  const { lancer } = require('./helpers/deux-a-la-fois.cjs');
  describe('Fenêtres d’imprévu', { concurrency: 2 }, () => {
    for (const type of ['polemique', 'car', 'gel']) test(`Fenêtre d’imprévu « ${type} » : ouverte seule, sans défilement, un clic décide`, { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, async () => {
      const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-imprevu-ecran-'));
      const profil = path.join(racine, 'profil');
      try {
        const garde = gardes && path.join(gardes, type);
        if (garde && fs.existsSync(garde)) fs.cpSync(garde, profil, { recursive: true });
        else {
          fs.mkdirSync(profil);
          const p = await lancer(process.execPath, [__filename, '--preparer', type, profil], { env: process.env });
          assert.equal(p.status, 0, `carrière « ${type} » : ` + (p.error?.message || p.signal || '') + p.output.slice(-3000));
          if (garde) fs.cpSync(profil, garde, { recursive: true });
        }
        const args = [...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-imprevu-fenetre.gd')];
        const result = await lancer(godot, args, {
          env: { ...process.env, CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_IMPREVU_TYPE: type }, timeout: 240000,
        });
        const output = result.output;
        console.log(output.trim().split('\n').filter(l => /contrôles|FAIL|ERROR/.test(l)).join('\n'));
        if (result.error) throw result.error;
        assert.equal(result.status, 0, (result.signal ? 'signal ' + result.signal + '\n' : '') + output.slice(-6000));
        assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
        assert.match(output, /Fenêtre d’imprévu Godot · \d+ contrôles réussis/);
      } finally { fs.rmSync(racine, { recursive: true, force: true }); }
    });
  });
}
