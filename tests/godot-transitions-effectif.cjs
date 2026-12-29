'use strict';
// Transitions de l'Effectif (29/12/2026) : jauges du groupe, menu « Filtres & tri ». Vraie carrière, vrais
// clics : durées, clic en plein mouvement, « Mouvement réduit ». Exécution native Godot, sautée sans SDK.
// Pas fixe de 60 images/s : les durées se comptent en images, quelle que soit la charge de la machine.
// CD_TRANSITIONS_CAPTURES=<dossier> (jeu rendu, bureau caché) : images successives avant/après.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.log('SKIP godot-transitions-effectif.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const captures = process.env.CD_TRANSITIONS_CAPTURES || '', rendu = !!captures;
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-transitions-'));
try {
  require('./helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(root, 'monde.json'));
  if (captures) fs.mkdirSync(captures, {recursive: true});
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'), CD_TRANSITIONS_DOSSIER: root};
  const result = spawnSync(godot, [...(rendu ? [] : ['--headless']), '--fixed-fps', '60', '--audio-driver', 'Dummy',
    '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-transitions-effectif.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 600000});
  const log = (result.stdout || '') + (result.stderr || '');
  console.log(log);
  if (result.error) throw result.error;
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
  assert.match(log, /TRANSITIONS \d+ controles, 0 echec/);
  assert.equal(result.status, 0, log);
} finally { fs.rmSync(root, {recursive: true, force: true}); }
