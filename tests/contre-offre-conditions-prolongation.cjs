'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : changer le rôle à 100 000 € rouvre la discussion, le nouveau rôle doit être accepté', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const id = run(`(() => {
      const c = club();
      c.cash = 10000000;
      for (const q of c.players) q.salary = 1000;
      const p = c.players.find(q => q.age > 21 && nativeSystems.domain('roleContrat').attendu(q) === 'appoint');
      Object.assign(p, { age: 31, salary: 100000, contractEnd: S.season });
      p.dev.retireAge = 36;
      for (const role of ['titulaire', 'rotation']) {
        if (roleContratAvec(p,role,()=>reservationWage(p,'renew',3)) <= 100000) throw Error('Seuil insuffisant avec '+role);
      }
      return p.id;
    })()`);
    const offre = { playerId: id, years: 3, salary: 100000, confirmed: true };
    const proposer = role => jeu.call('extend_contract', { ...offre, role }).meta.negotiation;
    assert.equal(proposer('titulaire').status, 'counter');
    const caisse = run('club().cash');
    const autre = proposer('rotation');
    assert.equal(autre.status, 'counter', 'le nouveau rôle doit obtenir sa propre contre-offre');
    assert.equal(run('club().cash'), caisse);
    const fiche = () => JSON.parse(run(`JSON.stringify(nativeModel().squad.find(p=>p.id===${JSON.stringify(id)}).renewal.negotiation)`));
    const accord = fiche();
    assert.deepEqual([accord.role, accord.years, accord.signable], ['rotation', 3, true]);
    const seuilsFiche = JSON.parse(run(`JSON.stringify(nativeModel().squad.find(p=>p.id===${JSON.stringify(id)}).renewal.roles.liste)`));
    for (const role of seuilsFiche) {
      const seuilsMoteur = JSON.parse(run(`JSON.stringify([1,2,3].map(annees=>{
        const p=player(${JSON.stringify(id)});
        return roleContratAvec(p,${JSON.stringify(role.role)},()=>reservationWage(p,'renew',annees));
      }))`));
      assert.deepEqual(role.seuils, seuilsMoteur);
    }
    run('club().cash=0');
    assert.equal(fiche().signable, false, 'la bulle ne peut plus promettre la signature');
    run(`club().cash=${caisse}`);
    assert.equal(proposer('rotation').status, 'signed');
    assert.equal(run(`club().players.find(q=>q.id===${JSON.stringify(id)}).roleContrat.role`), 'rotation');
    assert.equal(run('club().cash'), caisse - autre.fee);

    const second = run(`(() => {
      for (const q of club().players) {
        if (q.id === ${JSON.stringify(id)}) continue;
        const copie = { ...q, age: 31, salary: 100000 };
        if (![2,3].every(n=>roleContratAvec(copie,'titulaire',()=>reservationWage(copie,'renew',n))>100000)) continue;
        Object.assign(q, { age: 31, salary: 100000, contractEnd: S.season });
        q.dev.retireAge = 36;
        return q.id;
      }
      throw Error('Aucun cadre aux deux durées demandées');
    })()`);
    const duree = years => jeu.call('extend_contract', { ...offre, playerId: second, role: 'titulaire', years }).meta.negotiation;
    assert.equal(duree(3).status, 'counter');
    assert.equal(duree(2).status, 'counter');
    assert.equal(duree(3).status, 'withdrawn');
    assert.equal(run(`nativeModel().squad.find(p=>p.id===${JSON.stringify(second)}).renewal.available`), false);
  } finally { jeu.fermer(); }
});
