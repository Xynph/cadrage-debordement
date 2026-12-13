'use strict';
// Santé lisible (native/engine/sante-lisible.cjs) en carrière Monde : lecture pure (ni écriture ni tirage), trois niveaux
// de risque, étapes du protocole commotion sans changer les dates, une seule date de retour partout, et courrier du
// médecin plus type à l'infirmerie pour une commotion d'amical.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

let jeu = null, vm = null;
test.after(() => jeu?.fermer());
const run = source => vm.run(source);
const json = source => JSON.parse(run('JSON.stringify(' + source + ')'));
const SANTE = "nativeSystems.domain('santeLisible')";
const COMMOTION = "nativeSystems.domain('clubSupport').commotion";
const COURRIER = "nativeSystems.domain('clubMail')";
const jour = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const jjmm = iso => iso.slice(8, 10) + '/' + iso.slice(5, 7);

test('Lecture pure : la projection n’écrit rien et ne tire rien', { timeout: 600000 }, () => {
  jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  vm = jeu.bridge.vm;
  M.creer(jeu, 102);
  // Calendrier ouvert (la préparation d'été est passée) : le courrier du club tourne.
  run('if(CDPreseason.pending(S))CDPreseason.open(S)');
  const avant = run('JSON.stringify(S)'), graine = vm.seed();
  run('globalThis.__tirages=0;globalThis.__alea=Math.random;Math.random=()=>{__tirages++;return __alea();}');
  const vue = json(SANTE + '.project()');
  run('Math.random=__alea');
  assert.equal(run('__tirages'), 0, 'aucun tirage');
  assert.equal(run('JSON.stringify(S)'), avant, 'carrière inchangée');
  assert.equal(vm.seed(), graine);
  const joueurs = json('S.clubs[S.club].players.map(p=>({id:p.id,blesse:p.injury>0}))');
  for (const p of joueurs) {
    if (p.blesse) assert.ok(vue.blesses.some(b => b.id === p.id));
    else assert.ok(['bas', 'moyen', 'haut'].includes(vue.joueurs[p.id].niveau), p.id);
  }
  assert.doesNotMatch(JSON.stringify(vue.joueurs), /\d+(\.\d+)?\s*%|"taux"/, 'aucun pourcentage');
});

test('Trois niveaux suivant la condition, la fragilité et le test de reprise ; raisons', { timeout: 600000 }, () => {
  const lire = (reglage) => json(`(()=>{const s=JSON.parse(JSON.stringify(S)),p=s.clubs[s.club].players.find(x=>!(x.injury>0));
    p.managerLoad={minutes:80,streak:0};p.physicalLoad={version:1,fatigue:0,plan:'collective'};delete s.testsPhysiques;
    delete p.hiddenTraitsV2;p.fragilite=50;(${reglage})(p,s);return ${SANTE}.lire(s).joueurs[p.id];})()`);
  const frais = lire('p=>{p.condition=100}');
  assert.equal(frais.niveau, 'bas');
  assert.deepEqual(frais.raisons, { condition: false, enchainement: false, fragilite: false, retour: false });
  const entame = lire('p=>{p.condition=70}');
  assert.equal(entame.niveau, 'moyen');
  assert.equal(entame.raisons.condition, true);
  const fragile = lire('p=>{p.condition=70;p.fragilite=95}');
  assert.equal(fragile.niveau, 'haut');
  assert.equal(fragile.raisons.fragilite, true);
  assert.equal(lire('p=>{p.condition=50;p.fragilite=0}').niveau, 'haut', 'sous le seuil du tirage dès le coup d’envoi');
  assert.equal(lire('p=>{p.condition=100;p.managerLoad={minutes:80,streak:4};p.physicalLoad.fatigue=30}').raisons.enchainement, true);
  const retour = lire(`(p,s)=>{p.condition=100;s.testsPhysiques={historique:{[p.id]:[{f:CDWorldCareer.calendarToday(s)}]}}}`);
  assert.equal(retour.raisons.retour, true);
});

