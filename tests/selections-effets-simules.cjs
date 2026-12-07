'use strict';
// Effets des matchs de sélection simulés (lot F2, décision de Léo du 07/12/2026, Q5 = A) : toute rencontre internationale
// est simulée (sans moteur de match, y compris celle de la sélection dirigée) ; fatigue et blessures des joueurs de club
// alignés passent par le mécanisme commun (effets-simules.cjs) et restent au club (joueurs de S.clubs).
// Carrière Monde world-champ, sélectionneur seul (ENG), graine 4242, départ le 13/07/2026.
//  a. ordre de grandeur de F1 : blessures pour 100 joueurs de club alignés et condition perdue pour 80 minutes, à ±15 % de
//     la référence du moteur complet (4,26 et −32,1), sur toutes les rencontres internationales jusqu'à SAISON_FIN ;
//  b. coupure brutale puis reprise : journal (lignes marquées `effetsSelections`) rejoué à l'identique ;
//  c. lignes sans marque (journal d'avant ce lot) : aucun effet de sélection, carrière identique à celle de main
//     (mêmes commandes jouées avec l'ancien comportement) ;
//  d. chaque camp d'une rencontre compté une seule fois (match de la sélection dirigée compris, rejoué ou non) ;
//  e. un joueur blessé n'est jamais aligné tant qu'il est blessé ; un blessé en sélection manque la rencontre suivante ;
//  f. aucun Math.random, flux de hasard (graine du journal) inchangé par les effets.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');

const REFERENCE = { blessures100: 4.26, condition80: 32.1 }, TOLERANCE = .15;
const SAISON_FIN = process.env.CD_F2_FIN || '2027-03-31';
let racine;
after(() => { if (racine && !process.env.CD_F2_GARDER) fs.rmSync(racine, { recursive: true, force: true }); });

// Relevé en lecture seule (crochet __mesureSelection d'international-native.cjs), par camp. Un même camp peut être revu
// quand le moteur reprend une journée de « Continuer » depuis son début (carrière rétablie) : il repart alors du même état
// (avant identique) et remplace le premier relevé ; une seconde application réelle partirait de l'état d'après la première.
const RELEVE = `globalThis.__F2={camps:{},doubles:0,figurants:0};
 globalThis.__mesureSelection=(g,joueurs,avant)=>{const R=__F2,pre=R.camps[g.cle];
  const c={n:(pre?.n||0)+1,avant:avant.map(a=>a.join('/')).join(','),apres:joueurs.map(({p})=>p.condition+'/'+(Number(p.injury)||0)).join(','),
   app:0,min:0,cond:0,inj:0,alignesBlesses:0,blesses:[],figurants:g.joueurs.length-joueurs.length};
  if(pre&&c.avant!==pre.avant)R.doubles++;
  joueurs.forEach(({p,minutes},i)=>{c.app++;c.min+=minutes;c.cond+=avant[i][0]-p.condition;if(avant[i][1]>0)c.alignesBlesses++;
   if((Number(p.injury)||0)>0&&avant[i][1]===0){c.inj++;c.blesses.push([g.cle,p.id,p.injury]);}});
  R.camps[g.cle]=c;};`;
const releve = jeu => {
  const R = JSON.parse(jeu.bridge.vm.run('JSON.stringify(globalThis.__F2)')), camps = Object.values(R.camps), somme = k => camps.reduce((a, c) => a + c[k], 0);
  return { camps: R.camps, doubles: R.doubles, app: somme('app'), min: somme('min'), cond: somme('cond'), inj: somme('inj'), figurants: somme('figurants'),
    alignesBlesses: somme('alignesBlesses'), blesses: camps.flatMap(c => c.blesses) };
};

// Avance comme le manager : match de la sélection joué (feuille confiée au staff), sinon « Continuer ».
function avancer(jeu, model, jusque, rejouer = false, jourParJour = false) {
  for (let n = 0; n < 800 && model.meta.calendarToday < jusque; n++) {
    const cur = model.international?.currentManagedFixture;
    if (cur && cur.result === null) {
      if (model.international.feuille?.mode !== 'vides') model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
      model = jeu.call('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id });
      // (d) Le même match redemandé : déjà joué, aucun effet de plus.
      if (rejouer) jeu.brut('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id });
      continue;
    }
    const r = jourParJour ? jeu.brut('advance_day', { fromDate: model.meta.calendarToday })
      : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday, stops: { messages: 'aucun', ignorer: E.ignorer } });
    assert.equal(r.ok, true, model.meta.calendarToday + ' : ' + r.error);
    model = jeu.regler(r.model);
  }
  return model;
}

