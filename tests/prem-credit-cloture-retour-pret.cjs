'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
try {
  let model = creer(jeu, 30);
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run(`JSON.stringify(${source})`));
  const centre = (command, payload = {}) => {
    model = jeu.call(command, { ...model.clubLife.academyPathways.context, ...payload, confirmed: true });
  };
  centre('academy_activate');
  const jeune = lire(`(()=> {
    const c=club(), p=S.development.academy.find(q=>q.age>=18);
    S.development.academy=S.development.academy.filter(q=>q!==p);
    Object.assign(p,{academy:false,age:22,salary:1200,contractEnd:S.season+2});
    c.players.push(p);
    return p.id;
  })()`);
  const hote = model.clubLife.academyPathways.loanClubs.find(c => c.id === 31);
  assert.ok(hote, 'club d’accueil disponible');
  centre('academy_loan', { playerId: jeune, to: hote.id });
  preparerFin(jeu);
  const avant = lire(`(()=> {
    const c=club(), compte=S.clubBudget.clubs[c.id];
    for (const p of c.players) if(p.id.startsWith('youth-'+c.id+'-'))p.age=24;
    c.cash=compte.depart=20000000;
    Object.assign(compte,{masse:7600000,clos:false});
    delete compte.creditAcademie;
    return {credit:nativeClubBudget.creditAcademie(compte.division,c.players,c.id),
      pret:S.clubs[${hote.id}].players.some(p=>p.id===${JSON.stringify(jeune)})};
  })()`);
  assert.deepEqual(avant, { credit: 0, pret: true });
  assert.equal(reprendre(jeu).meta.phase, 'ended');
  assert.equal(run('S.clubBudget.clubs[S.club].creditAcademie === undefined'), true);
  assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
  const resultat = lire(`({
    retour:!!player(${JSON.stringify(jeune)}),
    amendes:S.ledger.filter(e=>e.title==='Amende de la ligue (dépassement du plafond salarial)').map(e=>e.amount),
  })`);
  assert.deepEqual(resultat, { retour: true, amendes: [-50000] });
  console.log('Premiership Monde : le retour de prêt ne modifie pas l’amende de l’exercice clôturé.');
} finally {
  jeu.fermer();
}
