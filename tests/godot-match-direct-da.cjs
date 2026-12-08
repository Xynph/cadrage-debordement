'use strict';
process.env.CD_MATCH_3D = '1'; // Cette suite couvre aussi le match 3D, coupé dans le jeu (native/godot/match_3d.gd).
// Écran 13 « Match en direct » (charte finale du 20/11/2026) dans le vrai jeu, avec le vrai moteur : bandeau du
// score en haut à gauche (panneau 90 % rayon 18, couleur des clubs sur l'écusson seul, score 40 px), commandes
// en pilule à droite, journal de deux lignes, bannière d'essai à la couleur du club qui marque, menu du match
// par Échap ; tout ce qui a l'air cliquable ouvre quelque chose, aucune fenêtre hors exceptions, un seul aplat doré.
// Carrière Monde préparée ici ; ignoré sans SDK.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {spawn} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-direct-da : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {createBridge} = require('../native/engine/worker.cjs'), {settleClubMeetings} = require('./helpers/club-meetings.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-direct-da-'));
{
  // Carrière Monde arrêtée le jour du match (même préparation que godot-match-grands-moments.cjs).
  const dataDir = fs.mkdtempSync(path.join(directory, 'carriere-'));
  const bridge = createBridge({dataDir, seed: 7, now: 1700000000000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true});
  let id = 0; const call = (command, payload = {}) => { const r = bridge.handle({id: ++id, command, payload}); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  let model = call('new_career', {mode: 'world-champ', club: 0});
  for (let day = 0; day < 120; day++) { model = settleClubMeetings(model, call); if (model.meta.calendarCadence?.matchReady) break; model = call('advance_day', {fromDate: model.meta.calendarToday}); }
  model = settleClubMeetings(model, call); model = call('auto_lineup'); if (!model.selection?.valid) call('promote_cover', {confirmed: true});
  fs.writeFileSync(path.join(directory, 'monde.json'), call('export').meta.exportText);
  bridge.close?.(); fs.rmSync(dataDir, {recursive: true, force: true});
}
const graine = String(process.env.CD_MATCH_DIRECT_DA_GRAINE || '3').trim();
assert.match(graine, /^\d+$/, 'CD_MATCH_DIRECT_DA_GRAINE : un entier');
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_MATCH_DIRECT_DA_ARTIFACTS: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '4', CD_MATCH_TEMPS_FORTS_NIVEAU: 'cles', CD_GODOT_SEED: graine};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
// CD_MATCH_DIRECT_DA_GRAINE=<n> : autre graine du jeu (3 par défaut), pour éprouver le test sur d'autres matchs.
// CD_MATCH_DIRECT_DA_CAPTURES=<dossier> : jeu rendu (pas --headless ; à lancer sur le bureau caché de godot-slot.ps1),
// captures du direct (1920 et 1280) et de chaque petite fenêtre copiées dans ce dossier.
const captures = process.env.CD_MATCH_DIRECT_DA_CAPTURES || '';
(async () => {
// Sortie écrite au fil de l'eau, délai interne de 240 s (sous la coupure de 300 s de la CI) : un blocage laisse une trace.
const result = await new Promise(resolve => {
  const child = spawn(godot, [...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-direct-da.gd')],
    {env, windowsHide: true});
  let out = '', timedOut = false;
  const collect = stream => { stream.setEncoding('utf8'); stream.on('data', d => { out += d; process.stdout.write(d); }); };
  collect(child.stdout); collect(child.stderr);
  const timer = setTimeout(() => { timedOut = true; child.kill('SIGKILL'); }, 240000);
  child.on('error', error => { clearTimeout(timer); resolve({error, output: out}); });
  child.on('close', status => { clearTimeout(timer); resolve({status, timedOut, output: out}); });
});
const output = result.output;
if (captures) {
  fs.mkdirSync(captures, {recursive: true});
  for (const name of fs.readdirSync(directory).filter(n => n.endsWith('.png'))) fs.copyFileSync(path.join(directory, name), path.join(captures, name));
}
fs.rmSync(directory, {recursive: true, force: true});
if (result.error) throw result.error;
assert.equal(result.timedOut, false, 'Godot interrompu après 240 s (blocage)');
assert.equal(result.status, 0, output);
assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
assert.match(output, /MATCH_DIRECT_DA \d+ controles, 0 echec/);
})().catch(error => { console.error(error); process.exit(1); });
