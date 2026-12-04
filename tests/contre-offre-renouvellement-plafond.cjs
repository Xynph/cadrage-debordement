'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' };

test('Monde : la contre-offre à 100 000 € se signe et la rentrée se recharge', () => {
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    jeu.call('set_delegation', { key: 'contracts', enabled: false });
    const id = run(`(() => {
      const c = club();
      const p = c.players.slice().sort((a, b) => a.rating - b.rating)
        .find(q => q.age > 21 && nativeSystems.domain('roleContrat').attendu(q) === 'appoint' && !roleContratRefus(q, 'appoint'));
      if (!p) throw Error('Joueur d’appoint attendu dans l’effectif');
      // L'effectif laisse la marge nécessaire à la signature au plafond individuel.
      for (const q of c.players) if (q !== p) q.salary = budgetPlancherHebdo();
      Object.assign(p, { age: 31, salary: 80000, contractEnd: S.season });
      p.dev.retireAge = 35;
      c.cash = 10000000;
      return p.id;
    })()`);
    const joueur = JSON.stringify(id);
    const athlete = `club().players.find(p => p.id === ${joueur})`;
    const cle = `talkKey(${joueur}, 'renew')`;
    const offre = { playerId: id, salary: 100000, confirmed: true };
    const premiere = jeu.call('extend_contract', { ...offre, years: 2, role: 'appoint' });
    assert.equal(premiere.meta.negotiation.status, 'signed');
    assert.ok(premiere.meta.autosave.pending > 0, 'la signature est journalisée');
    assert.equal(run(`${athlete}.salary`), 100000);
    assert.equal(run(`${athlete}.contractEnd`), 2);
    assert.equal(run('Boolean(nextMatch())'), false, 'pas de match du club à simuler en préparation');
    const semaine = run('S.economy.week');
    run('finishRound()');
    assert.equal(run('S.economy.week'), semaine + 1);
    assert.ok(run(`roleContratAvec(${athlete}, 'titulaire', () => reservationWage(${athlete}, 'renew', 3)) > 100000`));

    const conditions = { ...offre, years: 3, role: 'titulaire' };
    const reponse = jeu.call('extend_contract', conditions);
    assert.equal(reponse.meta.negotiation.status, 'counter');
    assert.equal(reponse.meta.negotiation.salary, 100000);
    assert.equal(run(`S.economy.talks[${cle}].acceptedSalary`), 100000);
    assert.equal(run(`S.economy.relationLog.find(e => e.playerId === ${joueur}).minimum`), 100000);
    assert.ok(run('S.economy.relationLog.every(e => e.amount <= 100000 && e.minimum <= 100000)'));
    jeu.regler(reponse);
    const signature = jeu.call('extend_contract', conditions);
    assert.equal(signature.meta.negotiation.status, 'signed', 'le manager peut reprendre la contre-offre');
    assert.equal(run(`${athlete}.contractEnd`), 3);
    cloreSaison(run);
    jeu.call('next_season', { confirmed: true });
    assert.equal(run('S.season'), 2);
    jeu.call('save');
    jeu.bridge.close();
    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    reprise.call('snapshot');
    const relire = reprise.bridge.vm.run;
    assert.equal(relire('S.season'), 2);
    assert.equal(relire(`${athlete}.salary`), 100000);
    assert.doesNotThrow(() => relire('validateCareer(S)'));

    const confirmation = JSON.parse(relire(`JSON.stringify((() => {
      const p = ${athlete};
      const key = talkKey(p.id, 'renew');
      const caisse = club().cash, prime = contractFee(p, 'renew');
      S.economy.talks[key] = { id: p.id, kind: 'renew', week: S.economy.week, attempts: 1,
        years: 3, salary: 100000, acceptedSalary: 110000, status: 'counter', message: '',
        end: S.season + 2, fee: prime };
      try {
        const signe = confirmContract(key);
        return { signe, salaire: p.salary, fin: p.contractEnd, depense: caisse - club().cash, prime };
      } finally {
        delete S.economy.talks[key];
      }
    })())`));
    assert.deepEqual(confirmation, { signe: true, salaire: 100000, fin: 4, depense: confirmation.prime, prime: confirmation.prime });
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});

test('Monde : le staff laisse au manager le dossier ouvert au plafond', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    jeu.call('set_delegation', { key: 'contracts', enabled: false });
    const id = run(`(() => {
      const c = club();
      const p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
      for (const q of c.players) { q.contractEnd = S.season + 1; q.salary = 1000; }
      c.cash = 10000000;
      Object.assign(p, { age: 31, salary: 100000, contractEnd: S.season });
      p.dev.retireAge = 36;
      p.dev.minutes = 700;
      p.dev.appearances = 10;
      p.dev.seasonStart = p.rating - 3;
      c.played = 10;
      c.won = 5;
      if (reservationWage(p, 'renew', 3) <= 100000) throw Error('Seuil brut supérieur au plafond attendu');
      if (!dsContratsCandidats(dsContratsBureau()).some(q => q.id === p.id)) throw Error('Dossier candidat attendu');
      return p.id;
    })()`);
    const joueur = JSON.stringify(id);
    const contre = jeu.call('extend_contract', { playerId: id, salary: 100000, years: 3, confirmed: true });
    assert.equal(contre.meta.negotiation.status, 'counter');
    assert.ok(jeu.call('set_delegation', { key: 'contracts', enabled: true }).meta.autosave.pending > 0);
    assert.equal(run('dsContratsTrancher(false)'), 0);
    assert.equal(run(`S.economy.talks[talkKey(${joueur}, 'renew')].status`), 'counter');
  } finally {
    jeu.fermer();
  }
});
