'use strict';
// Preuve (branche de captures) : une vraie saison Monde simulée jusqu'à la finale du club, puis la finale jouée dans le vrai jeu,
// gagnée d'un côté, perdue de l'autre. Seul réglage : le niveau de l'effectif (relevé pour la saison ; abaissé le jour de la finale à perdre).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const sortie = path.resolve(process.env.CD_MOMENTS_CAPTURES); fs.mkdirSync(sortie, { recursive: true });
const note = (...x) => { console.log('PREUVE', ...x); fs.appendFileSync(path.join(sortie, 'preuve.txt'), x.join(' ') + '\n'); };

function jusquALaFinale(seed, club) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed });
  const run = s => jeu.bridge.vm.run(s, 600000), json = s => JSON.parse(run(`JSON.stringify(${s})`));
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
  const forcer = () => run("club().players.forEach(p=>{if(!p.__f){p.rating=Math.min(94,p.rating+14);p.dev.potential=Math.max(p.dev.potential,p.rating);if(Number.isFinite(p.potential))p.potential=Math.max(p.potential,p.rating);}});''");
  forcer();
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
for (const sens of ['gagnee', 'perdue']) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-preuve-'));
  const jeu = M.ouvrir({ dataDir: profil, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' });
  jeu.bridge.vm.reprendre(JSON.parse(r.etat));
  if (sens === 'perdue') jeu.bridge.vm.run("club().players.forEach(p=>{p.rating=Math.max(30,p.rating-45)});''");
  jeu.bridge.vm.run("CDWorldCareer.enableDaily(S);''");
  jeu.regler(jeu.call('snapshot'));
  jeu.call('save'); jeu.fermer();
  const g = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1280x720', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'preuve-finale.gd')], {
    env: { ...process.env, CD_PREUVE: path.join(sortie, 'finale-' + sens), CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_HARNAIS_ACCUEIL_GABI: '0' }, encoding: 'utf8', timeout: 1500000, maxBuffer: 1 << 27 });
  const j = (g.stdout || '') + (g.stderr || '');
  for (const l of j.split('\n').filter(l => /^ORDRE|FAIL|SCRIPT ERROR/.test(l))) note(sens, l);
  if (!/ORDRE FIN/.test(j)) { echec = true; console.log(j.slice(-5000)); }
  fs.rmSync(profil, { recursive: true, force: true });
}
process.exitCode = echec ? 1 : 0;
