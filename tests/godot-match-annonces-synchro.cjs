'use strict';
// Écran 2D du match : score, phrase, listes, classement en direct, journal et petite fenêtre changent ENSEMBLE, quand le
// terrain arrive au fait ; en pause (vraie touche Espace), rien n'est annoncé en avance. Vrai jeu, vrai moteur, niveau
// « commentaire seul » (chaque fait passe par le terrain 2D) ; le terrain est avancé fait par fait par la suite, sans
// dépendre du temps. Puis la fin confiée à l'adjoint : rien ne reste en arrière. Carrière Monde ; ignoré sans SDK.
// CD_SYNCHRO_CAPTURES=<dossier> : vraie fenêtre 2560 × 1440, captures avant et après l'arrivée du terrain à l'essai.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const {lancer, deuxALaFois} = require('./helpers/deux-a-la-fois.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-annonces-synchro : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-synchro-'));
{
  // Carrière Monde arrêtée le jour du match (même préparation que godot-match-fil-apres-temps-fort.cjs).
  require('./helpers/carrieres-godot.cjs').copier('direct', 'monde.json', path.join(directory, 'monde.json'));
}
const captures = process.env.CD_SYNCHRO_CAPTURES || '';
if (captures) fs.mkdirSync(captures, {recursive: true});
// Trois passes (la 3e, « derniere-action », même graine : arrêt-décision sur la toute dernière action de la période, la causerie ne le
// recouvre pas ; CD_SYNCHRO_SEULEMENT=<mode> n'en joue qu'une) : le match entier, avec un carton posé à la 6e
// minute (pauses, arrêt-décision attendu par le terrain), puis deux fois la première période avec un carton posé à la 40e (choix de
// première ligne au tick de la mi-temps, des faits encore à jouer après lui : jamais de blocage) ; helpers/carton-pose.cjs. Avant le
// 27/12/2026, la graine qui donnait ces cartons était cherchée, et perdue à chaque changement voulu du match (123, 175, 6, puis
// d'anciens réglages).
const { graine } = require('./helpers/graines.cjs');
// Passes indépendantes (un jeu et un profil chacune), deux à la fois depuis le 25/12/2026.
(async () => {
const sorties = await deuxALaFois([['', 6], ['mi-temps', 40], ['derniere-action', 40]].filter(([mode]) => !process.env.CD_SYNCHRO_SEULEMENT || process.env.CD_SYNCHRO_SEULEMENT === mode), async ([mode, minute]) => {
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu-' + (mode || 'match'), 'PrototypeGodot'),
    CD_MATCH_SYNCHRO_ARTIFACTS: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '4', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: String(graine(mode ? 6 : 3)), CD_SYNCHRO_MODE: mode,
    ...require('./helpers/carton-pose.cjs').environnement(process.env, minute)};
  for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
  if (mode) delete env.CD_SYNCHRO_CAPTURES;
  const affichage = captures && !mode ? ['--rendering-method', 'gl_compatibility', '--resolution', '2560x1440'] : ['--headless'];
  const result = await lancer(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-annonces-synchro.gd')],
    {env, timeout: 600000});
  const output = result.output; console.log(output);
  return {mode, result, output};
});
fs.rmSync(directory, {recursive: true, force: true});
for (const {mode, result, output} of sorties) {
  if (result.error) throw result.error;
  assert.equal(result.status, 0, (mode || 'match') + ' : ' + output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  assert.match(output, /MATCH_SYNCHRO \d+ controles, 0 echec/);
}
})().catch(e => { console.error(e); process.exitCode = 1; });
