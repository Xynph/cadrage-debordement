'use strict';
// Multiplex de la journée en plein écran, maquette B « les courses » (choix de Léo du 08/12/2026), dans le vrai jeu :
// ouvert par un vrai clic sur le titre « Multiplex » de l'écran 2D du direct, puis par le menu « Plus » ; courses par
// enjeu et « Ça tombe » sans défilement ni coupe en 2560×1440, 1920×1080 et 1280×720 ; une ligne ouvre la petite fenêtre
// du club ; « Retour au terrain » (vrai clic) et Échap ramènent au match. Jeu rendu : bureau caché (godot-slot.ps1).
// CD_MULTIPLEX_B_CAPTURES=<dossier> reçoit multiplex-b-*.png. Carrière Monde préparée ici.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-multiplex-b : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {createBridge} = require('../native/engine/worker.cjs'), {settleClubMeetings} = require('./helpers/club-meetings.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-multiplex-b-'));
{
  // Carrière Monde arrêtée le jour du match (même préparation que godot-planche-direct-2d.cjs).
  const dataDir = fs.mkdtempSync(path.join(directory, 'carriere-'));
  const bridge = createBridge({dataDir, seed: 7, now: 1700000000000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true});
  let id = 0; const call = (command, payload = {}) => { const r = bridge.handle({id: ++id, command, payload}); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  let model = call('new_career', {mode: 'world-champ', club: 0});
  for (let day = 0; day < 120; day++) { model = settleClubMeetings(model, call); if (model.meta.calendarCadence?.matchReady) break; model = call('advance_day', {fromDate: model.meta.calendarToday}); }
  model = settleClubMeetings(model, call); model = call('auto_lineup'); if (!model.selection?.valid) call('promote_cover', {confirmed: true});
  fs.writeFileSync(path.join(directory, 'monde.json'), call('export').meta.exportText);
  bridge.close?.(); fs.rmSync(dataDir, {recursive: true, force: true});
}
const dossier = process.env.CD_MULTIPLEX_B_CAPTURES || path.join(directory, 'captures');
fs.mkdirSync(dossier, {recursive: true});
fs.copyFileSync(path.join(directory, 'monde.json'), path.join(dossier, 'monde.json'));
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_MULTIPLEX_B_CAPTURES: dossier, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'cles', CD_GODOT_SEED: '3'};
for (const name of ['CD_VARIANTE_VISUELLE', 'CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-multiplex-b.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 900000});
const output = (result.stdout || '') + (result.stderr || '');
console.log(output.split(/\r?\n/).filter(l => /MULTIPLEX_B|ECHEC|SCRIPT ERROR|^  - /.test(l)).join('\n'));
fs.rmSync(path.join(dossier, 'monde.json'), {force: true});
let echec = false;
if (result.status !== 0 || /SCRIPT ERROR/.test(output)) {
  echec = true;
  console.log('ECHEC godot-multiplex-b : code ' + result.status + (result.signal ? ', signal ' + result.signal : '') + (result.error ? ', ' + result.error.message : '')
    + (/SCRIPT ERROR/.test(output) ? ', erreur de script' : '') + ' ; fin du journal Godot :\n' + (output.split(/\r?\n/).filter(l => l.trim()).slice(-25).join('\n') || '(journal vide)'));
} else if (!/MULTIPLEX_B \d+ controles, 0 echec/.test(output)) {
  echec = true; console.log('ECHEC godot-multiplex-b : pas de ligne de bilan « N controles, 0 echec » ; fin du journal :\n' + output.split(/\r?\n/).filter(l => l.trim()).slice(-25).join('\n'));
}
fs.rmSync(directory, {recursive: true, force: true});
process.exit(echec ? 1 : 0);
