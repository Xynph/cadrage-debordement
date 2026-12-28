'use strict';
// Ce que le jeu annonce sur l'argent est ce qui arrive (27/12/2026) : page de vente, vente proposée par le président pour
// rembourser le prêt de l'actionnaire, vente qu'il impose, récap de fin de saison. Chaque situation est posée, jamais attendue d'une saison jouée.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const { euros } = require('../native/engine/club-budget.cjs');

const outils = jeu => ({
  lire: s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')')),
  poser: s => { jeu.bridge.vm.run(s); return jeu.call('save'); },
});
const plat = s => s.replace(/\s/g, ' ');

test('Monde : le disponible annoncé par une offre est le disponible après la vente', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu, 102);
    const { poser } = outils(jeu);
    // [caisse par rapport à la réserve intouchable, indemnité] : sous la réserve, un peu dessous, largement au-dessus.
    for (const [n, [ecart, fee]] of [[-200000, 50000], [-20000, 50000], [3000000, 50000]].entries()) {
      const offre = poser(`{
        club().cash = budgetTransfertsContexte().matelas + ${ecart};
        const p = club().players.find(p => p.contractEnd > S.season && !venteRaisonListe(p) && !venteGarde(p));
        p.salary = 2000; p.contractEnd = S.season + 1;
        const a = S.clubs.find(c => c.id !== S.club && calIASuivante(c).places > 0);
        a.cash = Math.max(a.cash, 3e6);
        S.economy.offers = [{ id: 'vrai-${n}', playerId: p.id, buyer: a.id, fee: ${fee}, expires: S.economy.week + 1 }];
      }`);
      const o = offre.sales.offers[0], avant = offre.finance.transferBudget.disponible;
      const apres = jeu.call('sale_answer', { offerId: o.id, action: 'accept', confirmed: true });
      const reel = apres.finance.transferBudget.disponible;
      assert.equal(o.budgetAfter, reel, 'annoncé avant la vente, caisse à ' + ecart + ' € de la réserve');
      assert.equal(reel, [0, 30000, avant + 25000][n], 'caisse au-dessus de la réserve, dans la limite de l’enveloppe');
      // Le message ne parle d'argent rendu au budget que si le manager peut le dépenser.
      const gain = /\(([\d ]+) € reviennent au budget/.exec(plat(apres.meta.saleAnswer.message));
      assert.equal(gain ? Number(gain[1].replaceAll(' ', '')) : 0, reel - avant);
    }
  } finally { jeu.fermer(); }
});

