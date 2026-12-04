'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerDuel } = require('./helpers/duel-transfert-ancien.cjs');

test('Monde : le duel à 535 600 € sauvegardé avant le plafond peut aboutir ou être abandonné', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-duel-ancien-'));
  const demarrer = dossier => ouvrir({ dataDir: path.join(racine, dossier), testVm: true, hebdomadaire: true, deferredCommits: true });
  let jeu = demarrer('achat');
  try {
    creer(jeu);
    const cible = preparerDuel(jeu);
    assert.equal(cible.plafond, 234000);
    assert.ok(cible.plancher <= cible.plafond);
    // Deux autres dossiers du même profil, un sur la limite et un dont le palier atteint une clause.
    jeu.bridge.vm.run(`(() => {
      const etat = S.affairesTransferts, ancien = etat.affaires.a1;
      const marche = nativeSystems.domain('interclubMarket');
      const candidats = marche.project().candidates.filter(c => {
        if (!c.available || c.clause || c.age > 25 || c.clubId === ancien.clubId || c.clubId === ancien.rival.clubId) return false;
        const p = S.clubs[c.clubId].players.find(p => p.id === c.id);
        // Garder les masses salariales de ces clubs sous leur plafond lors de la sauvegarde.
        return p.salary >= 4500 && !clauseJoueur({ ...p, salary: 4500, contractEnd: S.season + 1 }, c.clubId);
      });
      const limite = candidats[0], avecClause = candidats.find(c => c.clubId !== limite.clubId);
      for (const [c, notre] of [[limite, 234000], [avecClause, 400000]]) {
        const p = S.clubs[c.clubId].players.find(p => p.id === c.id);
        p.salary = 4500;
        p.contractEnd = S.season + 1;
        if (notre === 400000) p.clauseLiberatoire = { niveau: 'basse', montant: 410000, saison: S.season, fin: p.contractEnd, club: c.clubId };
        const copie = JSON.parse(JSON.stringify(ancien));
        Object.assign(copie, { id: 'a' + etat.suivant++, playerId: p.id, clubId: c.clubId, nom: p.name, poste: p.pos, age: p.age });
        copie.rival.notre = notre;
        copie.rival.offre = copie.rival.transfert.fee = Math.round(notre * 1.08);
        for (const e of copie.echanges) e.montant = notre;
        etat.affaires[copie.id] = copie;
      }
    })()`);
    jeu.call('save');
    jeu.fermer();
    const profilRetrait = path.join(racine, 'retrait', 'PrototypeGodot');
    fs.mkdirSync(profilRetrait, { recursive: true });
    fs.copyFileSync(path.join(racine, 'achat', 'PrototypeGodot', 'donnees.json'), path.join(profilRetrait, 'donnees.json'));

    jeu = demarrer('achat');
    const params = { id: 'a1' };
    const modele = jeu.call('snapshot');
    assert.equal(modele.meta.recoveryRequired, false, modele.meta.profileError);
    const dossier = modele.clubLife.affairesTransferts.affaires.find(a => a.id === params.id);
    const caisses = () => JSON.parse(jeu.bridge.vm.run(`JSON.stringify([club().cash, S.clubs[${cible.sellerId}].cash])`));
    const [acheteur, vendeur] = caisses();
    const accord = jeu.call('affaire_accepter_demande', params).meta.affaire;
    assert.equal(dossier.club.demandeMin, cible.plafond, 'le prix présenté correspond au prix accepté');
    assert.equal(accord.indemnite, cible.plafond);
    assert.deepEqual(accord.echanges.slice(0, 2).map(e => e.montant), [535600, 535600]);
    const devis = jeu.call('affaire_devis_contrat', params).meta.devis;
    const contrat = jeu.call('affaire_contrat', { ...params, salaire: devis.paliers.at(-1).salaire, saisons: devis.saisons[0] });
    assert.equal(contrat.meta.affaire.etape, 4);
    const signature = jeu.call('affaire_signer', params);
    assert.equal(signature.meta.affaire.statut, 'conclu');
    assert.equal(signature.meta.interclubTransfer.fee, cible.plafond);
    assert.deepEqual(caisses(), [acheteur - cible.plafond, vendeur + cible.plafond]);
    jeu.fermer();

    jeu = demarrer('retrait');
    const dossiers = jeu.call('snapshot').clubLife.affairesTransferts.affaires;
    const auPlafond = dossiers.find(a => a.id === 'a2');
    // Attente validée par le directeur (04/12) : au plafond, le prix déjà accepté tient et le rival hors plafond est écarté.
    assert.deepEqual({ etape: auPlafond.etape, indemnite: auPlafond.indemnite, rival: auPlafond.rival?.statut, demandeMin: auPlafond.club.demandeMin },
      { etape: 3, indemnite: 234000, rival: 'ecarte', demandeMin: null }, 'au plafond, le prix déjà accepté tient');
    const sousClause = dossiers.find(a => a.id === 'a3');
    assert.equal(sousClause.rival?.statut, 'en_lice', 'la clause laisse un palier accessible');
    assert.equal(sousClause.rival.montants.leger, 410000);
    assert.equal(sousClause.rival.refus.leger, null);
    assert.equal(jeu.call('affaire_abandonner', params).meta.affaire.statut, 'abandonne');
    assert.deepEqual(caisses(), [acheteur, vendeur], 'le retrait ne débite aucun des deux clubs');
    const neuve = jeu.brut('affaire_offre', { playerId: cible.playerId, sellerId: cible.sellerId, fee: 535600 });
    assert.equal(neuve.ok, false);
    assert.match(neuve.error, /plafond.*indemnit/iu);
    assert.equal(jeu.call('affaire_devis_contrat', { id: 'a2' }).meta.devis.indemnite, 234000, 'contrat ouvert au prix déjà accepté');
    assert.equal(jeu.call('affaire_surencherir', { id: 'a3', palier: 'leger' }).meta.affaire.indemnite, 410000);
  } finally {
    jeu.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
