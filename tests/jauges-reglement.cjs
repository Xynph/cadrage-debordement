'use strict';
// Jauges plafond salarial et JIFF sur trois saisons (native/engine/jauges-reglement.cjs), carrière Monde
// (world-champ) : Toulouse, club 0 du Top 14, soumis aux deux règles.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');

let shared = null;
function career() {
  if (shared) return shared;
  const dataDir = fs.mkdtempSync(path.join(path.resolve(os.tmpdir()), 'cd-jauges-monde-'));
  const bridge = createBridge({ dataDir, seed: 607655, now: 1794178800000, testVm: true });
  let id = 0;
  const ok = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, `${command}: ${r.error}`); return r.model; };
  const go = (command, payload) => settleClubMeetings(ok(command, payload), ok);
  go('new_career', { mode: 'world-champ', club: 0 });
  const read = code => JSON.parse(bridge.vm.run(`JSON.stringify(${code})`));
  // Les statuts JIFF naissent à la première clôture de semaine : avant, les jauges les calculent sans les écrire.
  const accueil = ok('snapshot').clubLife.jauges;
  const neuve = read(`(()=>{const avant=JSON.stringify(S),vue=nativeSystems.domain('jauges').project(),intact=JSON.stringify(S)===avant;CDJiff.initialize(S);
    try{return {vue,intact,ecrit:nativeSystems.domain('jauges').project()};}finally{delete S.jiff;}})()`);
  const round = () => {
    const model = ok('snapshot');
    if (model.next) {
      if (!model.selection.valid) { ok('auto_lineup'); if (!ok('snapshot').selection.valid) ok('promote_cover', { confirmed: true }); }
      ok('begin_match'); ok('delegate');
    }
    return go('finish_round');
  };
  round();
  shared = { ok, round, read, neuve, accueil, vm: bridge.vm };
  process.on('exit', () => { bridge.close(); fs.rmSync(dataDir, { recursive: true, force: true }); });
  return shared;
}
const JAUGES = "nativeSystems.domain('jauges').project()";
const FINANCE = "nativeSystems.domain('clubStrategy').project().finance.budget";

test('Carrière neuve : jauge JIFF avant la première clôture, sans rien écrire', () => {
  const { neuve, accueil } = career();
  assert.equal(neuve.intact, true);
  assert.equal(accueil.quota.label, 'JIFF');
  assert.ok(accueil.seasons[0].qualified > 0);
  assert.deepEqual(neuve.vue.seasons, neuve.ecrit.seasons);
  assert.deepEqual(neuve.vue.quota, neuve.ecrit.quota);
  assert.ok(Object.values(neuve.vue.locaux).includes(true));
});

test('Saison N identique aux Finances, saisons suivantes d’après les fins de contrat', () => {
  const c = career(), model = c.ok('snapshot'), view = model.clubLife.jauges;
  assert.equal(view.season, 1);
  assert.equal(view.quota.label, 'JIFF');
  assert.equal(view.weeksPerYear, 52);
  assert.deepEqual(view.seasons.map(r => [r.season, r.offset]), [[1, 0], [2, 1], [3, 2]]);
  const [now, next, later] = view.seasons, finance = model.clubLife.clubStrategy.finance.budget;
  assert.equal(now.wageBill, finance.masseSalariale);
  assert.equal(now.wageBill, model.figures.payroll.annuelle);
  assert.equal(now.cap, finance.plafondSalarial);
  assert.equal(now.margin, finance.margePlafond === null ? null : now.cap - now.wageBill);
  assert.equal(now.players, model.squad.length);
  assert.equal(now.qualified, model.clubLife.jiff.squadQualified);
  const players = c.read('S.clubs[S.club].players');
  for (const row of [next, later]) {
    const kept = players.filter(p => p.contractEnd >= row.season && p.age + row.offset < (p.dev?.retireAge ?? 40));
    assert.equal(row.players, kept.length, 'saison ' + row.season);
    assert.equal(row.wageBill, kept.reduce((n, p) => n + p.salary, 0) * 52);
    assert.equal(row.qualified + row.nonQualified, row.players);
    assert.equal(row.margin, row.cap - row.wageBill);
    assert.ok(row.cap >= 10.7e6);
  }
  assert.ok(now.players > next.players && next.players > later.players);
  assert.ok(now.wageBill > next.wageBill && next.wageBill > later.wageBill);
});

