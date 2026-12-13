'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function section(page, fonction) {
  const fichier = path.join(__dirname, '../native/godot/ui/immersive08', 'transfert_' + page + '.gd');
  return fs.readFileSync(fichier, 'utf8').split('static func ' + fonction + '(')[1].split('static func ')[0];
}

function echeanceAffichee(affaire) {
  const contrat = section('accord', '_contrat');
  const source = contrat.match(/var fin[^\n]*?= (\w+)\.get\("([^"]+)"\)/);
  assert.ok(source, 'source de l’échéance dans la ligne Contrat');
  const texte = contrat.match(/if conclu and fin != null: T\.texte\([^\n]*?, "([^"]+)" \+ G\.contract_year\(fin\)/);
  assert.ok(texte, 'libellé de l’échéance du contrat conclu');
  return texte[1] + (2026 + affaire[source[1]][source[2]]);
}

// Arguments des libellés, lus dans la branche « conclue » de la vraie page.
function montantsAffiches(accord) {
  const budget = section('vente', '_budget');
  const conclue = budget.split('if etat == "conclue":')[1].split('elif')[0];
  const champs = Object.fromEntries(Array.from(conclue.matchAll(/(\w+) = accord\.get\("([^"]+)"\)/g), m => [m[1], m[2]]));
  const montants = {};
  for (const ligne of budget.split('\n')) {
    const libelle = ligne.match(/T\.argent\((\w+)\).*\.name = "Transfert_vente_budget_(avant|apres|delta)"/);
    if (!libelle) continue;
    const [, variable, nom] = libelle;
    assert.ok(champs[variable], 'la page rouverte doit lire le montant ' + nom + ' dans l’accord');
    if (nom === 'delta') assert.match(ligne, /"▲ " \+ T\.argent\(/);
    const valeur = accord[champs[variable]];
    if (valeur == null && nom === 'avant') {
      assert.match(ligne, /if ancien != null: T\.chiffre_barre/);
    } else {
      montants[nom] = valeur;
    }
  }
  return montants;
}

test('Libellés du contrat et du budget en rouvrant les accords conclus', async t => {
  const options = { testVm: true, hebdomadaire: true, leanModel: true };
  const jeu = ouvrir(options);
  let reprise;
  try {
    creer(jeu);
    const lire = expression => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
    // La recrue visée refuserait ce club (vedettes-petits-clubs.cjs) ; hors sujet, neutralisé.
    jeu.bridge.vm.run("vedetteRefus = () => ''");
    const cible = lire(`(() => {
      club().cash = 3e7;
      budgetTransfertsEtat(true).enveloppe = 8e6;
      const domaine = nativeSystems.domain('interclubMarket');
      const p = domaine.project().candidates.find(c => !c.releaseReason && !c.clause && c.fee >= 300000 &&
        c.fee <= 2000000 && c.contractEnd === S.season + 1 && c.age <= 25);
      return { playerId: p.id, sellerId: p.clubId, fee: domaine.devisVendeur(p.id, p.clubId).plancher };
    })()`);
    const { id } = jeu.call('affaire_offre', cible).meta.affaire;
    const devis = jeu.call('affaire_devis_contrat', { id }).meta.devis;
    const proposer = salaire => jeu.call('affaire_contrat', { id, salaire, saisons: 3 }).meta.affaire;
    let contrat = proposer(devis.agent.demande.salaire);
    if (contrat.etape < 4) contrat = proposer(contrat.agent.demande.salaire);
    assert.equal(contrat.etape, 4);
    jeu.call('affaire_signer', { id });

    jeu.bridge.vm.run(`{
      const p = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p));
      const b = S.clubs.find(c => c.id !== S.club && calIASuivante(c).places > 0);
      b.cash = Math.max(b.cash, 3e6);
      S.economy.offers.push({ id: 'libelles', playerId: p.id, buyer: b.id, fee: calIndemnite(p, 50000), expires: S.economy.week + 1 });
      S.budgetTransferts.enveloppe = S.budgetTransferts.depense + 500000;
    }`);
    const avant = jeu.call('save').finance.transferBudget.disponible;
    const vente = jeu.call('sale_answer', { offerId: 'libelles', action: 'accept', confirmed: true });
    const delta = vente.meta.saleAnswer.budgetReturn, apres = vente.finance.transferBudget.disponible;
    assert.ok(delta > 0);
    assert.equal(apres - avant, delta);
    jeu.bridge.vm.run('S.budgetTransferts.depense += 1000');
    jeu.call('save');
    jeu.bridge.close();
    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    const modele = reprise.call('snapshot');
    const affaire = cle => modele.clubLife.affairesTransferts.affaires.find(a => a.id === cle);
    await t.test('échéance du contrat signé', () => {
      const achat = affaire(id);
      assert.notEqual(achat.joueur.contratFin, achat.accord.fin);
      assert.equal(echeanceAffichee(achat), 'jusqu’en ' + (2026 + modele.meta.season + 3));
    });
    await t.test('soldes de vente au jour de la signature', () => {
      assert.equal(modele.finance.transferBudget.disponible, apres - 1000);
      assert.deepEqual(montantsAffiches(affaire('v:libelles').accord), { avant, apres, delta });
    });
  } finally {
    reprise?.fermer();
    jeu.fermer();
  }
});
