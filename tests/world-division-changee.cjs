'use strict';
// Après une montée et une descente (marque divisionChangee) : le relégué vend ses joueurs trop forts à des clubs de la
// division quittée, le promu recrute avec sa trésorerie dans sa limite, et les objectifs suivent la force des effectifs.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ testVm: true });
try {
  creer(jeu, 14);
  const { vm } = jeu.bridge;
  const lire = src => JSON.parse(vm.run('JSON.stringify(' + src + ')'));
  const [dernier, premier] = lire('[S.worldMode.leagues.elite.members.at(-1),S.worldMode.leagues.accession.members.find(id=>id!==S.club)]');
  preparerFin(jeu, { dernierClub: dernier, premierClub: premier });
  const fin = vm.etat();
  const bascule = ancien => {
    vm.reprendre(fin);
    vm.run('globalThis.nativeAncienDivisionChangee=' + ancien + ';');
    vm.run('advanceSeason()');
    const relegue = lire('S.clubs.find(c=>S.worldMode.leagues.accession.members.includes(c.id)&&S.worldMode.yearbook.at(-1).standings.elite.includes(c.id)).id');
    const promu = lire('S.clubs.find(c=>S.worldMode.leagues.elite.members.includes(c.id)&&S.worldMode.yearbook.at(-1).standings.accession.includes(c.id)).id');
    const club = id => lire(`(c=>({ids:c.players.map(p=>p.id),masse:aiRosterPayroll(c),limite:aiRosterWageLimit(c),cash:c.cash,objectif:S.clubDirections.clubs[c.id].objective}))(S.clubs[${id}])`);
    const elite = new Set(lire('S.worldMode.leagues.elite.members.flatMap(id=>S.clubs[id].players.map(p=>p.id))'));
    return { relegue: club(relegue), promu: club(promu), elite, transferts: lire('S.economy.transfers.map(t=>t.text)'), id: { relegue, promu } };
  };
  const avant = bascule(true), apres = bascule(false);
  assert.deepEqual(apres.id, avant.id);
  console.log('DIAG', JSON.stringify(lire(`(c=>{const v=[...new Map([...(S.market||[]),...S.economy.freeAgents].map(p=>[p.id,p])).values()],xv=aiRosterTitulaires(c),lim=Math.min(aiRosterWageLimit(c)*.92,aiRosterLeagueCap(c)),m=aiRosterPayroll(c),e=v.filter(p=>aiRosterEcartTitulaire(xv,p)>=2),acc=e.filter(p=>aiRosterAccessible(c,p));
return {rep:worldClub(c.id).reputation,dette:worldClub(c.id).debt,cash:c.cash,m,lim,places:professionalPlaces(c),eff:c.players.length,vivier:v.length,mieux:e.length,acc:acc.length,payables:acc.filter(p=>m+p.salary<=lim).length,xv:xv.map(p=>p&&p.rating),ex:e.slice(0,12).map(p=>[p.rating,p.salary,p.age]),haut:v.map(p=>p.rating).sort((a,b)=>b-a).slice(0,20)};})(S.clubs[${apres.id.promu}])`)));

  console.log('DIAG2', JSON.stringify({avant:avant.promu.ids.length,apres:apres.promu.ids.length,neuf:apres.promu.ids.filter(i=>!avant.promu.ids.includes(i)).length,
    promus:apres.transferts.filter(t=>t.includes(' recrute ')).slice(0,20),autres:apres.transferts.slice(0,6),
    rapport:lire(`aiRosterReport(${apres.id.promu})`),re:lire(`aiRosterPromus(new Map([[${apres.id.promu},1]]))`),
    div:lire(`[budgetLigue(${apres.id.promu}),S.clubBudget.clubs[${apres.id.promu}].division,!!aiRosterDivisionReglages(),typeof aiRosterPromus,String(worldNewSeason).includes('aiRosterPromus')]`)}));
  const partis = avant.relegue.ids.filter(id => !apres.relegue.ids.includes(id) && apres.elite.has(id));
  assert.ok(partis.length >= 3, 'le relégué vend des joueurs à des clubs de la division quittée : ' + partis.length);
  assert.ok(apres.relegue.ids.length >= 34, 'le relégué garde un groupe : ' + apres.relegue.ids.length);
  assert.ok(apres.relegue.cash > avant.relegue.cash, 'le relégué est payé');

  const recrues = apres.promu.ids.filter(id => !avant.promu.ids.includes(id));
  assert.ok(recrues.length >= 1, 'le promu recrute');
  assert.ok(apres.promu.cash >= 400000, 'le promu garde sa réserve : ' + apres.promu.cash);
  assert.ok(apres.promu.masse <= apres.promu.limite, 'le promu reste sous sa limite : ' + apres.promu.masse + ' / ' + apres.promu.limite);

  assert.ok(apres.relegue.objectif <= 3, 'relégué : objectif de haut de tableau, ' + apres.relegue.objectif);
  assert.ok(apres.promu.objectif >= 8, 'promu : objectif de maintien, ' + apres.promu.objectif);
  console.log('PASS division changée : ' + partis.length + ' départs du relégué, ' + recrues.length + ' recrues du promu, objectifs ' +
    apres.relegue.objectif + ' et ' + apres.promu.objectif + ' (avant ' + avant.relegue.objectif + ' et ' + avant.promu.objectif + ').');
} finally {
  jeu.fermer();
}
