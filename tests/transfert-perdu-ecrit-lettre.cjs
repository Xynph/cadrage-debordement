'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Décision du directeur (04/12, choix 2 = a) : quand la lettre « [joueur] rejoint [club] » part, le statut « perdu » est écrit
// dans le dossier lui-même et tient ensuite, même quand la trace de la lettre est élaguée (≈ 150 jours, boîte plafonnée),
// la lettre classée, ou le joueur revenu chez le vendeur (fin de prêt), sans aucune commande d'affaire entre-temps.
// Deux cas : joueur parti chez un tiers en jeu neuf ; prêt à un tiers déjà annoncé par le rejeu d'un ancien journal.
const jeu = ouvrir({ testVm: true });
try {
  creer(jeu);
  const { run } = jeu.bridge.vm;
  const jour = () => { const s = jeu.regler(jeu.call('snapshot')); return jeu.regler(jeu.call('advance_day', { fromDate: s.meta.calendarToday })); };
  for (let k = 0; k < 120 && run('!!CDPreseason.pending(S)'); k++) jour();
  jour();
  const cas = JSON.parse(run(`JSON.stringify((() => {
    club().cash = 3e7; budgetTransfertsEtat(true).enveloppe = 8e6;
    const marche = nativeSystems.domain('interclubMarket'), affaires = nativeSystems.domain('affairesTransferts'), cas = [];
    const ouverts = [];
    for (const c of marche.project().candidates.filter(c => c.available && !c.clause && c.age <= 23)) {
      if (ouverts.length === 2) break;
      if (ouverts.some(x => x.c.clubId === c.clubId)) continue;
      let a;
      try { a = affaires.execute('affaire_offre', { playerId: c.id, sellerId: c.clubId, fee: c.fee }).affaire; } catch (e) { continue; }
      if (a.statut !== 'a_traiter' || a.rival?.statut === 'en_lice') continue;
      ouverts.push({ a, c });
    }
    // Les deux dossiers ouverts, les joueurs partent ensuite (aucune commande d'affaire après leur départ).
    for (const { a, c } of ouverts) {
      const vendeur = S.clubs[c.clubId], p = vendeur.players.find(x => x.id === c.id);
      const tiers = S.clubs.find(x => x.id !== S.club && x.id !== vendeur.id && !ouverts.some(y => y.c.clubId === x.id) && !cas.some(y => y.tiers === x.id) && x.players.length < 45);
      vendeur.players = vendeur.players.filter(x => x.id !== p.id); tiers.players.push(p);
      const pret = cas.length === 1;
      if (pret) {
        S.clubDirections.loans.push({ playerId: p.id, from: vendeur.id, to: tiers.id, until: S.season });
        // Lettre déjà partie au rejeu d'un ancien journal (l'ancien moteur comptait le prêt comme une perte).
        S.clubMail.sent['affaire_perdue:perdu:' + a.id] = S.clubMail.last;
      }
      cas.push({ id: a.id, playerId: p.id, vendeur: vendeur.id, tiers: tiers.id, pret });
    }
    if (cas.length < 2) throw Error('pas assez de dossiers');
    return cas;
  })())`));
  // Jeu neuf : quelques journées, sans commande d'affaire, jusqu'au départ de la lettre du premier dossier.
  const lettre = id => run(`S.clubMail.mails.some(m => m.type === 'affaire_perdue' && m.affaire === ${JSON.stringify(id)})`);
  for (let k = 0; k < 14 && !lettre(cas[0].id); k++) jour();
  assert.ok(lettre(cas[0].id), 'la lettre « dossier perdu » part');
  const ecrit = () => JSON.parse(run(`JSON.stringify(${JSON.stringify(cas.map(x => x.id))}.map(id => S.affairesTransferts.affaires[id].statut))`));
  assert.deepEqual(ecrit(), ['perdu', 'perdu'], 'lettre partie : « perdu » écrit dans chaque dossier, sans commande d’affaire');
  // Trace élaguée, lettre retirée de la boîte, joueur revenu chez son vendeur (prêt terminé ou retour).
  run(`(() => {
    for (const x of ${JSON.stringify(cas)}) {
      delete S.clubMail.sent['affaire_perdue:perdu:' + x.id];
      const tiers = S.clubs[x.tiers], p = tiers.players.find(y => y.id === x.playerId);
      tiers.players = tiers.players.filter(y => y !== p); S.clubs[x.vendeur].players.push(p);
      S.clubDirections.loans = S.clubDirections.loans.filter(l => l.playerId !== x.playerId);
    }
    S.clubMail.mails = S.clubMail.mails.filter(m => m.type !== 'affaire_perdue');
  })()`);
  const vue = () => JSON.parse(run(`JSON.stringify((() => { const l = nativeSystems.domain('affairesTransferts').project().affaires;
    return ${JSON.stringify(cas.map(x => x.id))}.map(id => l.find(a => a.id === id).statut); })())`));
  assert.deepEqual(vue(), ['perdu', 'perdu'], 'trace élaguée et joueur revenu : le dossier reste perdu');
  jour();
  assert.deepEqual([...ecrit(), ...vue()], ['perdu', 'perdu', 'perdu', 'perdu'], 'journée suivante : toujours perdu');
  console.log('Lettre « dossier perdu » partie : statut écrit dans le dossier et gardé après élagage et retour du joueur.');
} finally { jeu.fermer(); }
