'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const initiale = JSON.parse(run(`JSON.stringify((()=>{
    const p = club().players.find(p => !venteGarde(p) && !calRaisonRetraite(p) && p.contractEnd > S.season);
    p.salary = 2000;
    p.contractEnd = S.season + 1;
    const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && calIASuivante(c).places > 0);
    acheteur.cash = 30e6;
    const offre = {id: 'paliers-plafond', playerId: p.id, buyer: acheteur.id, fee: 96000, expires: S.economy.week + 1};
    S.economy.offers = [offre];
    return offre;
  })())`));
  jeu.call('save');
  const vue = JSON.parse(run('JSON.stringify(venteVue().offers[0])'));
  const reponse = jeu.brut('sale_answer', { offerId: initiale.id, action: 'counter', percent: 10 });
  const apres = JSON.parse(run('JSON.stringify(S.economy.offers)'));
  assert.deepEqual({ paliers: vue.counter.availablePercents, ok: reponse.ok, offres: apres },
    { paliers: [5], ok: false, offres: [initiale] }, 'seul +5 % reste possible ; un envoi direct de +10 % garde l’offre');
  assert.match(reponse.error, /plafond.*indemnit/iu);
  const dossier = JSON.parse(run("JSON.stringify(nativeSystems.domain('affairesTransferts').project().affaires.find(a => a.id === 'v:paliers-plafond'))"));
  assert.equal(dossier.statut, 'a_traiter');
  assert.equal(dossier.propositions.n, 0);
  assert.equal(jeu.call('sale_answer', { offerId: initiale.id, action: 'accept', confirmed: true }).meta.saleAnswer.fee, initiale.fee);
  console.log('Relance illicite refusée, offre initiale intacte et acceptée.');
} finally { jeu.fermer(); }
