'use strict';
// Vue du match au choix (« Complète » ou « Grand terrain ») : vestiaire de Gabi, réglages, réglages du match, aucune
// bascule sur l'écran du direct, rien d'envoyé au moteur. Exécution native Godot, sautée sans SDK.
// CD_VUE_DIRECT_CAPTURES=<dossier> (jeu rendu, bureau caché) reçoit les captures.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.log('SKIP godot-vue-direct.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const captures = process.env.CD_VUE_DIRECT_CAPTURES || '';
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-vue-direct-'));
try {
  require('./helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(root, 'monde.json'));
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(root, 'PrototypeGodot'),
    CD_VUE_DIRECT_DOSSIER: root, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'cles', CD_GODOT_SEED: '3'};
  for (const name of ['CD_VARIANTE_VISUELLE', 'CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
  if (captures) fs.mkdirSync(captures, {recursive: true});
  const result = spawnSync(godot, [...(captures ? [] : ['--headless']), '--max-fps', '60', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-vue-direct.gd')],
    {env, encoding: 'utf8', windowsHide: true, timeout: 600000});
  const log = (result.stdout || '') + (result.stderr || '');
  console.log(log);
  if (result.error) throw result.error;
  assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/);
  assert.match(log, /VUE_DIRECT \d+ controles, 0 echec/);
  assert.equal(result.status, 0, log);
} finally { fs.rmSync(root, {recursive: true, force: true}); }
