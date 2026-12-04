'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Relégation japonaise S5 : la clause de −24 % respecte le plancher du contrat en D2', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 80);
    const vm = jeu.bridge.vm;
    const graine = vm.seed();
    const resultats = JSON.parse(vm.run(`JSON.stringify((()=>{
      const c=club(), id='youth-80-2-12';
      const joueur=c.players[0];
      joueur.id=id;
      S.season=5;
      S.startingSalaries.calage['jlo-d2']=0.22;
      const plancher=nativeStartingSalaries.plancherHebdo(S,'jlo-d2');
      const multiplicateur=nativeStartingSalaries.clause(id,-1);
      const salaires=[150,2000].map(salaire=>{
        const autres=c.players;
        c.players=[joueur];
        joueur.salary=salaire;
        const bilan=nativeStartingSalaries.clauses(S,c.id,-1,Infinity,'jlo-d2');
        c.players=autres;
        return {hebdo:joueur.salary,annuel:bilan.apres,touches:bilan.touches};
      });
      return {plancher,multiplicateur,salaires};
    })())`));
    assert.deepEqual(resultats, { plancher: 150, multiplicateur: 0.76, salaires: [
      { hebdo: 150, annuel: 7800, touches: 0 },
      { hebdo: 1520, annuel: 79040, touches: 1 },
    ] });
    assert.equal(vm.seed(), graine);
  } finally { jeu.fermer(); }
});
