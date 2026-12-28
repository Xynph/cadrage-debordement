'use strict';
// Manager qui délègue et quota de formation (audit du 28/12/2026, marque de journal quotaStaff) :
//   1. le directeur sportif garde de quoi tenir chaque poste et le quota, sans passer le plafond de la ligue ;
//   2. une lettre prévient dès que la moyenne passe sous l'exigé, avant tout retrait ;
//   3. le conseil ne laisse pas les victoires racheter un retrait de points ;
//   4. une ligne de journal sans la marque garde les règles d'avant.
const assert = require('node:assert/strict');
const test = require('node:test');
const P = require('../native/engine/prolongations-staff.cjs');
const { context } = require('./monde-harness.cjs');

// Effectif sous contrat la saison prochaine : un seul ouvreur manquant, deux formés en France de moins que voulu.
const candidat = (id, fam, estime, demande, forme = false) => ({ id, fam, estime, potentiel: estime, age: 29, demande, prime: 0, profondeur: 3, forme });
const COMPLETS = [...P.POSTES_MINIMUM];
const plan = (liste, extra) => P.planifier(liste, { base: 80, engage: 1000, limite: 1000, plafond: 5000, tresorerie: 1e6, restants: 30, cible: 40, consigne: 'equilibre', ...extra });
const gardes = out => out.filter(d => d.decision === 'prolonge').map(d => d.id).sort();

test('Effectif complet : le moins cher du poste manquant reste, même au-delà de la limite du club', () => {
  const postes = COMPLETS.slice(); postes[5] = 0;
  const liste = [candidat('cher', 5, 70, 900), candidat('moyen', 5, 60, 300), candidat('petit', 5, 50, 100), candidat('centre', 7, 70, 50)];
  assert.deepEqual(gardes(plan(liste, { postes: null })), [], 'sans la règle, tout le monde part (masse à la limite)');
  const out = plan(liste, { postes, formes: null });
  assert.deepEqual(gardes(out), ['moyen', 'petit'], 'deux ouvreurs, les moins chers ; pas le centre, son poste est complet');
  assert.ok(out.filter(d => d.decision === 'prolonge').every(d => d.raison === 'profondeur'));
});

test('Effectif complet : au-dessus du plancher, la limite du club tient', () => {
  const postes = COMPLETS.slice(); postes[0] = P.POSTES_PLANCHER[0];
  const liste = [candidat('pilier', 0, 60, 100)];
  assert.deepEqual(gardes(plan(liste, { postes, formes: null })), [], 'le quatrième pilier attend : masse déjà à la limite');
  assert.deepEqual(gardes(plan(liste, { postes, formes: null, limite: 1100 })), ['pilier']);
});

test('Quota : les formés en France manquants restent ; jamais au-dessus du plafond ni sans trésorerie', () => {
  const liste = [candidat('a', 7, 60, 200, true), candidat('b', 7, 60, 300, true), candidat('c', 7, 60, 100, false)];
  const x = { postes: COMPLETS, formes: { min: P.FORMES_MINIMUM, restants: P.FORMES_MINIMUM - 2 } };
  const out = plan(liste, x);
  assert.deepEqual(gardes(out), ['a', 'b']);
  assert.ok(out.filter(d => d.decision === 'prolonge').every(d => d.raison === 'quota' && P.RAISONS[d.raison]));
  assert.deepEqual(gardes(plan(liste, { ...x, plafond: 1250 })), ['a'], 'plafond de la ligue respecté');
  assert.deepEqual(gardes(plan(liste.map(c => ({ ...c, prime: 10 })), { ...x, tresorerie: 0 })), [], 'caisse vide');
});

let shared = null;
test.after(() => shared?.close());
function world() {
  if (!shared) {
    shared = context(827381, { selections: true });
    shared.toMatch(); shared.week(8); shared.base = shared.checkpoint();
  }
  shared.restore(shared.base);
  return shared;
}

// Lettres d'alerte après avoir posé la moyenne du club (journées, total) et avancé la boîte d'un jour.
const alertes = (h, journees, total, ancien = false) => JSON.parse(h.run(`(()=>{globalThis.nativeAncienQuotaStaff=${ancien};
 S.courrierSansLimite={version:2};S.jiff.counts[S.club]=[${journees},${total}];const m=nativeSystems.domain('clubMail'),d=CDWorldCareer.calendarToday(S);
 m.recevoir(S,d);m.recevoir(S,new Date(Date.parse(d+'T00:00:00Z')+86400000).toISOString().slice(0,10));
 delete globalThis.nativeAncienQuotaStaff;
 return JSON.stringify((S.clubMail.mails||[]).filter(x=>x.type==='quota_alerte').map(x=>x.vars));})()`));

test('Lettre avant le retrait : sous l’exigé seulement, points encourus annoncés', () => {
  const h = world();
  assert.equal(h.run('CDJiff.standing(S,S.club).kind'), 'jiff');
  assert.equal(alertes(h, 6, 6 * 16).length, 0, 'quota tenu : rien');
  world();
  assert.equal(alertes(h, 2, 2 * 11).length, 0, 'deux journées ne disent encore rien');
  world();
  const [v] = alertes(h, 6, 6 * 11.5);
  assert.equal(v.moyenne, '11,5'); assert.ok(v.points > 0 && v.besoin > 16, JSON.stringify(v));
  world();
  assert.equal(alertes(h, 6, 6 * 11.5, true).length, 0, 'ligne sans la marque : aucune lettre');
});

test('Conseil : les victoires ne rachètent pas un retrait de points', () => {
  const h = world();
  const lire = (points, ancien = false) => h.run(`(()=>{globalThis.nativeAncienQuotaStaff=${ancien};
   S.jiff.deductionSeason=S.season;S.jiff.deductions={[S.club]:${points}};
   const o={id:'pres:test',type:'rank',target:13,deadline:30,status:'pending'};S.nativeBoardCalendar={...S.nativeBoardCalendar,season:S.season,objectives:[o]};
   const r=nativeSystems.domain('jaugeConseil').bilan({joues:8,gagnes:8,nuls:0}).resultats;delete globalThis.nativeAncienQuotaStaff;return r;})()`);
  const sans = lire(0), avec = lire(12);
  assert.ok(avec <= sans - 12, `avec retrait ${avec}, sans ${sans}`);
  assert.ok(lire(12, true) > avec, 'ligne sans la marque : note d’avant, sans la retenue par point');
});
