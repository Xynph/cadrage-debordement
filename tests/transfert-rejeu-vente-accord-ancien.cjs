'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le lot : une vente acceptée (`sale_answer accept`) est rejouée. L'ancien moteur n'écrivait dans
// l'accord du dossier de vente ni le budget d'avant ni le budget rendu : le rejeu écrit le même accord, dans le même ordre.
// Une vente acceptée en jeu neuf garde ces deux montants.
const CLES_ANCIENNES = ['indemnite', 'salaire', 'saisons', 'arrivee', 'budgetApres', 'masseApres'];
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-vente-accord-'));
const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, journal: true, savePolicy: 'mois' });
const origine = demarrer('origine');
try {
  creer(origine);
  const { run } = origine.bridge.vm;
  const offre = JSON.parse(run(`JSON.stringify((() => {
    club().cash = 30e6;
    const acheteur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0 && c.cash >= 2e6);
    acheteur.cash = 5e7;
    const p = club().players.find(p => !venteRaisonListe(p) && !venteGarde(p) && p.contractEnd > S.season && calIndemnite(p, 1e9) >= 20000);
    const fee = calIndemnite(p, 1e9) - 5000;
    S.economy.offers.push({ id: 'rejeu-vente', playerId: p.id, buyer: acheteur.id, fee, expires: S.economy.week + 1 });
    return { id: 'rejeu-vente', fee };
  })())`));
  origine.call('save');
  const dossier = path.join(origine.dataDir, 'PrototypeGodot');
  const profil = fs.readFileSync(path.join(dossier, 'donnees.json'));
  const r = origine.call('sale_answer', { offerId: offre.id, action: 'accept', confirmed: true });
  assert.equal(r.meta.saleAnswer.fee, offre.fee);
  const accord = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.affairesTransferts.affaires['v:rejeu-vente'].accord)`));
  const neuf = accord(origine);
  assert.ok(Number.isFinite(neuf.budgetAvant), 'jeu neuf : le budget d’avant la vente est noté');
  const lignes = fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(j => j.c);
  assert.ok(lignes.length >= 1 && lignes.every(j => j.transferts !== undefined) && lignes.some(j => j.c === 'sale_answer'));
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
    const rejoue = accord(jeu);
    assert.deepEqual(Object.keys(rejoue), CLES_ANCIENNES, 'ancien journal : accord de vente écrit comme l’ancien moteur');
    assert.equal(rejoue.indemnite, offre.fee);
    console.log('Ancien journal : vente acceptée rejouée sans budget d’avant ni budget rendu dans l’accord.');
  } finally { jeu.fermer(); }
} finally {
  origine.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