test('Quota JIFF : moyenne après le match, même arrondi que la feuille comptée', () => {
  const c = career();
  const [view, jiff] = c.read(`(()=>{const garde=S.jiff.counts[S.club];S.jiff.counts[S.club]=[3,49];
    try{return [${JAUGES},CDJiff.project()];}finally{if(garde)S.jiff.counts[S.club]=garde;else delete S.jiff.counts[S.club];}})()`);
  const q = view.quota;
  assert.deepEqual([q.label, q.target, q.sheets, q.total, q.average], ['JIFF', 16, 3, 49, 16.33]);
  assert.equal(q.sheet, jiff.currentSheet);
  assert.equal(q.effective, jiff.effective);
  assert.equal(q.averageAfter, Math.round((49 + jiff.effective) / 4 * 100) / 100);
});

test('Un pré-contrat signé entre dans les saisons de son contrat, un départ acté en sort', () => {
  const c = career();
  const out = c.read(`(()=>{const garde=S.calendrierMutations,avant=${JAUGES};
    const vendeur=S.clubs.find(x=>x.id!==S.club&&x.players.some(p=>p.contractEnd===S.season&&p.age<28)),recrue=vendeur.players.find(p=>p.contractEnd===S.season&&p.age<28);
    const partant=S.clubs[S.club].players.find(p=>p.contractEnd>=S.season+2&&p.age<30);
    const base={etat:'signe',clubId:S.club,saison:S.season,prime:0,annees:1,arrivee:'2027-07-01',echeance:'2027-01-01',date:'2027-01-01'};
    S.calendrierMutations={version:1,seq:2,supplementaires:{saison:S.season,ids:[]},preContrats:[
      {...base,id:'pre-1',sens:'arrivee',playerId:recrue.id,nom:recrue.name,pos:recrue.pos,autreId:vendeur.id,autre:vendeur.name,salaire:5000},
      {...base,id:'pre-2',sens:'depart',playerId:partant.id,nom:partant.name,pos:partant.pos,autreId:vendeur.id,autre:vendeur.name,salaire:partant.salary}]};
    try{return {avant,apres:${JAUGES},partant:partant.salary,jiff:[CDJiff.isJiff(S,recrue),CDJiff.isJiff(S,partant)].map(Number)};}
    finally{if(garde===undefined)delete S.calendrierMutations;else S.calendrierMutations=garde;}})()`);
  const { avant, apres } = out, [recrue, partant] = out.jiff;
  assert.deepEqual(apres.seasons[0], avant.seasons[0], 'la saison en cours ne bouge pas');
  assert.equal(apres.seasons[1].players, avant.seasons[1].players, 'une arrivée, un départ');
  assert.equal(apres.seasons[1].wageBill, avant.seasons[1].wageBill + (5000 - out.partant) * 52);
  assert.equal(apres.seasons[1].qualified, avant.seasons[1].qualified + recrue - partant);
  // Contrat d'un an : la recrue ne compte plus en N+2, le partant n'y est plus.
  assert.equal(apres.seasons[2].players, avant.seasons[2].players - 1);
  assert.equal(apres.seasons[2].wageBill, avant.seasons[2].wageBill - out.partant * 52);
});

test('Lecture pure : ni mutation de la carrière ni tirage ; Finances suivent après une semaine', () => {
  const c = career();
  const proof = c.read(`(()=>{const avant=JSON.stringify(S),hasard=Math.random;let tirages=0;Math.random=()=>{tirages++;return hasard();};
    try{${JAUGES};${JAUGES};}finally{Math.random=hasard;}return {tirages,intact:JSON.stringify(S)===avant};})()`);
  assert.deepEqual(proof, { tirages: 0, intact: true });
  c.round();
  assert.equal(c.read(JAUGES).seasons[0].wageBill, c.read(FINANCE).masseSalariale);
});

