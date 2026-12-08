'use strict';
// Écran 2D du match : score, phrase, listes, classement en direct, journal et petite fenêtre changent ENSEMBLE, quand le
// terrain arrive au fait ; en pause (vraie touche Espace), rien n'est annoncé en avance. Vrai jeu, vrai moteur, niveau
// « commentaire seul » (chaque fait passe par le terrain 2D) ; le terrain est avancé fait par fait par la suite, sans
// dépendre du temps. Puis la fin confiée à l'adjoint : rien ne reste en arrière. Carrière Monde ; ignoré sans SDK.
// CD_SYNCHRO_CAPTURES=<dossier> : vraie fenêtre 2560 × 1440, captures avant et après l'arrivée du terrain à l'essai.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-annonces-synchro : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {createBridge} = require('../native/engine/worker.cjs'), {settleClubMeetings} = require('./helpers/club-meetings.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-synchro-'));
{
  // Carrière Monde arrêtée le jour du match (même préparation que godot-match-fil-apres-temps-fort.cjs).
  const dataDir = fs.mkdtempSync(path.join(directory, 'carriere-'));
  const bridge = createBridge({dataDir, seed: 7, now: 1700000000000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true});
  let id = 0; const call = (command, payload = {}) => { const r = bridge.handle({id: ++id, command, payload}); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  let model = call('new_career', {mode: 'world-champ', club: 0});
  for (let day = 0; day < 120; day++) { model = settleClubMeetings(model, call); if (model.meta.calendarCadence?.matchReady) break; model = call('advance_day', {fromDate: model.meta.calendarToday}); }
  model = settleClubMeetings(model, call); model = call('auto_lineup'); if (!model.selection?.valid) call('promote_cover', {confirmed: true});
  fs.writeFileSync(path.join(directory, 'monde.json'), call('export').meta.exportText);
  bridge.close?.(); fs.rmSync(dataDir, {recursive: true, force: true});
}
const captures = process.env.CD_SYNCHRO_CAPTURES || '';
if (captures) fs.mkdirSync(captures, {recursive: true});
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_MATCH_SYNCHRO_ARTIFACTS: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '4', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: '3'};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--resolution', '2560x1440'] : ['--headless'];
const result = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-annonces-synchro.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 600000});
const output = (result.stdout || '') + (result.stderr || ''); console.log(output);
fs.rmSync(directory, {recursive: true, force: true});
if (result.error) throw result.error;
assert.equal(result.status, 0, output);
assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
assert.match(output, /MATCH_SYNCHRO \d+ controles, 0 echec/);
