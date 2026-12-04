'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Journal écrit avant le lot : un accord d'achat différé arrive à échéance à la clôture de semaine. Le joueur est prêté
// au club vendeur par un autre club (S.clubDirections.loans). L'ancien moteur ne comptait pas ce prêt et exécutait l'achat ;
// le rejeu de ces journées doit l'exécuter de même (indemnité payée, joueur arrivé).
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-accord-prete-'));
const demarrer = nom => ouvrir({ dataDir: path.join(racine, nom), testVm: true, journal: true, savePolicy: 'mois' });
const origine = demarrer('origine');
try {
  creer(origine);
  const { run } = origine.bridge.vm;
  const jour = jeu => { const s = jeu.regler(jeu.call('snapshot')); return jeu.regler(jeu.call('advance_day', { fromDate: s.meta.calendarToday })); };
  for (let k = 0; k < 120 && run('!!CDPreseason.pending(S)'); k++) jour(origine);
  const a = JSON.parse(run(`JSON.stringify((() => {
    club().cash = 3e7;
    const c = nativeSystems.domain('interclubMarket').project().candidates.find(c => c.available && !c.clause);
    const vendeur = S.clubs[c.clubId], p = vendeur.players.find(x => x.id === c.id);
    const preteur = S.clubs.find(x => x.id !== S.club && x.id !== vendeur.id);
    S.clubDirections.loans.push({ playerId: p.id, from: preteur.id, to: vendeur.id, until: S.season });
    const a = venteNouvelAccord({ sens: 'achat', playerId: p.id, joueur: p.name, seller: vendeur.id, vendeur: vendeur.name, fee: c.fee, salary: c.salary, date: venteJour(), saison: S.season });
    delete a.bascule;
    return { id: a.id, playerId: p.id, fee: c.fee };
  })())`));
  origine.call('save');
  const dossier = path.join(origine.dataDir, 'PrototypeGodot');
  const profil = fs.readFileSync(path.join(dossier, 'donnees.json'));
  const du = jeu => jeu.bridge.vm.run(`S.venteJoueurs.accords.some(x => x.id === ${JSON.stringify(a.id)})`);
  for (let k = 0; k < 9 && du(origine); k++) jour(origine);
  assert.equal(du(origine), false, 'accord arrivé à échéance');
  const issue = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ arrive: club().players.some(x => x.id === ${JSON.stringify(a.playerId)}),
    evenement: S.venteJoueurs.evenements.filter(e => e.playerId === ${JSON.stringify(a.playerId)}).map(e => e.type), caisse: club().cash })`));
  const lot = issue(origine);
  assert.deepEqual(lot.evenement, ['achat_annule'], 'carrière du lot : le prêt en cours bloque l’achat');
  // Mêmes journées, au format d'avant le lot (sans la marque des transferts).
  const lignes = fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(j => j.c);
  assert.ok(lignes.length >= 1 && lignes.every(j => j.c === 'advance_day' && j.transferts !== undefined));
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
    const r = issue(jeu);
    assert.deepEqual({ arrive: r.arrive, evenement: r.evenement }, { arrive: true, evenement: ['achat_execute'] },
      'ancien journal : l’achat est exécuté comme par l’ancien moteur');
    assert.equal(r.caisse, lot.caisse - a.fee, 'indemnité payée, seul écart avec la carrière du lot');
    console.log('Ancien journal : accord sur un joueur prêté exécuté comme l’ancien moteur.');
  } finally { jeu.fermer(); }
} finally {
  origine.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
