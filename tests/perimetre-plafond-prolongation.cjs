'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le Bureau peut mandater au plafond et le libre conserve sa demande externe', () => {
  const options = { hebdomadaire: true, leanModel: true, testVm: true, journal: true, savePolicy: 'mois' };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu, 0);
    const { run } = jeu.bridge.vm;
    const cadre = run(`(() => {
      const c = club();
      c.cash = 10000000;
      for (const q of c.players) q.salary = 1000;
      const p = c.players.find(q => reservationWage({ ...q, age: 31, salary: 100000 }, 'renew', 3) > 100000);
      if (!p) throw Error('Aucun cadre au seuil attendu');
      Object.assign(p, { salary: 100000, age: 31, contractEnd: S.season });
      p.dev.retireAge = 35;
      p.dev.seasonStart = p.rating - 3;
      if (reservationWage(p, 'renew', 3) <= 100000) throw Error('Seuil du cadre insuffisant');
      return p.id;
    })()`);
    const devis = JSON.parse(run(`JSON.stringify(CDAgentsV71.quote(S, ${JSON.stringify(cadre)}, 3, 'equilibre',
      { reservation: reservationWage, fee: contractFee }))`));
    const libre = JSON.parse(run(`JSON.stringify((() => {
      const role = 'titulaire';
      S.startingSalaries.calage[budgetLigue(S.club)] = 10;
      // Un libre ne demande pas plus que ses pairs (libresCredibles) : ils sont ici au maximum, sa demande le dépasse encore.
      for (const c of S.clubs) if (c.id !== S.club) for (const p of c.players) p.salary = CONTRACT_MAX_WEEKLY_WAGE;
      for (const p of S.market) {
        const copie = { ...p, age: 32, rating: 99, dev: { ...p.dev, potential: 99, retireAge: 36 } };
        const seuil = roleContratAvec(copie,role,()=>reservationWage(copie,'recruit',3));
        if (seuil <= 100000) continue;
        Object.assign(p, { rating: 99, age: 32, dev: copie.dev });
        return {id:p.id, seuil, role};
      }
      throw Error('Aucun libre au seuil attendu');
    })())`));
    const offre = { playerId: libre.id, salary: 100000, years: 3, confirmed: true, role: libre.role };
    const reponse = jeu.call('recruit', offre).meta.negotiation;
    assert.deepEqual({ devis: devis?.wage, libre: reponse.salary, statut: reponse.status },
      { devis: 100000, libre: libre.seuil, statut: 'counter' });
    assert.match(reponse.message.replace(/\s/g, ''), new RegExp(String(libre.seuil) + '€'));
    const context = JSON.parse(run('JSON.stringify({season:S.season,week:S.round,club:S.club})'));
    jeu.call('agent_negotiate', { id: cadre, years: 3, policy: 'equilibre', context });
    const cle = run(`talkKey(${JSON.stringify(cadre)}, 'renew')`);
    const talk = JSON.parse(run(`JSON.stringify(S.economy.talks[${JSON.stringify(cle)}])`));
    assert.equal(talk.status, 'counter');
    assert.equal(talk.acceptedSalary, 100000);
    jeu.call('agent_confirm', { key: cle, wage: 100000, years: 3, fee: talk.fee, confirmed: true, context });
    assert.equal(run(`club().players.find(p=>p.id === ${JSON.stringify(cadre)}).contractEnd`), 3);
    assert.doesNotThrow(() => run('validateCareer(S)'));
    jeu.call('save');
    jeu.bridge.close();
    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    reprise.call('snapshot');
    const message = reprise.bridge.vm.run(`S.economy.talks[talkKey(${JSON.stringify(libre.id)},'recruit')].message`);
    assert.match(message.replace(/\s/g, ''), new RegExp(String(libre.seuil) + '€'));
    const projection = reprise.bridge.vm.run(`nativeModel().market.find(p=>p.id===${JSON.stringify(libre.id)}).negotiation.salary`);
    assert.equal(projection, libre.seuil);
    const fenetre = reprise.bridge.vm.run(`openContract(${JSON.stringify(libre.id)},'recruit');modal`);
    assert.doesNotMatch(fenetre, /Accepter la contre-proposition|Accord proposé/);
    assert.match(fenetre.replace(/\s/g, ''), new RegExp(String(libre.seuil) + '€'));
    assert.notEqual(reprise.call('recruit', offre).meta.negotiation.status, 'signed');
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});
