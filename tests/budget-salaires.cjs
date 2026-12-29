'use strict';
// Budget des salaires fixé par le conseil (native/engine/budget-salaires.cjs, audit du 28/12/2026) : budget posé à la
// création, recrue et augmentation refusées au-delà, virement avec le budget de transferts, carrière sans la règle
// inchangée. Mode Monde (`world-champ`, club 29).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const T = require('../native/engine/budget-salaires.cjs');
const R = require('../native/engine/budget-salaires.json');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Formule : marge, plancher de marge, budget de la saison passée, plafond du club, refus', () => {
  const base = { masse: 40000, type: 'entreprise', confiance: R.confiance.neutre, limite: 80000 };
  assert.equal(T.fixer(base), Math.floor(40000 * (1 + R.partMarge) / R.arrondi) * R.arrondi);
  assert.ok(T.fixer({ ...base, type: 'mecene' }) > T.fixer(base) && T.fixer({ ...base, type: 'association' }) < T.fixer(base));
  assert.equal(T.fixer({ ...base, masse: 4000 }), 4000 + R.margeMinimale, 'petit club : marge minimale');
  assert.equal(T.fixer({ ...base, precedent: 60000 }), 60000, 'le budget de la saison passée reste');
  assert.equal(T.fixer({ ...base, precedent: 60000, confiance: 20 }), Math.floor(60000 * R.recul / R.arrondi) * R.arrondi, 'confiance basse : il recule');
  assert.equal(T.fixer({ ...base, limite: 41000 }), 40000 + R.margeMinimale, 'club au bout de ses moyens : la marge minimale seulement');
  assert.ok(T.fixer({ ...base, masse: 40050, limite: 0 }) >= 40050);
  assert.equal(T.refus(44000, 40000, 4000), '');
  assert.equal(T.refus(44000, 40000, 4001), 'Hors budget salaires : il reste 4 000 € par semaine.');
  assert.equal(T.refus(44000, 45000, 100), 'Hors budget salaires : le budget du conseil est déjà engagé.');
});

test('Carrière : budget posé à la création, refus au-delà, virement, prolongation ; sans la règle, rien', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, budgetSalaires: true }), sans = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    let m = creer(jeu, 29);
    const ancien = creer(sans, 29);
    assert.equal(ancien.finance.salaryBudget, undefined, 'carrière sans la règle : pas de budget');
    assert.equal(sans.brut('salary_budget_shift', { amount: R.pasVirement, confirmed: true }).ok, false);
    const b = m.finance.salaryBudget;
    assert.ok(b.budget > b.engage && b.engage > 0, JSON.stringify(b));
    assert.equal(b.reste, b.budget - b.engage);
    // Au-delà du budget : la recrue est refusée, rien n'est signé.
    const libre = m.market.find(p => p.available) || m.market[0];
    const trop = Math.ceil((b.reste + 1000) / 100) * 100;
    assert.match(run(`a2rRefusRecrue(${trop})`), /^Hors budget salaires/);
    const refus = jeu.brut('recruit', { playerId: libre.id, salary: trop, years: 1, confirmed: true });
    assert.equal(refus.ok, false);
    assert.equal(run(`a2rRefusRecrue(${Math.max(0, b.reste)})`), '', 'pile le reste passe');
    // Augmentation à la prolongation : refusée au-delà, le même salaire passe toujours.
    const titulaire = lire('club().players.find(p=>p.contractEnd===S.season)');
    assert.match(run(`budgetSalairesRefusProlongation(club().players.find(p=>p.id===${JSON.stringify(titulaire.id)}),${titulaire.salary + b.budget})`), /^Hors budget salaires/);
    assert.equal(run(`budgetSalairesRefusProlongation(club().players.find(p=>p.id===${JSON.stringify(titulaire.id)}),${titulaire.salary})`), '');
    // Virement : des transferts vers les salaires et retour.
    const avant = jeu.call('snapshot').finance.transferBudget.disponible;
    m = jeu.call('salary_budget_shift', { amount: R.pasVirement, confirmed: true });
    assert.equal(m.finance.salaryBudget.budget, b.budget + R.pasVirement);
    assert.equal(m.finance.transferBudget.disponible, avant - R.pasVirement * R.semainesParVirement);
    m = jeu.call('salary_budget_shift', { amount: -R.pasVirement, confirmed: true });
    assert.equal(m.finance.salaryBudget.budget, b.budget);
    assert.equal(m.finance.transferBudget.disponible, avant);
    assert.equal(jeu.brut('salary_budget_shift', { amount: -Math.ceil(b.budget / R.pasVirement) * R.pasVirement, confirmed: true }).ok, false, 'jamais sous les salaires engagés');
    assert.equal(jeu.brut('salary_budget_shift', { amount: 123, confirmed: true }).ok, false);
  } finally { jeu.fermer(); sans.fermer(); }
});

test('Listes de joueurs : la masse du club est lue une fois par passe, mêmes refus qu’un joueur à la fois', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, budgetSalaires: true });
  try {
    creer(jeu, 29);
    const r = JSON.parse(jeu.bridge.vm.run(`(()=>{
      const v1=dsContratsMasseSuivante;let n=0;dsContratsMasseSuivante=function(){n++;return v1.apply(this,arguments);};
      try{
        const salaires=Array.from({length:60},(_,i)=>i*400),juillet=budgetSalairesEnJuillet(budgetSalairesRefus);
        const un=salaires.map(x=>[budgetSalairesRefus(x),juillet(x)]),seuls=n;n=0;
        const passe=recrueMemoAvec(()=>salaires.map(x=>[budgetSalairesRefus(x),juillet(x)])),lus=n;
        // Après la passe, une masse qui change est relue.
        const p=club().players.find(x=>dsContratsContinue(x)),avant=budgetSalairesRefus(100);p.salary+=1e6;const apres=budgetSalairesRefus(100);p.salary-=1e6;
        return JSON.stringify({un,passe,seuls,lus,avant,apres});
      }finally{dsContratsMasseSuivante=v1;}
    })()`));
    assert.deepEqual(r.passe, r.un, 'mêmes refus');
    assert.ok(r.un.some(x => x[0]) && r.un.some(x => !x[0]), 'salaires refusés et acceptés couverts');
    assert.ok(r.seuls >= 120 && r.lus <= 2, `lectures : ${r.seuls} puis ${r.lus}`);
    assert.equal(r.avant, ''); assert.match(r.apres, /^Hors budget salaires/);
  } finally { jeu.fermer(); }
});
