'use strict';
// Courriers d'arrivée dans un club (02/01/2027) : une fiche par type, quatre tailles, valeurs absentes, repli sur la lettre, liens.
// Godot réel + worker réel, carrière Monde ; le courrier est posé dans la boîte du modèle (une arrivée jouée serait
// trop longue : l'envoi par le moteur a ses propres suites).
// CD_ARRIVEE_CAPTURES=<dossier> : captures (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Courriers d’arrivée dans un club : fiches, repli et liens (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  // Les lettres viennent du moteur : une par voix (rangs variés), un retour, et la plus longue avec des noms longs.
  const D = require('../native/engine/courrier-arrivee.json');
  globalThis.nativeArriveeData = D; globalThis.accordManager = (m, f) => m;
  const { composer } = require('../native/engine/courrier-arrivee.cjs').factory();
  const faits = { nom: '§NOM', adv: '§ADV', date: '2026-09-11' };
  const tire = (voix, rang, retour = false) => { for (let i = 0; ; i++) { const l = composer(k => i + '|' + k, { retour, ...faits }); if (l.voix === voix && (retour || l.rang === rang)) return l; } };
  const lettres = Object.keys(D.lettre.voix).map((v, i) => ({ nom: (i + 1) + '-' + v, ...tire(v, i % 4) }));
  lettres.push({ nom: '6-retour', ...tire('blagueur', null, true) });
  const taille = l => l.lettre.blocs.map(b => typeof b === 'string' ? b : b.texte).join('').length;
  const plus = Object.entries(D.lettre.voix).flatMap(([v, x]) => x.lettres.map((lettre, rang) => ({ v, rang, lettre }))).sort((a, b) => taille(b) - taille(a))[0];
  lettres.push({ nom: 'longue', ...tire(plus.v, plus.rang) });
  const fichier = path.join(os.tmpdir(), 'rl27-lettres.json');
  fs.writeFileSync(fichier, JSON.stringify(lettres));
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-arrivee-'));
  try {
    const captures = process.env.CD_ARRIVEE_CAPTURES;
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-lettre.gd')], {
      env: { ...process.env, CD_LETTRES: fichier, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_ARRIVEE_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: captures ? 1500000 : 600000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /COURRIER_ARRIVEE|FAIL|ERROR|CAPTURE/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /COURRIER_ARRIVEE \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
