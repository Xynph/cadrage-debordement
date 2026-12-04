'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le lot : contrat puis signature d'un joueur libre, et signature d'un achat entre clubs. L'ancien moteur
// ne notait ni l'acheteur du dossier libre ni la fin de contrat dans l'accord signé ; le rejeu doit recréer ces dossiers à
// l'identique (pas de champs acheteurId ni accord.fin), une carrière neuve les note.
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-contrat-libre-'));
const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, journal: true, savePolicy: 'mois' });
const origine = demarrer('origine');
try {
  creer(origine);
  const { run } = origine.bridge.vm;
  const jour = jeu => { const s = jeu.regler(jeu.call('snapshot')); return jeu.regler(jeu.call('advance_day', { fromDate: s.meta.calendarToday })); };
  for (let k = 0; k < 120 && run('!!CDPreseason.pending(S)'); k++) jour(origine);
  run('club().cash = 3e7');
  const cands = JSON.parse(run(`JSON.stringify((() => {
    const affaires = nativeSystems.domain('affairesTransferts'), res = [];
    for (const pl of S.market.slice(0, 40)) {
      try { const d = affaires.execute('affaire_devis_contrat', { playerId: pl.id }).devis; if (typeof d.refus === 'string' && d.refus) continue;
        res.push({ playerId: pl.id, salaire: Math.max(d.agent?.demande?.salaire || 0, d.paliers?.at(-1)?.salaire || 0), saisons: d.agent?.demande?.saisons || d.saisons?.[0] || 1 }); } catch (e) {}
    }
    return res;
  })())`));
  const achat = run(`(() => {
    budgetTransfertsEtat(true).enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts');
    for (const c of marche.project().candidates.filter(c => c.available && !c.clause)) {
      try {
        let a = affaires.execute('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).affaire;
        if (a.etape === 2 && a.club.demandeMin !== null && a.rival?.statut !== 'en_lice') a = affaires.execute('affaire_accepter_demande', { id: a.id }).affaire;
        if (a.etape !== 3 || a.rival?.statut === 'en_lice') { delete S.affairesTransferts.affaires[a.id]; continue; }
        const d = affaires.execute('affaire_devis_contrat', { id: a.id }).devis;
        a = affaires.execute('affaire_contrat', { id: a.id, salaire: Math.max(d.agent.demande.salaire, d.paliers.at(-1).salaire), saisons: d.agent.demande.saisons }).affaire;
        if (a.etape === 4 && a.rival?.statut !== 'en_lice') return a.id;
        delete S.affairesTransferts.affaires[a.id];
      } catch (e) {}
    }
    throw Error('aucun achat prêt à signer');
  })()`);
  origine.call('save');
  const dossier = path.join(origine.dataDir, 'PrototypeGodot');
  const profil = fs.readFileSync(path.join(dossier, 'donnees.json'));
  const id = cands.map(c => origine.brut('affaire_contrat', c)).find(r => r.ok)?.model.meta.affaire.id;
  assert.ok(id, 'contrat proposé à un joueur libre');
  for (const x of [id, achat]) assert.equal(origine.call('affaire_signer', { id: x }).meta.affaire.statut, 'conclu');
  const fins = jeu => jeu.bridge.vm.run(`JSON.stringify([${JSON.stringify(id)}, ${JSON.stringify(achat)}].map(x => Object.hasOwn(S.affairesTransferts.affaires[x].accord, 'fin')))`);
  assert.equal(fins(origine), '[true,true]', 'carrière du lot : la fin de contrat est notée dans les accords signés');
  const acheteur = jeu => jeu.bridge.vm.run(`JSON.stringify(Object.hasOwn(S.affairesTransferts.affaires[${JSON.stringify(id)}], 'acheteurId'))`);
  assert.equal(acheteur(origine), 'true', 'carrière du lot : l’acheteur est noté');
  // Même décision, au format d'avant le lot (sans la marque des transferts).
  const lignes = fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(j => j.c);
  assert.deepEqual(lignes.map(j => j.c).filter(c => c !== 'affaire_contrat'), ['affaire_signer', 'affaire_signer'], lignes.map(j => j.c).join());
  assert.equal(lignes.slice(0, -2).every(j => j.c === 'affaire_contrat'), true);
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
    assert.equal(acheteur(jeu), 'false', 'ancien journal : dossier du joueur libre recréé comme l’ancien moteur, sans acheteur noté');
    assert.equal(fins(jeu), '[false,false]', 'ancien journal : accords signés recréés comme l’ancien moteur, sans fin notée');
    console.log('Ancien journal : contrat et signatures rejoués sans champ ajouté.');
  } finally { jeu.fermer(); }
} finally {
  origine.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
