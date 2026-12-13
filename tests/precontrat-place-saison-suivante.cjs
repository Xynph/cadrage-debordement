'use strict';
// Pré-contrat du club joué et place de la saison suivante (GDD calendrier-mutations § 3 règle 6) : un achat est refusé
// quand l'effectif de la saison prochaine est complet ; le pré-contrat, qui ajoute lui aussi un arrivant au 1er juillet,
// l'est avec la même raison. Avec de la place, ou un départ déjà conclu qui en libère une, il reste accepté.
// L'effectif se remplit avec de vrais pré-contrats (plafond de trois par saison relevé le temps du test), sans toucher à la capacité.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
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

// Rejeu du journal au chargement : un pré-contrat accepté AVANT le contrôle de place (carrière existante) doit être rejoué tel
// quel ; le contrôle ne vaut que pour une décision neuve. La ligne est écrite avec le drapeau de rejeu posé, comme le ferait
// l'ancien moteur qui n'avait pas ce contrôle (même effet : accepté avec une saison suivante pleine).
test('Pré-contrat accepté avant le contrôle de place : repris tel quel au rechargement du journal', { timeout: 600000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-precontrat-'));
  const copie = path.join(racine, 'copie');
  const ouvrirPartie = dataDir => ouvrir({ dataDir, journal: true, savePolicy: 'mois', testVm: true, leanModel: true, hebdomadaire: true });
  const { moisAvantFin } = R.preContrats;
  let jeu;
  try {
    R.preContrats.moisAvantFin = 12;
    jeu = ouvrirPartie(path.join(racine, 'jeu'));
    creer(jeu, 102);
    const { run } = jeu.bridge.vm;
    const lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=3e7;');
    const c = lire(`nativeSystems.domain('interclubMarket').project()`).candidates.find(x => x.preContract?.available);
    assert.ok(c, 'un pré-contrat possible');
    // Effectif de la saison suivante plein : contrats prolongés et joueurs d'autres clubs versés à l'effectif (profil sauvegardé).
    run(`for (const p of club().players) if (p.contractEnd <= S.season) p.contractEnd = S.season + 2;
      let manque = calIASuivante(club()).places;
      for (const c of S.clubs) { if (c.id === S.club) continue; while (manque > 0 && c.players.length > 40) { const q = c.players.pop(); q.contractEnd = S.season + 2; club().players.push(q); manque--; } }`);
    const suivante = () => lire('(()=>{const s=calIASuivante(club());return {places:s.places,n:s.n,capacite:s.capacite};})()');
    assert.equal(suivante().places, 0, 'saison suivante pleine avant le pré-contrat');
    jeu.call('save');
    // Ouvert pour le moteur d'avant le contrôle : drapeau de rejeu posé le temps de la commande.
    run('globalThis.nativeJournalReplay = true;');
    const salaire = Math.max(c.preContract.salary || 0, 1000);
    const r = jeu.brut('precontract_offer', { playerId: c.id, sellerId: c.clubId, salary: salaire, years: 1, confirmed: true });
    run('delete globalThis.nativeJournalReplay;');
    assert.equal(r.ok, true, r.error);
    assert.equal(suivante().places, -1);
    // Le journal est copié avant la fermeture, puis rejoué au chargement.
    fs.cpSync(path.join(racine, 'jeu'), copie, { recursive: true });
    fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu.fermer(); jeu = undefined;
    jeu = ouvrirPartie(copie);
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.alert, notice.replayed, notice.total], [false, 1, 1], notice.text);
    assert.equal(JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.calendrierMutations.preContrats.filter(x=>x.sens==='arrivee'&&x.etat==='signe'&&x.playerId===${JSON.stringify(c.id)}).length)`)), 1);
  } finally { R.preContrats.moisAvantFin = moisAvantFin; jeu?.fermer(); fs.rmSync(racine, { recursive: true, force: true }); }
});
