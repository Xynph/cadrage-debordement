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
    assert.deepEqual(lire(`[S.worldMode.leagues.accession.members.includes(${dernier}),S.worldMode.leagues.elite.members.includes(${premier}),S.club===${premier}||S.club===${dernier}]`), [true, true, false]);
    const relegue = dernier, promu = premier;
    const club = id => lire(`(c=>({ids:c.players.map(p=>p.id),masse:aiRosterPayroll(c),limite:aiRosterWageLimit(c),cash:c.cash,objectif:S.clubDirections.clubs[c.id].objective}))(S.clubs[${id}])`);
    // Rang de force (23 meilleurs) dans la division où le club joue désormais, et objectif que la direction lui donne.
    const rang = (id, ligue) => lire(`(()=>{const f=i=>{const n=S.clubs[i].players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,23);return n.reduce((t,x)=>t+x,0)/n.length};return 1+S.worldMode.leagues.${ligue}.members.filter(i=>f(i)>f(${id})).length})()`);
    const elite = new Set(lire('S.worldMode.leagues.elite.members.flatMap(id=>S.clubs[id].players.map(p=>p.id))'));
    return { relegue: { ...club(relegue), rang: rang(relegue, 'accession') }, promu: { ...club(promu), rang: rang(promu, 'elite') }, elite };
  };
  const avant = bascule(true), apres = bascule(false);
  const partis = avant.relegue.ids.filter(id => !apres.relegue.ids.includes(id) && apres.elite.has(id));
  assert.ok(partis.length >= 3, 'le relégué vend des joueurs à des clubs de la division quittée : ' + partis.length);
  assert.ok(apres.relegue.ids.length >= 34, 'le relégué garde un groupe : ' + apres.relegue.ids.length);
  assert.ok(apres.relegue.cash > avant.relegue.cash, 'le relégué est payé');

  const recrues = apres.promu.ids.filter(id => !avant.promu.ids.includes(id));
  assert.ok(recrues.length >= 1, 'le promu recrute');
  assert.ok(apres.promu.cash >= 400000, 'le promu garde sa réserve : ' + apres.promu.cash);
  assert.ok(apres.promu.masse <= apres.promu.limite, 'le promu reste sous sa limite : ' + apres.promu.masse + ' / ' + apres.promu.limite);

  // Objectifs : la force réelle dans la nouvelle division, à une place près (12e au plus en élite, place de maintien).
  console.log('rangs de force et objectifs : relégué ' + apres.relegue.rang + ' → ' + apres.relegue.objectif + ', promu ' + apres.promu.rang + ' → ' + apres.promu.objectif);
  assert.ok(Math.abs(apres.relegue.objectif - apres.relegue.rang) <= 1 && apres.relegue.objectif <= 7, 'relégué : objectif de première moitié selon sa force, ' + apres.relegue.objectif);
  assert.ok(Math.abs(apres.promu.objectif - Math.min(12, apres.promu.rang)) <= 1 && apres.promu.objectif >= 8, 'promu : objectif de maintien selon sa force, ' + apres.promu.objectif);
  console.log('PASS division changée : ' + partis.length + ' départs du relégué, ' + recrues.length + ' recrues du promu, objectifs ' +
    apres.relegue.objectif + ' et ' + apres.promu.objectif + ' (avant ' + avant.relegue.objectif + ' et ' + avant.promu.objectif + ').');
} finally {
  jeu.fermer();
}
