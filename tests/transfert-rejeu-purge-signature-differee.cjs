'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le lot : 60 dossiers, le plus ancien est signé pour une arrivée différée (1er juillet), puis un 61e
// dossier est ouvert le même jour. L'ancien moteur supprimait alors le dossier signé (purge des dossiers finis) et
// n'annonçait jamais cette signature. Le rejeu doit purger de même ; une carrière neuve garde la règle du lot.
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-purge-signature-'));
const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, journal: true, savePolicy: 'mois' });
const origine = demarrer('origine');
try {
  creer(origine);
  const { run } = origine.bridge.vm;
  const jour = jeu => { const s = jeu.regler(jeu.call('snapshot')); return jeu.regler(jeu.call('advance_day', { fromDate: s.meta.calendarToday })); };
  for (let k = 0; k < 120 && run('!!CDPreseason.pending(S)'); k++) jour(origine);
  assert.equal(run(`nativeSystems.domain('interclubMarket').periode().immediate`), false, 'période d’accords différés');
  const prep = JSON.parse(run(`JSON.stringify((() => {
    club().cash = 3e7; budgetTransfertsEtat(true).enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    S.affairesTransferts = { version: 1, suivant: 1, affaires: {} };
    const cands = marche.project().candidates.filter(c => c.available && !c.clause);
    let cible = null, i = 0;
    for (; i < cands.length && !cible; i++) {
      const c = cands[i];
      try {
        let a = affaires.execute('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).affaire;
        if (a.etape === 2 && a.club.demandeMin !== null && a.rival?.statut !== 'en_lice') a = affaires.execute('affaire_accepter_demande', { id: a.id }).affaire;
        if (a.etape !== 3 || a.rival?.statut === 'en_lice') { S.affairesTransferts.affaires = {}; continue; }
        const d = affaires.execute('affaire_devis_contrat', { id: a.id }).devis;
        a = affaires.execute('affaire_contrat', { id: a.id, salaire: Math.max(d.agent.demande.salaire, d.paliers.at(-1).salaire), saisons: d.agent.demande.saisons }).affaire;
        if (a.etape !== 4 || a.rival?.statut === 'en_lice') { S.affairesTransferts.affaires = {}; continue; }
        cible = a;
      } catch (e) { S.affairesTransferts.affaires = {}; }
    }
    for (; i < cands.length && Object.keys(S.affairesTransferts.affaires).length < 60; i++) {
      const c = cands[i];
      try { const a = affaires.execute('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).affaire; if (a.statut !== 'a_traiter') delete S.affairesTransferts.affaires[a.id]; } catch (e) {}
    }
    const c = cands[i];
    return { cible: cible.id, premier: Object.keys(S.affairesTransferts.affaires)[0], n: Object.keys(S.affairesTransferts.affaires).length,
      suivant: { playerId: c.id, sellerId: c.clubId, fee: c.fee } };
  })())`));
  assert.deepEqual([prep.premier, prep.n], [prep.cible, 60], '60 dossiers, le plus ancien prêt à signer');
  origine.call('save');
  const dossier = path.join(origine.dataDir, 'PrototypeGodot');
  const profil = fs.readFileSync(path.join(dossier, 'donnees.json'));
  const signe = origine.call('affaire_signer', { id: prep.cible }).meta.affaire;
  assert.equal(signe.statut, 'conclu');
  assert.notEqual(signe.accord.arrivee, 'immediate', 'arrivée différée');
  origine.call('affaire_offre', prep.suivant);
  for (let k = 0; k < 3; k++) jour(origine);
  assert.equal(run(`!!S.affairesTransferts.affaires[${JSON.stringify(prep.cible)}]`), true, 'carrière du lot : le dossier signé en attente est gardé');
  // Mêmes décisions et journées, au format d'avant le lot (sans la marque des transferts).
  const lignes = fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(j => j.c);
  assert.deepEqual(lignes.map(j => j.c), ['affaire_signer', 'affaire_offre', 'advance_day', 'advance_day', 'advance_day']);
  const ancien = path.join(racine, 'ancien', 'PrototypeGodot');
  fs.mkdirSync(ancien, { recursive: true });
  fs.writeFileSync(path.join(ancien, 'donnees.json'), profil);
  createJournal(ancien).reset(sha256(profil), lignes.map(({ transferts, ...j }) => j));
  origine.fermer();
  const jeu = demarrer('ancien');
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, lignes.length);
    const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ garde: !!S.affairesTransferts.affaires[${JSON.stringify(prep.cible)}],
      n: Object.keys(S.affairesTransferts.affaires).length,
      lettres: S.clubMail.mails.filter(m => m.affaire === ${JSON.stringify(prep.cible)}).map(m => m.type) })`));
    assert.deepEqual(r, { garde: false, n: 60, lettres: [] }, 'ancien journal : dossier signé purgé, aucune lettre de signature, comme l’ancien moteur');
    console.log('Ancien journal : 61e dossier, signature différée purgée comme l’ancien moteur, sans lettre.');
  } finally { jeu.fermer(); }
} finally {
  origine.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