test('Monde : la vente proposée pour le prêt respecte le plafond et le courrier dit ce qui reste dû', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu, 19);
    const { lire } = outils(jeu);
    jeu.bridge.vm.run(`{
      S.season = 2;
      for (const p of club().players) p.contractEnd = S.season + 1;
      pretsEtat()[S.club] = { restant: 1000000, annuite: 334000, saison: 1, dernier: 1000000, vente: pretVenteProposee(1000000) };
      worldClub(S.club).debt = 1000000;
      for (const c of S.clubs) if (c.id !== S.club) c.cash = Math.max(c.cash, 3e6);
    }`);
    const { prix, plafond, valeurs } = lire(`(() => { const v = S.pretsActionnaires[S.club].vente, p = club().players.find(p => p.id === v.joueur);
      return { prix: v.prix, plafond: calIndemnite(p, 1e9), valeurs: transferValue(p) }; })()`);
    assert.ok(prix <= plafond, 'prix proposé ' + prix + ', plafond ' + plafond + ', valeur ' + valeurs);
    // Proposition d'une partie enregistrée avant la règle : ramenée au plafond elle aussi.
    const { joueur, plafond: borne } = lire(`(() => { const p = club().players.find(p => !venteRaisonListe(p));
      p.salary = 320; S.pretsActionnaires[S.club].vente = { joueur: p.id, prix: 90000 }; return { joueur: p.id, plafond: calIndemnite(p, 90000) }; })()`);
    assert.equal(borne, 16640);
    const lettre = plat(lire('pretCourrier()').proposition);
    assert.ok(lettre.includes(plat(euros(16640))) && !lettre.includes('90 000'), lettre);
    assert.ok(!/solder|prêt remboursé/.test(lettre), 'la vente ne solde pas le prêt : ' + lettre);
    const caisse = lire('club().cash');
    assert.equal(lire("pretRepondre('vendre')"), true);
    assert.equal(lire('S.venteJoueurs.accords.at(-1).fee'), 16640);
    assert.equal(lire('S.venteJoueurs.accords.at(-1).playerId'), joueur);
    assert.equal(lire('pretRestant(S.club)'), 983360);
    assert.equal(lire('club().cash'), caisse, 'le prix de la vente va tout entier au remboursement');
    assert.ok(plat(lire('pretVerdictVente()')).includes(plat(euros(983360))));
    // Joueur en fin de contrat : aucun club ne l'achète, le président ne le propose plus.
    const fin = lire(`(() => { const p = club().players.find(p => !venteRaisonListe(p)); p.contractEnd = S.season;
      S.pretsActionnaires[S.club] = { restant: 900000, annuite: 334000, saison: 1, dernier: 1000000, vente: { joueur: p.id, prix: 90000 } };
      return { lettre: pretCourrier(), refus: pretVenteRefus() }; })()`);
    assert.equal(fin.lettre.joueur, ''); assert.match(fin.refus, /contrat s’achève/);
  } finally { jeu.fermer(); }
});

test('Monde : la vente imposée par le président à un club géré respecte le plafond de l’indemnité', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu, 19);
    const { lire } = outils(jeu);
    // Caisse d'un club géré sous sa réserve, ventes confiées au président : il vend à la clôture de la semaine.
    const vendre = () => lire(`(() => {
      const c = S.clubs.find(c => c.id !== S.club && c.players.some(p => !saleBlocked(p) && p.contractEnd > S.season));
      const p = c.players.find(p => !saleBlocked(p) && p.contractEnd > S.season && !calIAIndisponible(p.id, p));
      p.salary = 320; p.contractEnd = S.season + 1;
      for (const x of S.clubs) if (x.id !== S.club && x !== c) x.cash = Math.max(x.cash, 3e6);
      c.cash = 0;
      repriseEtat().clubs[c.id] = { date: repriseJour(), echeance: repriseJour(), joueurs: [{ id: p.id, name: p.name }],
        etat: 'en_cours', saison: S.season, tresorerie: 0, reserve: 500000, delai: false, confie: true };
      const valeur = transferValue(p), plafond = calIndemnite(p, 1e9);
      repriseSemaine();
      const a = S.calendrierMutations.accordsIA.find(a => a.playerId === p.id && a.vendeurId === c.id);
      delete S.presidentReprise.clubs[c.id];
      return { valeur, plafond, prix: a.montant, caisse: c.cash };
    })()`);
    const v = vendre();
    assert.equal(v.plafond, 16640);
    assert.ok(v.valeur * 0.8 > v.plafond, 'situation posée : valeur ' + v.valeur);
    assert.equal(v.prix, 16640);
    assert.equal(v.caisse, 16640);
    // Ligne de journal d'avant la marque : prix d'avant, sans plafond.
    jeu.bridge.vm.run('globalThis.nativeAncienVenteImposee = true');
    const avant = vendre();
    assert.equal(avant.prix, Math.max(20000, Math.round(avant.valeur * 0.8 / 10000) * 10000));
  } finally { jeu.fermer(); }
});

