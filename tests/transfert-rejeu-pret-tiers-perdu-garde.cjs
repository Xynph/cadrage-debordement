'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le lot : le vendeur a prêté à un club tiers le jeune dont notre dossier d'achat était ouvert.
// L'ancien moteur annonçait alors le dossier perdu (« [joueur] rejoint [club] ») à la journée suivante. Le rejeu de
// ces journées envoie la même lettre. Décision du directeur (04/12, choix 2 = a) : la lettre est partie, la décision suivante
// (moteur du lot) garde donc le dossier « perdu », jamais « abandonné ».
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-pret-tiers-perdu-'));
const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, journal: true, savePolicy: 'mois' });
const origine = demarrer('origine');
try {
  creer(origine);
  const { run } = origine.bridge.vm;
  const jour = jeu => { const s = jeu.regler(jeu.call('snapshot')); return jeu.regler(jeu.call('advance_day', { fromDate: s.meta.calendarToday })); };
  for (let k = 0; k < 120 && run('!!CDPreseason.pending(S)'); k++) jour(origine);
  const id = run(`(() => {
    club().cash = 3e7; budgetTransfertsEtat(true).enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    for (const c of marche.project().candidates.filter(c => c.available && !c.clause && c.age <= 21)) {
      try {
        const a = affaires.execute('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).affaire;
        if (a.statut !== 'a_traiter' || a.rival?.statut === 'en_lice') continue;
        const vendeur = S.clubs[c.clubId], p = vendeur.players.find(x => x.id === c.id);
        const tiers = S.clubs.find(x => x.id !== S.club && x.id !== vendeur.id && x.players.length < 45);
        vendeur.players = vendeur.players.filter(x => x.id !== p.id); tiers.players.push(p);
        S.clubDirections.loans.push({ playerId: p.id, from: vendeur.id, to: tiers.id, until: S.season });
        return a.id;
      } catch (e) {}
    }
    throw Error('aucun dossier');
  })()`);
  const perdus = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.clubMail.mails.filter(m => m.type === 'affaire_perdue').map(m => m.id + ':' + m.affaire))`));
  origine.call('save');
  const dossier = path.join(origine.dataDir, 'PrototypeGodot');
  const profil = fs.readFileSync(path.join(dossier, 'donnees.json'));
  for (let k = 0; k < 4; k++) jour(origine);
  assert.deepEqual(perdus(origine), [], 'carrière du lot : un prêt à un tiers ne fait pas perdre le dossier');
  // Mêmes journées, au format d'avant le lot (sans la marque des transferts).
  const lignes = fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(j => j.c);
  assert.ok(lignes.length >= 4 && lignes.every(j => j.c === 'advance_day' && j.transferts !== undefined));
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
    assert.equal(perdus(jeu).length, 1, 'ancien journal : la lettre « dossier perdu » de l’ancien moteur est envoyée');
    assert.match(perdus(jeu)[0], new RegExp(':' + id + '$'));
    const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const affaires = nativeSystems.domain('affairesTransferts'), vue = () => affaires.project().affaires.find(a => a.id === ${JSON.stringify(id)}).statut;
      const avant = vue();
      // Décision suivante du manager : le constat des dossiers est écrit dans la carrière (commande refusée ensuite).
      try { affaires.execute('affaire_abandonner', { id: 'inconnue' }); } catch (e) {}
      return { avant, ecrit: S.affairesTransferts.affaires[${JSON.stringify(id)}].statut, apres: vue() };
    })())`));
    assert.deepEqual(r, { avant: 'perdu', ecrit: 'perdu', apres: 'perdu' }, 'la lettre « dossier perdu » est partie : le dossier reste perdu');
    console.log('Ancien journal : prêt à un tiers annoncé, dossier gardé « perdu » à la décision suivante.');
  } finally { jeu.fermer(); }
} finally {
  origine.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
