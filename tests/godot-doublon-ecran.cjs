'use strict';
// Écran « Semaine de doublon » dans le vrai jeu (tests/godot-doublon-ecran.gd) : carrière Monde menée jusqu'au départ
// des internationaux puis jusqu'à leur retour (helpers/doublon-carriere.cjs).
// CD_DOUBLON_CAPTURES=<dossier> (+ CD_DOUBLON_TAILLE=LxH) : captures. CD_DOUBLON_EXPORTS=<dossier> : exports déjà préparés.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { preparer } = require('./helpers/doublon-carriere.cjs');

test('Semaine de doublon (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-doublon-'));
  // Le jeu lancé ici est celui du joueur : semaine de doublon active.
  process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '0';
  let dossier = process.env.CD_DOUBLON_EXPORTS;
  if (!dossier) { dossier = profile; preparer(dossier); }
  const captures = process.env.CD_DOUBLON_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_DOUBLON_TAILLE || '1920x1080'] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-doublon-ecran.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0',
      CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_DOUBLON_DEPART: path.join(dossier, 'depart.json'), CD_DOUBLON_RETOUR: path.join(dossier, 'retour.json') },
    encoding: 'utf8', windowsHide: true, timeout: 600000, maxBuffer: 64 * 1024 * 1024,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /DOUBLON|FAIL|ERROR|at: /.test(l)).slice(0, 60).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /DOUBLON ECRAN \d+ controles, 0 echec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
});