test('Monde : la fin de saison prévue suit une dépense du jour et ne compte pas deux fois la réception jouée', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    let m = creer(jeu, 102);
    const { lire, poser } = outils(jeu);
    const finance = x => x.clubLife.clubStrategy.finance;
    // Dépense : la prévision annoncée tout de suite est celle que le recalcul de la semaine donne.
    const { context, board } = m.clubLife.clubStrategy;
    m = jeu.call('club_board_project', { context, kind: board.projectOptions[0].id, confirmed: true });
    const annonce = finance(m).finPrevue;
    assert.equal(finance(poser('budgetRafraichirPrevision()')).finPrevue, annonce);
    // Semaine de réception close (comptes à jour), calendrier pas encore avancé, puis avancé : même prévision.
    const [avant, apres] = lire(`(() => {
      const f = S.worldMode.fixtures.find(f => f.phase === 'league' && !f.neutral && f.homeId === S.club), semaine = S.worldMode.week;
      const lire = () => budgetCalculPrevision(budgetForces(), budgetRepere()).prevision.recettesPrevues;
      S.worldMode.week = f.week; S.clubBudget.semaines = f.week + 1;
      const avant = lire(); S.worldMode.week = f.week + 1; const apres = lire();
      S.worldMode.week = semaine; S.clubBudget.semaines = 0;
      return [avant, apres];
    })()`);
    assert.equal(avant, apres);
    // La direction s'alarme sur la fin de saison des Finances, partenaire compris, pas sur une autre prévision.
    const st = m.clubLife.clubStrategy;
    jeu.call('club_sponsor_sign', { context: st.context, confirmed: true, key: 'prudent' });
    m = poser(`{ const k = S.clubBudget.clubs[S.club]; k.type = 'association'; k.enveloppe = 0; club().players[0].salary += 60000; }`);
    for (let n = 0; n < 4; n++) m = poser(`club().cash -= ${finance(m).baseForecast + 100000}`);
    const f = finance(m);
    assert.ok(f.cash > 0 && f.baseForecast < 0 && f.finPrevue > 0, 'situation posée : ' + JSON.stringify([f.cash, f.baseForecast, f.finPrevue]));
    jeu.call('club_board_priority', { context: m.clubLife.clubStrategy.context, key: 'finances' });
    assert.equal(lire('S.clubMeetings.observed.warning'), 'none');
  } finally { jeu.fermer(); }
});

// Caisse du club à l'instant où la saison est close : juste avant l'ouverture des comptes de la suivante.
const bascule = jeu => {
  jeu.bridge.vm.run(`{ const suite = worldNewSeason; worldNewSeason = function () { globalThis.__clos = club().cash; return suite.apply(this, arguments); }; }`);
  jeu.call('next_season', { confirmed: true });
  return jeu.bridge.vm.run('globalThis.__clos');
};
for (const [nom, poser, dotation] of [
  ['compte ouvert', '', 0],
  ['compte déjà clos', 'S.clubBudget.clubs[S.club].clos = true;', 0],
  // Ancienne carrière : la direction verse ensuite sa dotation de début de saison, qui n'est pas dans le récap.
  ['carrière sans budget de saison', 'delete S.startingSalaries; delete S.clubBudget; delete S.budgetTransferts;', 2500000],
]) test('Monde : le récap annonce la caisse à laquelle la saison est close, ' + nom, () => {
  const jeu = ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    jeu.bridge.vm.run(`{ club().cash = 700000; CDJiff.initialize(S); S.jiff.counts[S.club] = [18, 18 * 8]; ${poser} }`);
    const f = jeu.call('snapshot').seasonRecap.finances;
    assert.equal(jeu.bridge.vm.run('club().cash'), 700000, 'le récap ne touche pas à la caisse');
    assert.equal(f.cashHistory.at(-1).cash, f.cashEnd);
    assert.notEqual(f.cashEnd, 700000, 'primes de prolongation et amende de quota sont dues');
    // Finances et récap : un seul montant pour la même saison.
    const finances = jeu.call('snapshot').clubLife.clubStrategy.finance;
    assert.equal(finances.finPrevue, f.cashEnd);
    if (nom === 'compte ouvert') assert.equal(finances.budget.tresoreriePrevue, f.cashEnd);
    assert.equal(f.cashEnd, bascule(jeu) - dotation);
  } finally { jeu.fermer(); }
});
