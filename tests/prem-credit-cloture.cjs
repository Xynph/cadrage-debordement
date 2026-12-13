'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Premiership S5 : à masse égale, seuls les jeunes éligibles évitent la sanction', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 30);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('budgetLigue(S.club)'), 'prem');
    const graine = vm.seed();
    const cas = age => JSON.parse(vm.run(`JSON.stringify((()=>{
      const c=club(), b=S.clubBudget, k=b.clubs[c.id];
      b.saison=S.season=5;
      const jeunes=c.players.slice(0,6), autres=c.players.slice(6);
      jeunes.forEach((p,i)=>{p.id='youth-'+c.id+'-2-'+i;p.age=${age};p.salary=1200;});
      const reste=8000200/52-6*1200, salaire=Math.floor(reste/autres.length);
      autres.forEach(p=>{p.salary=salaire;});
      autres[0].salary+=reste-salaire*autres.length;
      c.cash=k.depart=20000000;
      k.clos=false;
      S.trust=70;
      S.ledger=[];
      const forces=budgetForces(), repere=budgetRepere();
      budgetSemaine(forces,repere,c,null,'Dernière semaine');
      budgetPrevoir(forces,repere);
      const plafondSignature=budgetPlafondAnnuel(c), p=b.prevision;
      // Les contrats arrivés à terme sortent avant la clôture du club joué.
      c.players=autres;
      budgetCloturer(false);
      c.players=[...jeunes,...autres];
      const amende=S.ledger.find(e=>e.title.startsWith('Amende de la ligue'));
      return {masse:k.masse,plafondSignature,plafondPrevu:p.plafondSalarial,
        amendePrevue:p.amendePrevue,amende:amende?-amende.amount:0,confiance:S.trust};
    })())`));
    const resultats = [cas(22), cas(24)];
    assert.deepEqual(resultats, [
      { masse: 8000200, plafondSignature: 8190000, plafondPrevu: 8190000, amendePrevue: 0, amende: 0, confiance: 70 },
      { masse: 8000200, plafondSignature: 7500000, plafondPrevu: 7500000, amendePrevue: 250100, amende: 250100, confiance: 64 },
    ]);
    assert.equal(vm.seed(), graine);
  } finally { jeu.fermer(); }
});
