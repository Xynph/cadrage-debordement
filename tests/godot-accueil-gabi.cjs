'use strict';
// Accueil de Gabi (native/godot/ui/accueil_gabi.gd), sur le vrai jeu :
//   premier  : profil neuf, l'écran se montre, les réglages sont repris sans écriture, un geste s'enregistre, « Commencer » écrit le drapeau ;
//   deja     : drapeau présent, aucun écran, menu direct ;
//   revue    : « Revoir » rouvre l'écran, « Terminé » ne réécrit rien ;
//   ci       : sans variable de harnais (comme toute suite), l'écran ne se monte jamais.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-accueil-gabi : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-accueil-'));
const profile = path.join(directory, 'profil');
fs.mkdirSync(profile, {recursive: true});
for (const phase of ['premier', 'deja', 'revue', 'ci']) {
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profile, CD_ACCUEIL_PHASE: phase, CD_HARNAIS_ACCUEIL_GABI: phase === 'ci' ? '0' : '1'};
  if (phase === 'revue') env.CD_HARNAIS_ACCUEIL_GABI_REPRISE = '1';
  const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-accueil-gabi.gd')], {env, encoding: 'utf8', windowsHide: true, timeout: 240000});
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(directory, phase + '.log'), output);
  console.log('--- ' + phase + '\n' + output.split('\n').filter(line => /ACCUEIL|FAIL|ERROR/.test(line)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, phase + ' :\n' + output);
  assert.match(output, /ACCUEIL \d+ contrôles, 0 échecs/, phase);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|SHADER ERROR/, phase);
}
console.log('Journaux de l’accueil : ' + directory);
