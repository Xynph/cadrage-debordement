'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('L’accord rouvert avant juillet porte l’échéance signée pour trois saisons', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-accord-echeance-'));
  const demarrer = () => ouvrir({ dataDir, testVm: true, hebdomadaire: true });
  const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
  let jeu = demarrer();
  try {
    creer(jeu);
    // Recrue chère et jeune : au club géré ici elle refuse (vedettes-petits-clubs.cjs) ; hors sujet, neutralisé.
    jeu.bridge.vm.run("vedetteRefus=()=>''");
    const cible = lire(jeu, `(() => {
      club().cash = 3e7;
      S.budgetTransferts.enveloppe = 8e6;
      const domaine = nativeSystems.domain('interclubMarket');
      const p = domaine.project().candidates.find(c => !c.releaseReason && !c.clause && c.fee >= 300000 && c.fee <= 2000000 && c.contractEnd === S.season + 1 && c.age <= 25);
      const d = domaine.devisVendeur(p.id, p.clubId);
      return { args: { playerId: p.id, sellerId: p.clubId }, frais: d.plancher, source: p.contractEnd };
    })()`);
    jeu.call('save');
    const offre = jeu.call('affaire_offre', { ...cible.args, fee: cible.frais }).meta.affaire;
    const id = offre.id;
    const devis = jeu.call('affaire_devis_contrat', { id }).meta.devis;
    assert.ok(devis.saisons.includes(3));
    const salaire = devis.agent.demande.salaire;
    const contrat = jeu.call('affaire_contrat', { id, salaire, saisons: 3 }).meta.affaire;
    if (contrat.etape < 4) {
      const suite = jeu.call('affaire_contrat', { id, salaire: contrat.agent.demande.salaire, saisons: 3 }).meta.affaire;
      assert.equal(suite.etape, 4);
    }
    const signe = jeu.call('affaire_signer', { id });
    assert.equal(signe.meta.interclubTransfer.deferred, true);
    const fin = lire(jeu, `S.venteJoueurs.accords.find(a => a.playerId === ${JSON.stringify(cible.args.playerId)}).fin`);
    assert.equal(fin, lire(jeu, 'S.season + 3'));
    assert.notEqual(fin, cible.source);
    jeu.fermer();
    jeu = demarrer();
    const chercher = m => m.clubLife.affairesTransferts.affaires.find(a => a.id === id);
    const repris = chercher(jeu.call('snapshot'));
    assert.equal(repris.joueur.contratFin, cible.source, 'le joueur est toujours sous son contrat source');
    assert.equal(repris.accord.fin, fin, 'l’échéance signée est disponible au récapitulatif');
    // Version ancienne : le mouvement différé avait déjà conservé l’échéance.
    jeu.bridge.vm.run(`delete S.affairesTransferts.affaires[${JSON.stringify(id)}].accord.fin`);
    jeu.call('save');
    jeu.fermer();
    jeu = demarrer();
    assert.equal(chercher(jeu.call('snapshot')).accord.fin, fin);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