test('Vraie signature d’un libre : la saison en cours bouge aussitôt', () => {
  const c = career(), avant = c.ok('snapshot').clubLife.jauges.seasons[0];
  const libre = c.read('S.market.find(p=>p.age+2<p.dev.retireAge)');
  const offre = salary => c.ok('recruit', { confirmed: true, playerId: libre.id, salary, years: 2 });
  let model = offre(c.read('budgetPlancherHebdo()'));
  if (model.meta.negotiation.status === 'counter') model = offre(model.meta.negotiation.salary);
  assert.equal(model.meta.negotiation.status, 'signed');
  const signe = c.read(`S.clubs[S.club].players.find(p=>p.id==='${libre.id}')`), apres = model.clubLife.jauges.seasons[0];
  assert.equal(apres.players, avant.players + 1);
  assert.equal(apres.wageBill, avant.wageBill + signe.salary * 52);
  assert.equal(apres.wageBill, model.figures.payroll.annuelle);
  assert.equal(apres.margin, apres.cap - apres.wageBill);
});

test('Club sans règle : aucune jauge ; plafond seul ou quota seul selon le championnat', () => {
  const c = career();
  const leagues = c.read('S.worldMode.leagues');
  const of = league => c.read(`(()=>{const mien=S.club;S.club=${leagues[league].members[0]};try{return ${JAUGES}??null;}finally{S.club=mien;}})()`);
  assert.equal(of('urc'), null);
  const proD2 = of('accession');
  assert.equal(proD2.quota.label, 'JIFF');
  assert.ok(proD2.seasons.every(r => !('cap' in r) && !('wageBill' in r) && 'qualified' in r));
});

test('Achat et pré-contrat : statut des joueurs d’autres clubs, celui qu’ils auront une fois au club', () => {
  const c = career();
  const out = c.read(`(()=>{const garde=S.affairesTransferts;
    const vendeur=S.clubs.find(x=>x.id!==S.club&&x.players.some(p=>p.contractEnd>S.season)),cible=vendeur.players.find(p=>p.contractEnd>S.season);
    const ferme=${JAUGES}.locaux,journee=S.round;S.round=30;
    const sans=${JAUGES};S.affairesTransferts={version:1,suivant:2,affaires:{x:{sens:'achat',statut:'a_traiter',clubId:vendeur.id,playerId:cible.id}}};
    try{const avec=${JAUGES},fin=S.clubs.filter(x=>x.id!==S.club).flatMap(x=>x.players).filter(p=>p.contractEnd===S.season);
      return {ferme,cible:cible.id,sans:sans.locaux,avec:avec.locaux,attendu:Object.fromEntries(fin.map(p=>[p.id,CDJiff.isJiff(S,p)])),oui:CDJiff.isJiff(S,cible),
        marche:S.market.map(p=>[CDJiff.marketBadge(S,p).ok,CDJiff.isJiff(S,p),!!CDJiff.getStatus(S,p.id)])};}
    finally{S.round=journee;if(garde===undefined)delete S.affairesTransferts;else S.affairesTransferts=garde;}})()`);
  assert.deepEqual(out.ferme, {}, 'avant la période des pré-contrats');
  assert.deepEqual(out.sans, out.attendu);
  assert.ok(Object.values(out.sans).includes(true) && Object.values(out.sans).includes(false));
  assert.equal(out.sans[out.cible], undefined);
  assert.equal(out.avec[out.cible], out.oui);
  // Marché libre : la pastille dit ce qui sera compté après signature.
  assert.ok(out.marche.every(([ok, compte]) => ok === compte));
});

test('Aperçu JIFF mémorisé : des jeunes promus avant la première clôture n’héritent pas de leur ancien statut', () => {
  const { read } = career();
  // Tout le centre passe chez les pros, dans le même ordre : seule la frontière entre les deux listes change.
  const r = read(`(()=>{const copie=()=>{const s=JSON.parse(JSON.stringify(S));delete s.jiff;return s;};
    const avant=copie();CDJiff.preview(avant);const apres=copie(),jeunes=apres.development.academy.splice(0);
    apres.clubs.find(c=>c.id===apres.club).players.push(...jeunes);
    const neuf=JSON.parse(JSON.stringify(apres));CDJiff.initialize(neuf);const vue=CDJiff.preview(apres);
    return {n:jeunes.length,servi:jeunes.map(p=>CDJiff.getStatus(vue,p.id)),neuf:jeunes.map(p=>CDJiff.getStatus(neuf,p.id))};})()`);
  assert.ok(r.n > 0);
  assert.deepEqual(r.servi, r.neuf);
});