test('Commotion : HIA et six étapes déduites des dates, retour inchangé ; une seule date partout', { timeout: 600000 }, () => {
  const auj = run('CDWorldCareer.calendarToday(S)');
  // Boîte ouverte (la toute première réception ne fait que prendre ses repères).
  run(`if(!S.clubMail?.last)${COURRIER}.recevoir(S,'${auj}')`);
  const id = json('S.clubs[S.club].players.find(p=>!p.injury&&!p.commotion).id');
  assert.equal(run(`${COMMOTION}.diagnose(S,S.club,player(${JSON.stringify(id)}),'${auj}',1,'essai')`), true);
  const retour = jour(auj, 12);
  const dossier = json(`${SANTE}.project().blesses.find(b=>b.id===${JSON.stringify(id)})`);
  assert.deepEqual([dossier.type, dossier.cause, dossier.date, dossier.retour], ['commotion', 'match', auj, retour]);
  assert.deepEqual(dossier.commotion.hia.map(h => h.date), [auj, auj, jour(auj, 2)]);
  assert.equal(dossier.commotion.etape, 0);
  assert.equal(dossier.commotion.etapes.length, 6);
  assert.equal(dossier.commotion.etapes[5].debut, retour);
  assert.equal(dossier.commotion.possible, null);
  // Fiches de club (XV adverse compris) et Vestiaire : le protocole accompagne le joueur, l'écran écrit la même date.
  for (const vue of ["nativeSystems.domain('clubSheet').sheet(S.club).squad", "nativeSystems.domain('relationships').project().players"]) {
    const p = json(`${vue}.find(x=>x.id===${JSON.stringify(id)})`);
    assert.deepEqual(p.commotion, { retour, enCours: true }, vue);
  }
  // Les étapes avancent avec le jour, sans jamais reculer, et le match tombe au retour.
  let avant = 0;
  for (let n = 0; n <= 12; n++) {
    const e = json(`${SANTE}.protocole(player(${JSON.stringify(id)}),'${jour(auj, n)}')`);
    assert.ok(e.etape >= avant, 'jour ' + n);
    assert.equal(e.retour, retour);
    assert.equal(e.etape === 6, n === 12);
    avant = e.etape;
  }
  // Courriers du médecin : protocole puis bulletin, la même date que le protocole ; le courrier enregistré ne change pas.
  run(`${COURRIER}.recevoir(S,'${jour(auj, 1)}');${COURRIER}.recevoir(S,'${jour(auj, 2)}')`);
  const boite = json(`${COURRIER}.project().mails.filter(m=>m.joueur===${JSON.stringify(id)})`);
  const bulletin = boite.find(m => m.type === 'blessure');
  assert.ok(boite.some(m => m.type === 'commotion'), 'courrier du protocole');
  assert.ok(bulletin, 'bulletin médical');
  assert.ok(bulletin.corps.includes(jjmm(retour)), bulletin.corps);
  assert.ok(bulletin.corps.includes('12 jours'), bulletin.corps);
  for (const r of bulletin.reponses) assert.doesNotMatch(String(r.effets), /Retour (avancé|retardé)/);
  // Listes d'absents (infirmerie du bulletin, bilan du kiné) : la date du protocole, pas de semaines.
  const nom = json(`player(${JSON.stringify(id)}).name`);
  assert.ok(bulletin.corps.includes(`${nom} (commotion cérébrale (protocole), retour ${jjmm(retour)})`), bulletin.corps);
  run(`S.clubMail.mails.push({id:'essai-kine',type:'kine_bilan',f:0,date:'${jour(auj, 2)}',status:'info',choice:null,vars:{n:2,liste:${JSON.stringify(nom + ' (2 sem.), Autre Joueur (3 sem.)')}}})`);
  const intact = run('JSON.stringify(S)');
  const bilan = json(`${COURRIER}.project().mails.find(m=>m.id==='essai-kine')`);
  assert.ok(bilan.corps.includes(`${nom} (retour ${jjmm(retour)}), Autre Joueur (3 sem.)`), bilan.corps);
  assert.equal(run('JSON.stringify(S)'), intact, 'rien d’enregistré');
  run('S.clubMail.mails.pop()');
});

test('Commotion d’amical : courrier du médecin à l’affichage et type à l’infirmerie, rien d’enregistré', { timeout: 600000 }, () => {
  const id = json('S.clubs[S.club].players.find(p=>!p.injury&&!p.commotion).id');
  run(`(()=>{const p=player(${JSON.stringify(id)});p.commotion={version:1,n:1,hist:[{date:'2026-07-25',retour:'2026-08-06'}],protocole:{date:'2026-07-25',retour:'2026-08-06',jours:12,critere:1,exception:'non',antecedent:false}};p.injury=2;
    S.__amicaux=S.reprise?.amicaux;S.reprise=S.reprise||{};S.reprise.amicaux={matchs:[{date:'2026-07-25',r:{blesses:[{id:p.id,semaines:2,commotion:true}]}}]};})()`);
  const avant = run('JSON.stringify(S)');
  const mails = json(`${COURRIER}.project().mails.filter(m=>m.joueur===${JSON.stringify(id)})`);
  assert.equal(mails.length, 1);
  assert.deepEqual([mails[0].type, mails[0].expediteur, mails[0].date, mails[0].status], ['commotion', 'Le médecin du club', '2026-07-26', 'info']);
  assert.ok(mails[0].corps.includes('06/08'), mails[0].corps);
  const joueur = json(`nativeModel().squad.find(p=>p.id===${JSON.stringify(id)})`);
  assert.deepEqual([joueur.injuryType, joueur.injuryCause, joueur.injuryDate, joueur.commotion.retour], ['commotion', 'match', '2026-07-25', '2026-08-06']);
  assert.equal(run('JSON.stringify(S)'), avant, 'rien d’enregistré');
});
