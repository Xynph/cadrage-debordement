'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');

test('Monde : une contre-offre manuelle plafonnée ne bloque ni la sauvegarde ni la rentrée', () => {
  const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true, savePolicy: 'mois' };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    cloreSaison(run);
    jeu.regler(jeu.call('set_delegation', { key: 'contracts', enabled: false }));
    const id = run(`(() => {
      const c = club();
      const p = c.players.slice().sort((a, b) => a.rating - b.rating)
        .find(q => q.age > 21 && nativeSystems.domain('roleContrat').attendu(q) === 'appoint');
      if (!p) throw Error('Joueur d’appoint attendu dans l’effectif');
      Object.assign(p, { age: 31, salary: 100000, contractEnd: S.season });
      p.dev.retireAge = 35;
      c.cash = 10000000;
      if (!relationsActive() || careerContractYears(p) !== 3 ||
          roleContratAvec(p, 'titulaire', () => reservationWage(p, 'renew', 3)) <= 100000) {
        throw Error('La fixture doit permettre trois saisons avec un seuil au-dessus du plafond');
      }
      return p.id;
    })()`);
    const joueur = JSON.stringify(id);
    const reponse = jeu.brut('extend_contract', {
      playerId: id, salary: 100000, years: 3, confirmed: true, role: 'titulaire',
    });
    const contreOffre = run(`S.economy.talks[talkKey(${joueur}, 'renew')]?.acceptedSalary ?? null`);
    const journal = run(`S.economy.relationLog?.find(e => e.playerId === ${joueur})?.minimum ?? null`);
    const bascule = jeu.brut('next_season', { confirmed: true });

    assert.equal(bascule.ok, true, `Saison suivante : ${bascule.error} (contre-offre : ${contreOffre}, journal : ${journal})`);
    assert.equal(reponse.ok, true, reponse.error);
    assert.equal(reponse.model.meta.negotiation.status, 'counter');
    assert.ok(reponse.model.meta.autosave.pending > 0);
    assert.equal(contreOffre, 100000);
    assert.equal(journal, 100000);
    assert.equal(run('S.season'), 2);
    jeu.call('save');
    jeu.bridge.close();
    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    reprise.call('snapshot');
    const relire = reprise.bridge.vm.run;
    assert.equal(relire('S.season'), 2, 'la sauvegarde de la rentrée se recharge');
    assert.doesNotThrow(() => relire('validateCareer(S)'));

    // Une ancienne contre-offre se signe au plafond, avec la prime prévue.
    const confirmation = JSON.parse(relire(`JSON.stringify((() => {
      const p = club().players[0];
      // Cette ancienne contre-offre reste finançable au moment de la confirmation.
      for (const q of club().players) if (q !== p) q.salary = budgetPlancherHebdo();
      p.age = 31;
      p.dev.retireAge = 35;
      p.contractEnd = S.season;
      const key = talkKey(p.id, 'renew');
      const avant = [p.salary, p.contractEnd, club().cash], prime = contractFee(p, 'renew');
      S.economy.talks[key] = { id: p.id, kind: 'renew', week: S.economy.week, attempts: 1,
        years: 2, salary: 100000, acceptedSalary: 110000, status: 'counter', message: '',
        end: S.season + 1, fee: contractFee(p, 'renew') };
      try {
        const signe = confirmContract(key);
        return { signe, avant, apres: [p.salary, p.contractEnd, club().cash], prime };
      } finally {
        delete S.economy.talks[key];
      }
    })())`));
    assert.equal(confirmation.signe, true);
    assert.deepEqual(confirmation.apres, [100000, 3, confirmation.avant[2] - confirmation.prime]);
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});