test('(a)(d)(e)(f) sélections simulées : fatigue et blessures des joueurs de club, ordre de grandeur de F1', { timeout: 3600000 }, () => {
  // (f) Aucun Math.random dans le mécanisme ni dans son appel.
  const source = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'international-native.cjs'), 'utf8');
  const f2 = source.slice(source.indexOf('const rencontresJouees'), source.indexOf('function append('));
  assert.ok(f2.includes('CDEffetsSimules.appliquer') && !/Math\.random\s*\(|roll\(/.test(f2), 'F2 : tirages par empreinte seulement');
  assert.ok(!/Math\.random\s*\(|roll\(/.test(fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'effets-simules.cjs'), 'utf8')), 'effets-simules.cjs sans Math.random');

  const jeu = M.ouvrir({ seed: 4242, testVm: true, simulation: true });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
    assert.equal(model.meta.calendarToday, '2026-07-13');
    jeu.bridge.vm.run(RELEVE);
    // (f) Le match de la sélection dirigée ne prend aucun tirage au flux de la carrière.
    model = avancer(jeu, model, '2026-07-18');
    const cur = model.international.currentManagedFixture;
    assert.equal(cur?.result, null, 'match d’ENG du 18/07 à jouer');
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    const graine = jeu.bridge.vm.seed(), avant = releve(jeu).app;
    model = jeu.call('national_play_match', { fromDate: '2026-07-18', fixtureId: cur.id });
    assert.ok(releve(jeu).app > avant, 'joueurs de club du match d’ENG fatigués');
    assert.equal(jeu.bridge.vm.seed(), graine, '(f) graine inchangée par le match et ses effets');

    model = avancer(jeu, model, SAISON_FIN, true);
    const R = releve(jeu);
    const t = { blessures100: 100 * R.inj / R.app, condition80: 80 * R.cond / R.min };
    console.log('# sélections jusqu’au ' + model.meta.calendarToday + ' : ' + Object.keys(R.camps).length + ' camps, ' + R.app + ' joueurs de club alignés, ' +
      R.figurants + ' renforts du vivier, ' + R.inj + ' blessés ; ' + JSON.stringify(t));
    assert.ok(R.app > 2000, 'échantillon suffisant');
    for (const k of Object.keys(REFERENCE)) {
      const ecart = t[k] / REFERENCE[k] - 1;
      assert.ok(Math.abs(ecart) <= TOLERANCE, '(a) ' + k + ' : ' + t[k].toFixed(2) + ' pour une référence de ' + REFERENCE[k] + ' (' + (100 * ecart).toFixed(1) + ' %)');
    }
    // Les blessés sont des joueurs de club de la carrière, toujours dans S.clubs.
    const club = new Set(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubs.flatMap(c=>c.players.map(p=>p.id)))')));
    assert.ok(R.blesses.length && R.blesses.filter(([, id]) => club.has(id)).length >= R.blesses.length * .8, 'blessures de sélection gardées au club');

    // (d) Chaque camp de chaque rencontre jouée compté une seule fois, celui de la sélection dirigée compris.
    const national = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national.career)'));
    assert.equal(R.doubles, 0, '(d) aucun camp appliqué deux fois');
    for (const row of national.appearances) assert.ok(R.camps['selection|' + national.seed + '|' + row.fixtureId + '|' + row.nation], '(d) camp ' + row.fixtureId + '/' + row.nation);
    assert.ok(national.appearances.some(row => row.nation === 'ENG'), 'matchs d’ENG joués');

    // (e) Personne n'est aligné blessé ; un blessé en sélection de plus d'une semaine manque la rencontre suivante de sa nation.
    assert.equal(R.alignesBlesses, 0, '(e) aucun joueur aligné blessé');
    const rangs = national.appearances.slice().sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0);
    let verifies = 0;
    for (const [cle, id, semaines] of R.blesses) {
      const [, , fixtureId, nation] = cle.split('|');
      const ici = rangs.find(row => row.fixtureId === fixtureId && row.nation === nation);
      const suivante = ici && rangs.find(row => row.nation === nation && row.date > ici.date);
      if (!suivante || semaines < 2 || Date.parse(suivante.date) - Date.parse(ici.date) > 7 * 86400000) continue;
      assert.ok(!suivante.playedIds.includes(id), '(e) ' + id + ' blessé ' + semaines + ' semaines le ' + ici.date + ', aligné le ' + suivante.date);
      verifies++;
    }
    assert.ok(verifies > 0, '(e) au moins un blessé de sélection avec une rencontre la semaine suivante');
  } finally { jeu.fermer(); }
});

