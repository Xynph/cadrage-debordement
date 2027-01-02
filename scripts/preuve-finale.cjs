'use strict';
// Preuve (branche de captures) : une vraie saison Monde simulée jusqu'à la finale du club, puis la finale jouée dans le vrai jeu,
// gagnée d'un côté, perdue de l'autre. La saison simulée aide notre équipe ; la finale, elle,
// est jouée sans aucune aide, avec des tirages différents jusqu'à en avoir gagné une et perdu une.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const sortie = path.resolve(process.env.CD_MOMENTS_CAPTURES); fs.mkdirSync(sortie, { recursive: true });
const note = (...x) => { console.log('PREUVE', ...x); fs.appendFileSync(path.join(sortie, 'preuve.txt'), x.join(' ') + '\n'); };

function jusquALaFinale(seed, club) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed });
  const run = s => jeu.bridge.vm.run(s, 600000), json = s => JSON.parse(run(`JSON.stringify(${s})`));
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
  // Coup de pouce pendant la saison simulée seulement (jamais dans la finale jouée) : nos joueurs y sont meilleurs de 14 points.
  run("{const o=pilotageSkillMod;pilotageSkillMod=function(p,k){return o(p,k)+(S.clubs[S.club].players.includes(p)?14:0);};}''");
  const t = Date.now();
  for (let k = 0; k < 80; k++) {
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') break;
    const f = json("(CDWorldCareer.userFixture(S)||null)");
    if (f && f.phase === 'final') { note('graine', seed, 'club', club, 'finale', f.competitionId, f.date, 'en', Math.round((Date.now() - t) / 1000), 's'); const etat = jeu.bridge.vm.etat(); jeu.fermer(); return { etat: JSON.stringify(etat), f }; }
    model = model.next ? M.jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
  }
  note('graine', seed, 'club', club, 'éliminé', json("S.history.filter(r=>r.pair.includes(S.club)&&r.phase!=='league').map(r=>[r.competitionId,r.phase,r.pair,r.score])").map(String).join(' / '));
  jeu.fermer(); return null;
}

let r = null;
for (const [seed, club] of [[7, 29], [4242, 29], [12345, 102], [99, 29]]) { r = jusquALaFinale(seed, club); if (r) break; }
if (!r) { note('FAIL aucune finale'); process.exit(1); }
let echec = false;
const vus = new Set();
for (let k = 1; k <= 9 && vus.size < 2; k++) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-preuve-')), essai = path.join(sortie, 'essai' + k);
  const jeu = M.ouvrir({ dataDir: profil, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' });
  const etat = JSON.parse(r.etat);
  if (k === 1) note('état', Object.keys(etat).join(','));
  if (Number.isFinite(etat.seed)) etat.seed = (etat.seed + k * 7919) >>> 0;
  jeu.bridge.vm.reprendre(etat);
  jeu.bridge.vm.run("CDWorldCareer.enableDaily(S);''");
  jeu.regler(jeu.call('snapshot'));
  jeu.call('save'); jeu.fermer();
  const g = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'preuve-finale.gd')], {
    env: { ...process.env, CD_PREUVE: essai, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_HARNAIS_ACCUEIL_GABI: '0' }, encoding: 'utf8', timeout: 1500000, maxBuffer: 1 << 27 });
  const j = (g.stdout || '') + (g.stderr || '');
  const sens = /scène moment titre/.test(j) ? 'gagnee' : /scène moment finale_perdue/.test(j) ? 'perdue' : 'inconnu';
  for (const l of j.split('\n').filter(l => /^ORDRE|FAIL|SCRIPT ERROR/.test(l))) note('essai', k, sens, l);
  if (!/ORDRE FIN/.test(j)) console.log(j.slice(-3000));
  for (const f of fs.readdirSync(sortie).filter(f => f.startsWith('essai' + k + '-'))) {
    if (vus.has(sens)) fs.rmSync(path.join(sortie, f)); else fs.renameSync(path.join(sortie, f), path.join(sortie, f.replace('essai' + k, 'finale-' + sens)));
  }
  if (/ORDRE FIN/.test(j) && sens !== 'inconnu') vus.add(sens);
  fs.rmSync(profil, { recursive: true, force: true });
}
if (vus.size < 2) echec = true;
process.exitCode = echec ? 1 : 0;
