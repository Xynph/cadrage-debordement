'use strict';
// « Personne de disponible au poste » (alerte-postes.cjs, décision de Léo du 30/12/2026) : l'arrêt de « Continuer » ne revient
// que si la liste des postes sans personne change, puis la veille du match. Carrière Monde pour la mémoire, règle pure pour le texte.
const test = require('node:test');
const assert = require('node:assert/strict');
const C = require('../native/engine/continuer.cjs');
const A = require('../native/engine/alerte-postes.cjs');
const { context } = require('./monde-harness.cjs');

const h = context(827381, { club: 102 }).toMatch();
test.after(() => h.close());

// Suite de matins : [date, date du match, postes manquants] ; rend les jours où l'alerte part, et la mémoire finale.
const jouer = (matins, ancien = false) => JSON.parse(h.run(`(()=>{
 const orig=nativeSystems.domain,out=[],etat={...S,live:null,phase:'league',worldMode:{...S.worldMode,day:1}};delete etat.alertePostes;delete etat.preseason;
 const zero=Date.parse(CDWorldCareer.calendarToday({...etat,round:0,worldMode:{...etat.worldMode,day:0}}));let m=null;const alerte=orig.call(nativeSystems,'alertePostes');
 nativeSystems.domain=n=>n==='espoirsMatch'?{shortage:()=>m&&m[2].length?{fixtureId:'f-'+m[1],date:m[1],slots:m[2].map((l,i)=>({slot:i,number:1,label:l})),youth:1}:null}:orig.call(nativeSystems,n);
 globalThis.nativeAncienAlertePostes=${ancien};
 try{for(m of ${JSON.stringify(matins)}){const n=Math.round((Date.parse(m[0])-zero)/864e5);etat.round=Math.floor(n/7);etat.worldMode.day=n%7;alerte.jour(etat);if(etat.alertePostes)alerte.validate(etat);out.push(alerte.lire(etat)?.date===m[0]);}}
 finally{nativeSystems.domain=orig;delete globalThis.nativeAncienAlertePostes;}
 return JSON.stringify({out,memoire:etat.alertePostes??null})})()`));
const semaine = (lundi, postes) => [0, 1, 2, 3, 4, 5].map(k => {
  const jour = n => new Date(Date.parse(lundi) + n * 864e5).toISOString().slice(0, 10);
  return [jour(k), jour(5), postes];
});

test('même poste vide quatre semaines : une alerte, puis seulement les veilles', () => {
  const matins = ['2026-11-02', '2026-11-09', '2026-11-16', '2026-11-23'].flatMap(l => semaine(l, ['Pilier droit']));
  const { out, memoire } = jouer(matins);
  assert.deepEqual(out.flatMap((x, i) => x ? [i] : []), [0, 4, 10, 16, 22]);
  assert.deepEqual([memoire.c, memoire.v], [1, 4]);
});

test('la liste change : nouvelle alerte ; poste couvert puis vide : annoncé de nouveau', () => {
  const s = semaine('2026-11-02', ['Pilier droit']);
  s[2] = [s[2][0], s[2][1], ['Pilier droit', 'Talonneur']]; s[3] = [s[3][0], s[3][1], ['Talonneur', 'Pilier droit']];
  assert.deepEqual(jouer(s).out, [true, false, true, false, true, false], 'l’ordre des postes ne compte pas ; mercredi en compte un de plus');
  const t = semaine('2026-11-02', ['Pilier droit']); t[1] = [t[1][0], t[1][1], []];
  assert.deepEqual(jouer(t).out, [true, false, true, false, true, false]);
});

test('match lointain : rien avant la dernière semaine', () => {
  assert.deepEqual(jouer([['2026-11-02', '2026-11-14', ['Ailier']], ['2026-11-07', '2026-11-14', ['Ailier']]]).out, [false, true]);
});

test('ligne de journal d’avant : rien n’est écrit', () => assert.equal(jouer(semaine('2026-11-02', ['Ailier']), true).memoire, null));

test('la vraie carrière avance de la même façon avec et sans la mémoire', () => {
  const base = h.checkpoint();
  const avancer = ancien => {
    h.restore(base);
    return JSON.parse(h.run(`(()=>{globalThis.nativeAncienAlertePostes=${ancien};const d=nativeSystems.domain('alertePostes');
      for(let k=0;k<3;k++)d.jour(S);delete globalThis.nativeAncienAlertePostes;const {alertePostes,...reste}=S;return JSON.stringify(reste)})()`));
  };
  assert.deepEqual(avancer(false), avancer(true));
  h.restore(base);
});

const base = { matchReady: false, canAdvance: true, ended: false, live: false, meeting: null, press: false, pressIds: [], sceneActive: null, sceneIds: [],
  serial: 3, inbox: [], national: [], nationalTitles: {}, fixtures: 'f', starters: ['t1'], injured: [], names: {}, tired: [], squad: 't1', window: null, preseason: false,
  round: 5, season: 1, leagueId: 'champ', phases: {}, longInjured: [], injuryWeeks: {}, missions: [], next: { date: '2026-11-07', opponent: 'Rivaux' } };
const signal = (today, avis) => ({ ...base, today, court: { date: '2026-11-07', fixtureId: 'f1', youth: 1, slots: [{ slot: 15, label: 'Talonneur', number: 2 }], ...(avis ? { avis } : {}) } });
const alerte = (avant, apres) => C.arrets(avant, apres, {}, null);
const dit = r => [r.stop, ...(r.queue || [])].filter(Boolean).flatMap(x => [x, ...(x.items || [])]).find(x => x.type === 'effectif_court')?.detail ?? null;

test('« Continuer » suit la mémoire de la carrière', () => {
  assert.equal(A.factory().JOURS_AVANT, require('../native/engine/continuer-arrets.json').types.effectif_court.joursAvant);
  assert.ok(dit(alerte(signal('2026-11-02'), signal('2026-11-03', { date: '2026-11-03', c: 1, v: 0 }))), 'liste nouvelle : arrêt');
  assert.equal(dit(alerte({ ...signal('2026-11-01'), court: null }, signal('2026-11-02', { date: '2026-10-26', c: 1, v: 1 }))), null, 'nouveau match, même liste : rien');
  assert.match(dit(alerte(signal('2026-11-05'), signal('2026-11-06', { date: '2026-11-06', c: 1, v: 1 }))), /demain|veille|ce soir|à un jour|coup d’envoi/iu);
});

test('huit tournures par moment, toutes différentes, sans trou ni accord faux', () => {
  for (const veille of [false, true]) for (const places of [1, 2]) for (const jeunes of [0, 2]) {
    const vus = Array.from({ length: 16 }, (_, rang) => A.texte({ match: 'le match contre Rivaux du 07/11', liste: places > 1 ? '2 places de talonneur' : 'la place de talonneur (n°2)', places, jeunes, veille, rang }));
    assert.equal(new Set(vus.slice(0, 8)).size, 8);
    for (let k = 1; k < vus.length; k++) assert.notEqual(vus[k], vus[k - 1]);
    for (const x of vus) { assert.doesNotMatch(x, /[{}]|undefined|\.\.|  /u, x); assert.match(x, /[.]$/u); }
  }
});