// Partie journalisée du 13/07 au 29/07 (sélectionneur seul d'ENG), coupée avant sa prochaine sauvegarde complète. `ancien` :
// jouée avec l'ancien comportement (drapeau de rejeu posé pour toute la partie), comme main l'aurait écrite.
function partieCoupee(dir, ancien) {
  const jeu = E.ouvrir(path.join(dir, 'partie'), { savePolicy: 'mois', deferredCommits: false });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
    jeu.bridge.vm.run(RELEVE);
    // Drapeau reposé avant chaque commande, jour par jour (« Continuer » rejoue ses journées en interne et le retire).
    if (ancien) {
      const handle = jeu.bridge.handle;
      jeu.bridge.handle = function () { jeu.bridge.vm.run('globalThis.nativeAncienEffetsSelections=true'); return handle.apply(this, arguments); };
    }
    model = avancer(jeu, model, '2026-07-29', false, ancien);
    const out = { releve: releve(jeu), empreinte: E.empreinte(jeu), apparitions: jeu.bridge.vm.run('S.national.career.appearances.length'), coupe: path.join(dir, 'coupe') };
    E.couper(path.join(dir, 'partie'), out.coupe);
    out.lignes = E.lignes(out.coupe);
    const base = JSON.parse(fs.readFileSync(path.join(E.profil(out.coupe), 'donnees.json'), 'utf8'));
    const etat = (o => { for (const x of [o, o?.values, o?.store]) if (typeof x?.['bdt-v1'] === 'string') return JSON.parse(x['bdt-v1']); return null; })(base);
    assert.ok(etat?.national, 'carrière de la sauvegarde complète lue');
    assert.ok(etat.national.career.appearances.length + 20 <= out.apparitions, 'rencontres de sélection jouées par les lignes du journal (' +
      etat.national.career.appearances.length + ' dans la sauvegarde, ' + out.apparitions + ' à la coupure)');
    return out;
  } finally { jeu.bridge.close(); }
}
const reprendre = dir => { const jeu = E.ouvrir(dir); try { const n = jeu.call('snapshot').meta.autosave.notice; return { n, e: E.empreinte(jeu) }; } finally { jeu.bridge.close(); } };

test('(b)(c) coupure brutale, reprise identique ; lignes sans marque = comportement de main', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-f2-selections-'));
  // (b) Partie de cette version : lignes marquées, reprise identique à la partie continue.
  const neuve = partieCoupee(path.join(racine, 'neuve'), false);
  assert.ok(neuve.releve.app > 100 && Object.keys(neuve.releve.camps).length >= 10, 'rencontres de sélection jouées avant la coupure');
  assert.ok(neuve.lignes.length > 5 && neuve.lignes.slice(1).every(l => l.effetsSelections === true), 'lignes marquées effetsSelections');
  const b = reprendre(neuve.coupe);
  assert.deepEqual([b.n?.replayed, b.n?.alert], [neuve.lignes.length - 1, false], b.n?.text);
  assert.deepEqual(b.e, neuve.empreinte, '(b) reprise identique à la partie continue');

  // (c) Partie jouée comme main (aucun effet de sélection), journal sans la marque (lignes de main) : reprise identique.
  const main = partieCoupee(path.join(racine, 'main'), true);
  assert.equal(main.releve.app, 0, 'ancien comportement : aucun effet de sélection');
  assert.notEqual(main.empreinte.sha, neuve.empreinte.sha, 'les effets de sélection changent la carrière');
  fs.writeFileSync(path.join(E.profil(main.coupe), 'journal-actions.jsonl'), main.lignes.map(l => { const { effetsSelections, ...reste } = l; return JSON.stringify(reste) + '\n'; }).join(''));
  const c = reprendre(main.coupe);
  assert.deepEqual([c.n?.replayed, c.n?.alert], [main.lignes.length - 1, false], c.n?.text);
  assert.deepEqual(c.e, main.empreinte, '(c) lignes sans marque : carrière identique à l’ancien comportement');
});
