'use strict';
// Pré-contrat du club joué et place de la saison suivante (GDD calendrier-mutations § 3 règle 6) : un achat est refusé
// quand l'effectif de la saison prochaine est complet ; le pré-contrat, qui ajoute lui aussi un arrivant au 1er juillet,
// l'est avec la même raison. Avec de la place, ou un départ déjà conclu qui en libère une, il reste accepté.
// Effectif rempli par de vrais achats (commande interclub_transfer), sans toucher à la capacité.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/calendrier-mutations.json');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Pré-contrat : refusé quand la saison suivante est pleine (raison des achats), accepté avec une place ou un départ prévu', { timeout: 600000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const moisAvantFin = R.preContrats.moisAvantFin;
  try {
    creer(jeu, 102);
    R.preContrats.moisAvantFin = 12;
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const run = s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };
    run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=3e7;');
    // Les fins de contrat de la saison sont prolongées : tout l'effectif compte pour la saison suivante.
    run('for (const p of club().players) if (p.contractEnd <= S.season) p.contractEnd = S.season + 2;');
    const suivante = () => lire('(()=>{const s=calIASuivante(club());return {places:s.places,n:s.n,capacite:s.capacite};})()');
    const marche = () => lire(`nativeSystems.domain('interclubMarket').project()`);
    const preContrat = () => {
      const c = marche().candidates.find(x => x.preContract?.available);
      assert.ok(c, 'un pré-contrat est possible');
      return jeu.brut('precontract_offer', { playerId: c.id, sellerId: c.clubId, salary: c.preContract.salary, years: 1, confirmed: true });
    };
    const etat = () => lire('({cash:club().cash,dep:S.budgetTransferts.depense,n:S.calendrierMutations.preContrats.length,seq:S.calendrierMutations.seq,led:S.ledger.length})');

    // 1. De la place : le pré-contrat passe et occupe une place.
    const depart = suivante();
    assert.ok(depart.places >= 2, 'de la place au départ : ' + JSON.stringify(depart));
    assert.equal(preContrat().ok, true);
    assert.equal(suivante().places, depart.places - 1);

    // 2. Effectif rempli par de vrais achats jusqu'à leur refus « complet ».
    for (let i = 0; i < 30 && suivante().places > 0; i++) {
      const m = marche();
      const c = m.candidates.filter(x => x.available && x.contractEnd > lire('S.season') && x.fee <= 500000).sort((a, b) => a.fee - b.fee || (a.id < b.id ? -1 : 1))[0];
      assert.ok(c, 'un achat est possible tant qu’il reste une place');
      const r = jeu.brut('interclub_transfer', { playerId: c.id, sellerId: c.clubId, fee: c.fee, salary: c.salary, sourceSalary: c.sourceSalary, contractEnd: c.contractEnd, context: m.context, confirmed: true });
      assert.equal(r.ok, true, r.error);
    }
    const pleine = suivante();
    assert.equal(pleine.places, 0);
    assert.equal(pleine.n, pleine.capacite);
    const raison = 'Ton effectif de la saison prochaine est déjà complet (' + pleine.capacite + '/' + pleine.capacite + ' avec les arrivées prévues).';

    // 3. Plein : le marché montre la raison des achats et le pré-contrat est refusé, sans rien écrire.
    const ferme = marche().candidates.find(c => c.preContract && !c.preContract.signed && c.contractEnd === lire('S.season') && c.preContract.reason === raison);
    assert.ok(ferme, 'raison écrite sur la ligne du marché');
    assert.equal(ferme.preContract.available, false);
    const avant = etat();
    const refus = jeu.brut('precontract_offer', { playerId: ferme.id, sellerId: ferme.clubId, salary: 100000, years: 1, confirmed: true });
    assert.equal(refus.ok, false);
    assert.equal(refus.error, raison);
    assert.deepEqual(etat(), avant, 'le refus n’écrit rien');

    // 4. Un départ déjà conclu libère une place : le pré-contrat repasse, puis la saison suivante est de nouveau pleine.
    const acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id');
    const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract);
    const montant = Math.min(200000, lire(`calIndemnite(player('${vendu.id}'),1e9)`));
    run(`S.economy.offers.push({id:'depart',playerId:'${vendu.id}',buyer:${acheteur},fee:${montant},expires:S.economy.week+1});`);
    const vente = jeu.brut('sale_answer', { offerId: 'depart', action: 'accept', confirmed: true });
    assert.equal(vente.ok, true, vente.error);
    assert.equal(suivante().places, 1, 'le départ prévu libère une place');
    assert.equal(preContrat().ok, true, 'le pré-contrat qui remplace un partant prévu reste accepté');
    assert.equal(suivante().places, 0);
    const encore = marche().candidates.find(c => c.preContract && !c.preContract.signed && c.contractEnd === lire('S.season') && c.preContract.reason === raison);
    assert.ok(encore, 'plus de place : la raison revient sur le marché');
    assert.equal(jeu.brut('precontract_offer', { playerId: encore.id, sellerId: encore.clubId, salary: 100000, years: 1, confirmed: true }).error, raison);
  } finally { R.preContrats.moisAvantFin = moisAvantFin; jeu.fermer(); }
});
