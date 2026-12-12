'use strict';
// Pré-contrat du club joué et place de la saison suivante (GDD calendrier-mutations § 3 règle 6) : un achat est refusé
// quand l'effectif de la saison prochaine est complet ; le pré-contrat, qui ajoute lui aussi un arrivant au 1er juillet,
// l'est avec la même raison. Avec de la place, ou un départ déjà conclu qui en libère une, il reste accepté.
// L'effectif se remplit avec de vrais pré-contrats (plafond de trois par saison relevé le temps du test), sans toucher à la capacité.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/calendrier-mutations.json');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Pré-contrat : refusé quand la saison suivante est pleine (raison des achats), accepté avec une place ou un départ prévu', { timeout: 600000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const { moisAvantFin, maxParSaison } = R.preContrats;
  try {
    creer(jeu, 102);
    R.preContrats.moisAvantFin = 12;
    R.preContrats.maxParSaison = 20;
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const run = s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };
    run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=3e7;');
    // Les fins de contrat de la saison sont prolongées : tout l'effectif compte pour la saison suivante.
    run('for (const p of club().players) if (p.contractEnd <= S.season) p.contractEnd = S.season + 2;');
    const suivante = () => lire('(()=>{const s=calIASuivante(club());return {places:s.places,n:s.n,capacite:s.capacite};})()');
    const marche = () => lire(`nativeSystems.domain('interclubMarket').project()`);
    const signer = c => jeu.brut('precontract_offer', { playerId: c.id, sellerId: c.clubId, salary: c.preContract.salary, years: 1, confirmed: true });
    const etat = () => lire('({cash:club().cash,dep:S.budgetTransferts.depense,n:S.calendrierMutations.preContrats.length,seq:S.calendrierMutations.seq,led:S.ledger.length})');

    // 1. De la place : les pré-contrats passent, chacun occupe une place (liste lue une fois, le moteur revérifie chaque commande).
    const depart = suivante();
    assert.ok(depart.places >= 2 && depart.places <= 12, 'de la place au départ : ' + JSON.stringify(depart));
    const dispo = marche().candidates.filter(c => c.preContract?.available);
    assert.ok(dispo.length > depart.places + 2, 'assez de pré-contrats possibles');
    for (let i = 0; i < depart.places; i++) {
      const r = signer(dispo[i]);
      assert.equal(r.ok, true, r.error);
      assert.equal(suivante().places, depart.places - i - 1);
    }
    const pleine = suivante();
    assert.equal(pleine.places, 0);
    assert.equal(pleine.n, pleine.capacite);
    const raison = 'Ton effectif de la saison prochaine est déjà complet (' + pleine.capacite + '/' + pleine.capacite + ' avec les arrivées prévues).';

    // 2. Plein : le marché montre la raison des achats et le pré-contrat suivant est refusé, sans rien écrire.
    const ferme = marche().candidates.find(c => c.preContract && !c.preContract.signed && c.contractEnd === lire('S.season') && c.preContract.reason === raison);
    assert.ok(ferme, 'raison écrite sur la ligne du marché');
    assert.equal(ferme.preContract.available, false);
    const suivant = dispo[depart.places], dernier = dispo[depart.places + 1];
    const avant = etat();
    const refus = signer(suivant);
    assert.equal(refus.ok, false);
    assert.equal(refus.error, raison);
    assert.deepEqual(etat(), avant, 'le refus n’écrit rien');

    // 3. Un départ déjà conclu libère une place : le pré-contrat qui remplace le partant passe, puis c'est de nouveau plein.
    const acheteur = lire('S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).id');
    const vendu = jeu.call('snapshot').squad.find(p => !p.sale.blocked && !p.sale.pending && !p.preContract);
    const montant = Math.min(200000, lire(`calIndemnite(player('${vendu.id}'),1e9)`));
    run(`S.economy.offers.push({id:'depart',playerId:'${vendu.id}',buyer:${acheteur},fee:${montant},expires:S.economy.week+1});`);
    const vente = jeu.brut('sale_answer', { offerId: 'depart', action: 'accept', confirmed: true });
    assert.equal(vente.ok, true, vente.error);
    assert.equal(suivante().places, 1, 'le départ prévu libère une place');
    assert.equal(signer(suivant).ok, true, 'le pré-contrat qui remplace un partant prévu reste accepté');
    assert.equal(suivante().places, 0);
    assert.equal(signer(dernier).error, raison, 'plus de place : refusé de nouveau');
  } finally { Object.assign(R.preContrats, { moisAvantFin, maxParSaison }); jeu.fermer(); }
});
