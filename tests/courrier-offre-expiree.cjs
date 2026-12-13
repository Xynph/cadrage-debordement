'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Le courrier d’une offre expirée retrouve son dossier après rechargement', () => {
  const options = { testVm: true, deferredCommits: true };
  const jeu = ouvrir(options);
  let recharge;
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    const offre = JSON.parse(vm.run(`JSON.stringify((() => {
      const p = club().players.find(x => x.dev), b = S.clubs.find(c => c.id !== S.club);
      const o = { id: 'courrier-a', playerId: p.id, buyer: b.id, fee: 123000, expires: S.economy.week };
      S.economy.offers = [o];
      const date = CDWorldCareer.calendarToday(S), courrier = nativeSystems.domain('clubMail');
      courrier.recevoir(S, date);
      courrier.recevoir(S, new Date(Date.parse(date + 'T00:00:00Z') + 86400000).toISOString().slice(0, 10));
      return o;
    })())`));
    const id = 'v:' + offre.id;
    const initial = jeu.call('snapshot');
    const courrier = initial.clubLife.clubMail.mails.find(m => m.affaireId === id);
    assert.ok(courrier, 'offre annoncée par le vrai moteur de courrier');
    assert.equal(initial.clubLife.affairesTransferts.affaires.find(a => a.id === id)?.statut, 'a_traiter');
    vm.run(`S.economy.week++;
      S.economy.offers = [{ ...S.economy.offers[0], id: 'courrier-b', playerId: club().players.find(p => p.id !== ${JSON.stringify(offre.playerId)}).id, expires: S.economy.week }];`);
    jeu.call('save');
    jeu.bridge.close();
    recharge = ouvrir({ ...options, dataDir: jeu.dataDir });
    const model = recharge.call('snapshot');
    const dossiers = model.clubLife.affairesTransferts.affaires;
    assert.deepEqual(model.sales.offers.map(o => o.id), ['courrier-b'], 'une seule autre offre est ouverte');
    assert.equal(model.clubLife.clubMail.mails.find(m => m.id === courrier.id)?.affaireId, id);
    const dossier = dossiers.find(a => a.id === id);
    assert.ok(dossier, 'le clic du courrier doit retrouver son identifiant exact');
    assert.equal(dossier.statut, 'abandonne');
    assert.equal(dossier.joueur.id, offre.playerId);
    assert.equal(dossier.club.id, offre.buyer);
    assert.equal(dossier.echanges[0].montant, offre.fee);
  } finally {
    recharge?.fermer();
    jeu.fermer();
  }
});
