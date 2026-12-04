'use strict';
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Pro D2 : le grand livre reçoit 600 k€ en S5, 300 k€ en S6 et zéro après la fin de l’aide', () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    creer(jeu, 14);
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('budgetLigue(S.club)'), 'accession');
    const graine = vm.seed();
    const ecritures = JSON.parse(vm.run(`JSON.stringify((()=>{
      const c=club();
      const exercice=()=>{
        budgetPoserAidesRelegation();
        budgetOuvrir(false);
        const forces=budgetForces(), repere=budgetRepere(), montant=[];
        for(let i=0;i<wageForecastWeeks();i++){
          const lignes=budgetSemaine(forces,repere,c,null,'Semaine');
          for(const l of lignes)c.cash+=l.amount;
          const aide=lignes.find(l=>l.title.endsWith(nativeClubBudget.LIBELLE_AIDE_RELEGATION));
          if(aide)montant.push(aide.amount);
        }
        return montant;
      };
      S.season=5;
      S.clubBudget.clubs[c.id].division='elite';
      const s5=exercice(), droit={...S.aidesRelegation[c.id]};
      S.season=6;
      const s6=exercice();
      S.season=7;
      const s7=exercice();
      // Variante : retour en première division dès la saison après la descente.
      S.season=6;
      S.aidesRelegation[c.id]=droit;
      const {elite,accession}=S.worldMode.leagues;
      const promu=accession.members.indexOf(c.id), relègue=elite.members[0];
      elite.members[0]=c.id;
      accession.members[promu]=relègue;
      return {s5,s6,s7,remontee:exercice()};
    })())`));
    const somme = lignes => lignes.reduce((total, euros) => total + euros, 0);
    assert.deepEqual(Object.fromEntries(Object.entries(ecritures).map(([s, lignes]) => [s, somme(lignes)])),
      { s5: 600000, s6: 300000, s7: 0, remontee: 0 });
    assert.deepEqual(ecritures.s5, [...Array(45).fill(13000), 15000]);
    assert.deepEqual(ecritures.s6, [...Array(45).fill(6500), 7500]);
    assert.deepEqual(ecritures.s7, []);
    assert.deepEqual(ecritures.remontee, []);
    assert.equal(vm.seed(), graine);
  } finally { jeu.fermer(); }
});
