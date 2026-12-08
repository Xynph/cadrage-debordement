'use strict';
// Match en 2D seulement (Léo, 08/12/2026, native/godot/match_3d.gd) : avec un réglage 3D enregistré, le match se joue en
// 2D, aucun choix 3D n'est visible (Réglages, formulaire de réglages, avant-match, en match) et le réglage reste tel quel.
// CD_MATCH_2D_SEUL=<dossier> reçoit les captures. Jeu rendu : à lancer sous godot-slot.ps1 (jeu invisible).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-2d-seul : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {createBridge} = require('../native/engine/worker.cjs'), {settleClubMeetings} = require('./helpers/club-meetings.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-2d-seul-'));
let echec = true;
try {
  // Carrière Monde arrêtée le jour du match (même préparation que godot-menu-joueur-match.cjs).
  const carriere = fs.mkdtempSync(path.join(directory, 'carriere-'));
  const bridge = createBridge({dataDir: carriere, seed: 7, now: 1700000000000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true});
  let id = 0; const call = (command, payload = {}) => { const r = bridge.handle({id: ++id, command, payload}); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  let model = call('new_career', {mode: 'world-champ', club: 0});
  for (let day = 0; day < 120; day++) { model = settleClubMeetings(model, call); if (model.meta.calendarCadence?.matchReady) break; model = call('advance_day', {fromDate: model.meta.calendarToday}); }
  model = settleClubMeetings(model, call); model = call('auto_lineup'); if (!model.selection?.valid) call('promote_cover', {confirmed: true});
  const sortie = process.env.CD_MATCH_2D_SEUL || path.join(directory, 'captures');
  fs.mkdirSync(sortie, {recursive: true});
  const monde = path.join(directory, 'monde.json');
  fs.writeFileSync(monde, call('export').meta.exportText);
  bridge.close?.(); fs.rmSync(carriere, {recursive: true, force: true});
  // Profil dont les réglages du match sont tous « 3D » : match complet, caméra au contact, scène détaillée, soirée.
  const profil = path.join(directory, 'jeu', 'PrototypeGodot');
  fs.mkdirSync(profil, {recursive: true});
  const reglages = {version: 1, volume: 75, reduced_motion: false, quality: 'detail', camera: 'action', stadium: 'evening', match_highlights: 'integral'};
  fs.writeFileSync(path.join(profil, 'interface.json'), JSON.stringify(reglages));
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil,
    CD_MATCH_2D_SEUL: sortie, CD_MATCH_2D_MONDE: monde, CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_GODOT_SEED: '3'};
  // Le jeu tel qu'il est livré : aucune variable ne rallume la 3D ni n'impose un niveau.
  for (const name of ['CD_MATCH_3D', 'CD_MATCH_TEMPS_FORTS', 'CD_MATCH_TEMPS_FORTS_NIVEAU', 'CD_MATCH_SORTIE', 'CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_VARIANTE_VISUELLE']) delete env[name];
  const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-2d-seul.gd')],
    {env, encoding: 'utf8', windowsHide: true, timeout: 600000});
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.split(/\r?\n/).filter(l => /MATCH_2D|ECHEC|SCRIPT ERROR|Parse Error|ERROR:/.test(l)).join('\n'));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/, output.slice(-3000));
  assert.match(output, /MATCH_2D fin : \d+ contrôles, 0 échec/, output.slice(-3000));
  assert.equal(result.status, 0, output.slice(-3000));
  const apres = JSON.parse(fs.readFileSync(path.join(profil, 'interface.json'), 'utf8'));
  for (const cle of ['match_highlights', 'camera', 'quality', 'stadium']) assert.equal(apres[cle], reglages[cle], 'réglage enregistré conservé : ' + cle);
  echec = false;
} finally { fs.rmSync(directory, {recursive: true, force: true}); }
process.exit(echec ? 1 : 0);
