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
// recouvre pas ; CD_SYNCHRO_SEULEMENT=<mode> n'en joue qu'une) : le match entier (graine 3 : pauses, arrêt-décision attendu à la 5e minute) ; la première période de la
// graine MI_TEMPS (choix de première ligne au tick de la mi-temps, 6 faits encore à jouer après lui : jamais de
// blocage). Graine 123 jusqu’au 08/12/2026 : depuis que les notes peu utilisées comptent dans le match (#1718), elle
// ne donne plus aucun arrêt à la mi-temps. Graine 175 jusqu’au 17/12/2026 : son arrêt de la 39′ n’atteignait la mi-temps
// que parce que le 2D retenait des faits pour un temps fort qui ne venait jamais (chrono bloqué sur « :59 ») ; il s’ouvre
// maintenant à la 39′. Graine 6 : carton à 40+2′, donc bien au tick de la mi-temps, 6 faits après lui.
// 25/12/2026 : les matchs plus réalistes (#2061) déplacent ce carton hors de la mi-temps ; ces deux passes rejouent ce match avec
// les réglages d’alors (helpers/ancien-realisme.cjs), la première joue le match d’aujourd’hui.
const MI_TEMPS = '6';
// Passes indépendantes (un jeu et un profil chacune), deux à la fois depuis le 25/12/2026.
(async () => {
const sorties = await deuxALaFois([['', '3'], ['mi-temps', MI_TEMPS], ['derniere-action', MI_TEMPS]].filter(([mode]) => !process.env.CD_SYNCHRO_SEULEMENT || process.env.CD_SYNCHRO_SEULEMENT === mode), async ([mode, graine]) => {
  const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu-' + (mode || 'match'), 'PrototypeGodot'),
    CD_MATCH_SYNCHRO_ARTIFACTS: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'eclair', CD_MATCH_TEMPS_FORTS_VITESSE: '4', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: graine, CD_SYNCHRO_MODE: mode};
  for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE']) delete env[name];
  if (mode) { delete env.CD_SYNCHRO_CAPTURES; env.NODE_OPTIONS = require('./helpers/ancien-realisme.cjs').options(process.env); }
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
