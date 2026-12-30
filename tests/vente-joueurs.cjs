'use strict';
// Vente de joueurs (native/engine/vente-joueurs.cjs, docs/gdd/vente-joueurs.md) : mise en liste et retrait, blocages,
// offres à la clôture de semaine, offres spontanées, réponses (accepter, demander plus au millier, refuser),
// expiration, garde d'effectif (feuille de 23), accords exécutés au changement de saison (v2, décision de Léo du 19/11/2026 ;
// réglage « semaines » : ancien comportement, exécution à l'ouverture ou immédiate en période), passage de saison, budget de transferts (+50 %), courrier, correction de coût (même résultat) et temps de clôture.
// Mode Monde uniquement (`world-champ`, club 102).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const V = require('../native/engine/vente-joueurs.cjs');
const R = require('../native/engine/vente-joueurs.json');
const RC = require('../native/engine/calendrier-mutations.json');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const CLUB = 102;
const copie = x => JSON.parse(JSON.stringify(x));
const REGLAGES = copie(R), CALENDRIER = copie(RC.clubsGeres);
// Réglages modifiés le temps d'un test (le moteur lit le même objet JSON, dans le même processus).
const regler = (modif) => { modif(R); };
const restaurer = () => { for (const k of Object.keys(REGLAGES)) R[k] = copie(REGLAGES[k]); RC.clubsGeres = copie(CALENDRIER); };
// Ancien comportement (mesure) : ventes immédiates en période, accords exécutés à l'ouverture.
const ancien = () => { RC.clubsGeres.calendrier = 'semaines'; };
const outils = jeu => {
  const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
  // Retouche de la carrière suivie d'une sauvegarde (une commande refuse une carrière modifiée hors commande).
  const run = s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; };
  const jour = () => lire('CDWorldCareer.calendarToday(S)');
  // Période des mutations ouverte autour d'aujourd'hui (ou qui ouvre dans `dans` jours).
  const periode = (dans = 0, duree = 20) => {
    const d0 = new Date(Date.parse(jour() + 'T00:00:00Z') + dans * 86400000), d1 = new Date(d0.getTime() + duree * 86400000);
    regler(r => { r.fenetres.mode = 'fenetres'; r.fenetres.periodes = [{ debut: d0.toISOString().slice(5, 10), fin: d1.toISOString().slice(5, 10) }]; });
    return d0.toISOString().slice(0, 10);
  };
  // Clôt la semaine (match du club joué délégué s'il y en a un).
  const semaine = () => { const m = jeu.regler(jeu.call('snapshot')); return m.next ? jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round')); };
  return { lire, run, jour, periode, semaine };
};
// Offre fabriquée dans la carrière (même forme que celles d'economyWeek).
const offrir = (run, id, playerId, buyer, fee, extra = '') => run(`S.economy.offers.push({id:'${id}',playerId:'${playerId}',buyer:${buyer},fee:${fee},expires:S.economy.week+1${extra}})`);

test('Formules : relance au millier, plafond, période des mutations, tirage des offres spontanées', () => {
  try {
    assert.equal(V.relance(60000, 5), 63000, 'au millier, pas à 10 000 €');
    assert.equal(V.relance(60000, 10), 66000);
    assert.equal(V.relance(61234, 15), 71000, 'arrondi au millier supérieur');
    // GDD : besoin 20, caisse 2 M€ → plafond min(1 650 000, 60 000 × 1,12) = 67 000 au millier.
    assert.equal(V.plafond(60000, 2e6, 20), 67000);
    assert.equal(V.plafond(60000, 400000, 60), 50000, 'réserve de caisse de l’acheteur');
    // Règlement LNR : cessions du 1er mai au 30 juin.
    assert.deepEqual(V.fenetre('2026-08-17'), { mode: 'fenetres', ouverte: false, reouverture: '2027-05-01', raison: 'Hors période des mutations : une vente acceptée sera effective le 1er mai 2027.' });
    assert.equal(V.fenetre('2027-05-01').ouverte, true);
    assert.equal(V.fenetre('2027-06-30').ouverte, true);
    assert.equal(V.fenetre('2027-07-01').reouverture, '2028-05-01');
    assert.equal(V.fenetre('2027-02-10').reouverture, '2027-05-01');
    assert.equal(V.fenetre('2027-12-20', { fenetres: { mode: 'fenetres', periodes: [{ debut: '12-15', fin: '01-31' }] } }).ouverte, true, 'période à cheval sur le 1er janvier');
    assert.equal(V.fenetre('2027-01-20', { fenetres: { mode: 'fenetres', periodes: [{ debut: '12-15', fin: '01-31' }] } }).ouverte, true);
    assert.equal(V.fenetre('2026-08-17', { fenetres: { mode: 'saison', periodes: [] } }).ouverte, true, 'réglage « saison »');
    // Tirage déterministe, plafonné par saison, jamais avant semaineMin.
    const tirees = g => Array.from({ length: 45 }, (_, w) => V.semaineTiree(g, 2026, w)).map((x, w) => x ? w : -1).filter(w => w >= 0);
    assert.deepEqual(tirees(4242), tirees(4242));
    for (const g of [1, 4242, 99999, 123456789]) { const t = tirees(g); assert.ok(t.length <= R.spontanees.maxParSaison && t.every(w => w >= R.spontanees.semaineMin), g + ' : ' + t); }
    assert.ok([1, 4242, 99999, 123456789, 7, 8].some(g => tirees(g).length > 0), 'quelques offres par saison');
    // Changer le JSON change le jeu sans toucher au code.
    regler(r => { r.relances.arrondi = 10000; });
    assert.equal(V.relance(60000, 5), 70000);
    regler(r => { r.spontanees.chanceSemaine = 1; r.spontanees.semaineMin = 0; r.spontanees.maxParSaison = 2; });
    assert.deepEqual(tirees(4242), [0, 1]);
  } finally { restaurer(); }
});

test('Moteur Monde : liste, blocages, offres, spontanées, réponses, garde, période des mutations, saison, courrier', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let m = creer(jeu, CLUB);
    const { lire, run, jour, periode, semaine } = outils(jeu);
    const libres = m.squad.filter(p => !p.sale.blocked && !p.sale.listed);
    assert.ok(m.squad.length >= 23, 'effectif ' + m.squad.length);
    assert.deepEqual(Object.keys(m.squad[0].sale).sort(), ['blocked', 'listed', 'offerId', 'pending', 'value']);
    assert.equal(m.sales.available, true); assert.equal(m.sales.minimum, 37);
    assert.equal(m.sales.window.open, false, 'accords différés au changement de saison');
    assert.equal(m.sales.window.reopensLabel, '1er juillet 2027');
    assert.equal(m.sales.window.reason, 'Un transfert conclu maintenant prendra effet le 1er juillet 2027 (changement de saison).');
    // Joueur en fin de contrat : plus aucune vente (il partirait libre à son arrivée).
    const finContrat = m.squad.find(p => p.contractEnd === lire('S.season'));
    if (finContrat) assert.equal(finContrat.sale.blocked, 'Son contrat s’achève cette saison : aucun club ne l’achètera, il partira libre s’il n’est pas prolongé.');
    // Prix de vente réaliste de la fiche : le plafond que la vente applique, un euro de plus est refusé ; absent sans vrai écart.
    if (finContrat) assert.equal(finContrat.prixVente?.prix, 0, 'fin de contrat : invendable');
    const plafonnes = m.squad.filter(p => p.prixVente?.prix > 0);
    assert.ok(plafonnes.length > 0, 'des joueurs à la vente plafonnée');
    for (const p of plafonnes) {
      assert.ok(p.prixVente.prix < p.sale.value * 0.85 && p.prixVente.raison.length > 5, p.name);
      assert.deepEqual(lire(`(()=>{const p=player(${JSON.stringify(p.id)});return [venteRaisonPlafond(p,${p.prixVente.prix}),!!venteRaisonPlafond(p,${p.prixVente.prix + 1})];})()`), ['', true], p.name);
    }
    for (const p of m.squad.filter(x => !x.prixVente && !x.sale.blocked)) assert.ok(lire(`calIndemnite(player(${JSON.stringify(p.id)}),${p.sale.value})`) >= p.sale.value * 0.85, 'écart non signalé : ' + p.name);

    // 1. Paramètres invalides et blocages écrits.
    for (const payload of [{ playerId: libres[0].id }, { playerId: libres[0].id, listed: 'oui' }, { playerId: libres[0].id, listed: true, x: 1 }]) {
      const r = jeu.brut('sale_list', payload); assert.equal(r.ok, false); assert.equal(r.error, 'Paramètres de mise en vente invalides.');
    }
    assert.equal(jeu.brut('sale_list', { playerId: 'inconnu', listed: true }).error, 'Ce joueur ne fait pas partie de ton effectif.');
    const recrue = libres[libres.length - 1];
    run(`(()=>{const p=player('${recrue.id}');p.joinedSeason=S.season;p.joinedRound=S.round;})()`);
    m = jeu.call('snapshot');
    const raisonRecrue = 'Nouvelle recrue : attends trois journées avant de la revendre.';
    assert.equal(m.squad.find(p => p.id === recrue.id).sale.blocked, raisonRecrue);
    assert.equal(jeu.brut('sale_list', { playerId: recrue.id, listed: true }).error, raisonRecrue);

    // 2. Mise en liste puis retrait (le retrait efface l'offre en cours).
    const [a, b, c] = libres;
    let r = jeu.brut('sale_list', { playerId: a.id, listed: true });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleList.listed, true);
    assert.equal(r.model.squad.find(p => p.id === a.id).sale.listed, true);
    assert.deepEqual(r.model.sales.listed.map(x => x.playerId), [a.id]);
    offrir(run, 'test-retrait', a.id, 5, 50000);
    r = jeu.brut('sale_list', { playerId: a.id, listed: false });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.sales.listed.length, 0);
    assert.equal(r.model.sales.offers.some(o => o.playerId === a.id), false, 'offre effacée au retrait');
    for (const p of [a, b, c]) assert.equal(jeu.brut('sale_list', { playerId: p.id, listed: true }).ok, true);

    // 3. Correction de coût : mêmes offres, même carrière, avec et sans mémoire des besoins (semaine à offre spontanée).
    regler(x => { x.spontanees.chanceSemaine = 1; x.spontanees.semaineMin = 0; x.spontanees.maxParSaison = 99; });
    // Horloge du moteur figée : temps mesurés ici, autour de chaque appel.
    const vm = jeu.bridge.vm, chrono = s => { const d = performance.now(); vm.run(s); return performance.now() - d; };
    vm.run('globalThis.__venteReel=S;globalThis.__venteTexte=JSON.stringify(S);');
    const egalite = { t: {} };
    egalite.t.sans = chrono('S=JSON.parse(__venteTexte);nativeVenteMemo=false;economyWeek();globalThis.__venteSans=JSON.stringify(S);');
    egalite.t.avec = chrono('S=JSON.parse(__venteTexte);nativeVenteMemo=true;economyWeek();globalThis.__venteAvec=JSON.stringify(S);');
    Object.assign(egalite, lire('({meme:__venteSans===__venteAvec,offres:S.economy.offers.length,sp:S.economy.offers.filter(o=>o.spontaneous).length})'));
    vm.run('S=__venteReel;delete globalThis.__venteReel;delete globalThis.__venteTexte;delete globalThis.__venteSans;delete globalThis.__venteAvec;');
    assert.equal(egalite.meme, true, 'même résultat avec la mémoire');
    assert.ok(egalite.offres >= 3 && egalite.sp === 1, JSON.stringify(egalite));
    assert.ok(egalite.t.avec * 3 < egalite.t.sans, 'mémoire au moins 3 fois plus rapide : ' + JSON.stringify(egalite.t));
    restaurer();

    // 4. Offres générées à la clôture de la semaine, pour chaque joueur proposé ; courrier « offre_transfert ».
    m = semaine();
    for (const p of [a, b, c]) {
      const o = m.sales.offers.find(x => x.playerId === p.id);
      assert.ok(o, 'offre pour ' + p.name);
      assert.ok(o.fee >= 10000 && o.buyerId !== CLUB && o.weeksLeft === 1 && o.spontaneous === false && o.listed === true);
      assert.equal(m.squad.find(x => x.id === p.id).sale.offerId, o.id);
      assert.deepEqual(o.counter.percents, [5, 10, 15]);
      assert.equal(o.accept.available, true, o.accept.reason);
      assert.equal(o.deferred.dateLabel, '1er juillet 2027');
      const q = lire(`player('${p.id}')`);
      assert.ok(o.fee <= Math.max(10000, q.salary * 52 * (q.contractEnd - lire('S.season'))), 'indemnité plafonnée aux salaires repris');
      assert.equal(o.squadAfter, m.squad.length - 1); assert.equal(typeof o.jiff, 'string');
    }
    const courriers = lire('venteCourriers(S)');
    assert.deepEqual(courriers.map(x => x.key).sort(), m.sales.offers.map(o => o.id).sort());
    assert.match(courriers[0].vars.montant, /^\d[\d ]* €$/);

    // 5. Demander plus : montant au millier ; l'acheteur relève ou se retire selon son plafond ; une seule fois.
    // accord du directeur, 04/12
    const plafondContrat = p => lire(`calIndemnite(player('${p.id}'), 1e9)`);
    const offreRelancable = (offre, joueur, pourcent) => {
      const pas = REGLAGES.relances.arrondi;
      const base = Math.floor(Math.floor(plafondContrat(joueur) / pas) * pas * 100 / (100 + pourcent));
      return { ...offre, fee: Math.min(offre.fee, base) };
    };
    const oa = offreRelancable(m.sales.offers.find(x => x.playerId === a.id), a, 5);
    run(`S.clubs[${oa.buyerId}].cash=5e7;venteOffre('${oa.id}').fee=${oa.fee}`);
    offrir(run, 'test-hors-plafond', a.id, oa.buyerId, plafondContrat(a) + 1);
    const refuse = jeu.brut('sale_answer', { offerId: 'test-hors-plafond', action: 'accept', confirmed: true });
    assert.equal(refuse.ok, false, 'une offre hors plafond doit être refusée');
    assert.match(refuse.error, /plafond.*indemnit/iu);
    run("S.economy.offers=S.economy.offers.filter(o=>o.id!=='test-hors-plafond')");
    const attendu = V.relance(oa.fee, 5), besoin = lire(`venteBesoin(S.clubs[${oa.buyerId}],player('${a.id}'))`);
    r = jeu.brut('sale_answer', { offerId: oa.id, action: 'counter', percent: 5 });
    assert.equal(r.ok, true, r.error);
    const releve = attendu <= V.plafond(oa.fee, 5e7, besoin);
    assert.equal(r.model.meta.saleAnswer.raised, releve); assert.equal(r.model.meta.saleAnswer.fee, attendu);
    assert.equal(attendu % 1000, 0);
    if (releve) {
      const o2 = r.model.sales.offers.find(x => x.id === oa.id);
      assert.equal(o2.fee, attendu); assert.equal(o2.countered, 5); assert.equal(o2.counter.available, false);
      assert.match(r.model.meta.saleAnswer.message, /relève son offre/);
      assert.equal(jeu.brut('sale_answer', { offerId: oa.id, action: 'counter', percent: 10 }).error, 'Tu as déjà demandé plus : accepte ou refuse cette offre.');
    } else assert.match(r.model.meta.saleAnswer.message, /retire son offre/);
    // Acheteur à court : hausse de 15 % au-delà du plafond → retrait, message écrit.
    const ob = offreRelancable(m.sales.offers.find(x => x.playerId === b.id), b, 15);
    run(`S.clubs[${ob.buyerId}].cash=${ob.fee + 360000};venteOffre('${ob.id}').fee=${ob.fee}`);
    r = jeu.brut('sale_answer', { offerId: ob.id, action: 'counter', percent: 15 });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleAnswer.raised, false);
    assert.equal(r.model.sales.offers.some(x => x.id === ob.id), false);
    assert.equal(jeu.brut('sale_answer', { offerId: ob.id, action: 'counter', percent: 7 }).error, 'Hausse demandée invalide : +5 %, +10 %, +15 %.');

    // 6. Refus : l'offre disparaît, le joueur reste proposé.
    const oc = m.sales.offers.find(x => x.playerId === c.id);
    r = jeu.brut('sale_answer', { offerId: oc.id, action: 'decline' });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.sales.offers.some(x => x.id === oc.id), false);
    assert.equal(r.model.squad.find(x => x.id === c.id).sale.listed, true);

    // 7. Accepter sans confirmation : refusé. Accord conclu, le joueur reste et joue jusqu'au changement de saison.
    const oa2 = r.model.sales.offers.find(x => x.playerId === a.id) || (offrir(run, 'test-a', a.id, 7, 80000), jeu.call('snapshot').sales.offers.find(x => x.id === 'test-a'));
    assert.equal(jeu.brut('sale_answer', { offerId: oa2.id, action: 'accept' }).error, 'Confirme la vente avant de l’accepter.');
    // Décision de Léo du 20/11/2026 : l'indemnité est encaissée à l'accord et la part du budget revient tout de suite.
    run(`S.budgetTransferts.reconstitue=0;S.budgetTransferts.enveloppe=Math.min(S.budgetTransferts.enveloppe,500000)`);
    const caisse0 = lire('club().cash'), n0 = lire('club().players.length'), recettes = lire('budgetTransfertsEntrees().recettes'), env = lire('S.budgetTransferts');
    r = jeu.brut('sale_answer', { offerId: oa2.id, action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.meta.saleAnswer.deferred, true); assert.equal(r.model.meta.saleAnswer.date, '2027-07-01');
    const fee = r.model.meta.saleAnswer.fee, part = require('../native/engine/budget-transferts.cjs').rendu(env, fee, recettes);
    assert.equal(lire('club().cash'), caisse0 + fee, 'argent encaissé à l’accord'); assert.equal(lire('club().players.length'), n0);
    assert.equal(lire('S.budgetTransferts.reconstitue'), part, '50 % rendus à l’enveloppe tout de suite'); assert.ok(part > 0);
    assert.equal(r.model.meta.saleAnswer.budgetReturn, part);
    assert.ok(lire(`S.ledger.some(l=>JSON.stringify(l).includes('Vente : ${a.name.replace(/'/g, "\\'")} (départ le 1er juillet)'))`), 'ligne de caisse « Vente : Nom (départ le 1er juillet) »');
    const pa = r.model.squad.find(x => x.id === a.id).sale;
    assert.equal(pa.listed, false); assert.equal(pa.pending.date, '2027-07-01');
    assert.match(pa.pending.label, /^Vente en attente : départ pour .+ le 1er juillet 2027/);
    assert.match(pa.blocked, /^Vente conclue avec .+ : départ le 1er juillet 2027\.$/);
    m = semaine();
    assert.ok(m.squad.some(x => x.id === a.id), 'pas d’exécution à une clôture de semaine');
    assert.deepEqual(r.model.sales.pending.map(x => x.playerId), [a.id]);

    // 8. Accord exécuté au changement de saison (exécution des ventes de settleContracts) : joueur parti, sans nouveau
    // mouvement d'argent (caisse et budget déjà réglés à l'accord).
    const accordId = lire('S.venteJoueurs.accords[0].id');
    assert.equal(lire('S.venteJoueurs.accords[0].bascule'), true);
    const avantExec = lire('({cash:club().cash,rec:S.budgetTransferts.reconstitue})');
    assert.equal(run(`venteExecuterAccords('achats')`), 0, 'les achats d’abord, les ventes après le cycle des contrats');
    assert.equal(run(`venteExecuterAccords('ventes')`), 1);
    m = jeu.call('snapshot');
    assert.equal(m.squad.some(x => x.id === a.id), false, 'joueur parti');
    assert.equal(lire('S.venteJoueurs.accords.length'), 0);
    assert.deepEqual(lire('({cash:club().cash,rec:S.budgetTransferts.reconstitue})'), avantExec, 'rien de plus à l’exécution');
    const ev = lire('S.venteJoueurs.evenements').find(e => e.type === 'executee');
    assert.ok(ev && ev.playerId === a.id && ev.montant === fee);
    assert.equal(lire(`venteCourriersAccords(S,'executee',CDWorldCareer.calendarToday(S))`)[0].key, ev.id);
    assert.notEqual(ev.id, accordId);

    // 9. Réglage « semaines » (ancien comportement), pendant la période : exécution immédiate (caisse, effectif, budget).
    ancien();periode(0, 30);
    run('S.budgetTransferts.reconstitue=0');
    const d = m.squad.filter(p => !p.sale.blocked && !p.sale.listed && !p.sale.pending)[0];
    const acheteur = lire(`S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=2e6).id`);
    offrir(run, 'test-direct', d.id, acheteur, 150000);
    const avant = lire('({cash:club().cash,n:club().players.length})');
    // Part rendue : 50 % de la vente, plafonnée par la règle du budget (enveloppe + report + reconstitué ≤ recettes × plafond).
    const renduAttendu = require('../native/engine/budget-transferts.cjs').rendu(lire('S.budgetTransferts'), 150000, lire('budgetTransfertsEntrees().recettes'));
    assert.ok(renduAttendu > 0 && renduAttendu <= 75000, 'part rendue : ' + renduAttendu);
    m = jeu.call('snapshot');
    const od = m.sales.offers.find(x => x.id === 'test-direct');
    assert.equal(od.deferred, null); assert.equal(od.squadAfter, avant.n - 1); assert.equal(od.cashAfter, avant.cash + 150000);
    assert.equal(od.fillers, 0, 'plus de joueurs de complément pour le club joué');
    r = jeu.brut('sale_answer', { offerId: 'test-direct', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error);
    const sa = r.model.meta.saleAnswer;
    assert.equal(sa.deferred, undefined); assert.equal(sa.fee, 150000); assert.equal(sa.squadSize, avant.n - 1);
    assert.equal(lire('club().cash'), avant.cash + 150000);
    assert.equal(sa.budgetReturn, renduAttendu); assert.equal(lire('S.budgetTransferts.reconstitue'), renduAttendu);
    const espaces = s => s.replace(/[\s  ]+/g, ' ');
    assert.ok(espaces(sa.message).endsWith(`pour 150 000 €. ${renduAttendu.toLocaleString('fr-FR').replace(/[\s  ]+/g, ' ')} € reviennent au budget de transferts. Vérifie ta feuille à 23.`), sa.message);
    assert.equal(lire(`S.clubs[${acheteur}].players.some(p=>p.id==='${d.id}')`), true);
    assert.ok(lire('S.ledger').some(l => JSON.stringify(l).includes('Vente : ')), 'ligne de caisse');

    // 9 bis. Conséquences légères d'un départ important (jauges existantes, valeurs du JSON), annoncées avant la vente :
    // le leader du vestiaire part, un coéquipier lié par un duo perd de la satisfaction, le groupe du moral, les
    // supporters de la confiance ; la caisse étant sous la réserve, le président apprécie.
    const C = R.consequences;
    const prep = lire(`(()=>{const l=CDRelationsV70.leader(S);
      // Deux renforts à son poste (venus d'un autre club) : la garde d'effectif ne bloque pas ce départ.
      const autre=S.clubs.find(c=>c.id!==S.club&&c.id!==${acheteur}&&c.players.filter(q=>q.fam===l.fam&&q.pos===l.pos).length>=4);
      for(let k=0;k<2;k++){const q=autre.players.find(x=>x.fam===l.fam&&x.pos===l.pos);autre.players=autre.players.filter(x=>x!==q);club().players.push(q);
        if(typeof ensureSatisfaction==='function')ensureSatisfaction(q);if(q.satisfaction)q.satisfaction.score=45;} // pas candidats au rôle de leader
      const t=club().players.find(q=>q.id!==l.id&&!q.injury);if(typeof ensureSatisfaction==='function')ensureSatisfaction(t);
      const k=[l.id,t.id].sort().join('|');S.v70Relations={version:1,last:S.season+':'+S.economy.week,pairs:[{key:k,a:[l.id,t.id].sort()[0],b:[l.id,t.id].sort()[1],score:20,season:S.season,week:S.economy.week}]};
      club().cash=S.clubBudget.clubs[S.club].reserve-1;S.morale=70;S.trust=50;if(S.pressRelations)S.pressRelations.fanTrust=50;t.satisfaction.score=70;
      S.economy.offers.push({id:'test-leader',playerId:l.id,buyer:${acheteur},fee:120000,expires:S.economy.week+1});return {leader:l.id,nom:l.name,proche:t.id,procheNom:t.name,fans:!!S.pressRelations};})()`);
    jeu.call('save');
    const ol = jeu.call('snapshot').sales.offers.find(x => x.id === 'test-leader');
    assert.ok(ol, 'offre pour le leader');
    assert.ok(ol.consequences.includes(`Ce départ touchera le vestiaire : ${prep.procheNom} perdra un peu de moral.`), JSON.stringify(ol.consequences));
    assert.ok(ol.consequences.includes('C’est le leader du vestiaire : le moral du groupe baissera légèrement.'));
    assert.ok(ol.consequences.includes('Le président apprécie : la vente renfloue une caisse passée sous la réserve du club.'));
    if (prep.fans) assert.ok(ol.consequences.includes('C’est un cadre de l’équipe : les supporters le regretteront.'));
    r = jeu.brut('sale_answer', { offerId: 'test-leader', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error);
    assert.deepEqual(r.model.meta.saleAnswer.consequences, ol.consequences);
    const apresL = lire(`({sat:player('${prep.proche}').satisfaction.score,moral:S.morale,trust:S.trust,fans:S.pressRelations?.fanTrust??null})`);
    assert.equal(apresL.sat, 70 + C.satisfactionProches);
    assert.equal(apresL.moral, 70 + C.moralGroupeLeader);
    assert.equal(apresL.trust, 50 + C.confiancePresident);
    if (prep.fans) assert.equal(apresL.fans, 50 + C.supportersCadre);
    // Un joueur sans lien ni statut : aucune conséquence annoncée.
    const banal = lire(`(()=>{const ids=new Set(club().players.slice().sort((a,b)=>roleNote(b)-roleNote(a)).slice(0,6).map(p=>p.id));return club().players.filter(p=>!ids.has(p.id)).sort((a,b)=>roleNote(a)-roleNote(b))[0].id;})()`);
    run(`club().cash=S.clubBudget.clubs[S.club].reserve*2;S.economy.offers.push({id:'test-banal',playerId:'${banal}',buyer:${acheteur},fee:60000,expires:S.economy.week+1})`);
    assert.deepEqual(jeu.call('snapshot').sales.offers.find(x => x.id === 'test-banal').consequences, []);
    run(`S.economy.offers=S.economy.offers.filter(o=>o.id!=='test-banal')`);
    restaurer();

    // 10. Garde d'effectif du club joué (fin du plancher de 40) : après le départ, les seuls professionnels doivent tenir
    // une feuille de 23. Vérifiée sur un effectif réduit aux joueurs de la feuille dans le moteur, puis rétabli :
    // « Accepter » grisé avec la raison (poste manquant écrit), réponse refusée.
    const e = lire(`(()=>{const sh=new Set(S.lineup.filter(Boolean)),c=club(),fam=f=>c.players.filter(q=>q.fam===f).length;
      return c.players.find(p=>sh.has(p.id)&&p.fam!==0&&fam(p.fam)>=3&&!venteAccord(p.id)&&!venteRaisonListe(p)&&calIndemnite(p,100000)===100000)?.id;})()`);
    assert.ok(e, 'titulaire vendable');
    offrir(run, 'test-garde', e, acheteur, 100000);
    const reduire = `const sheet=new Set([...S.lineup,...S.reserves].filter(Boolean)),c=club(),out=c.players.filter(p=>!sheet.has(p.id));const ids=new Set(out.map(p=>p.id));c.players=c.players.filter(p=>!ids.has(p.id));`;
    const garde = lire(`(()=>{${reduire}
      const vue=venteVue().offers.find(o=>o.id==='test-garde').accept;let erreur='';try{venteRepondre({offerId:'test-garde',action:'accept',confirmed:true});}catch(x){erreur=x.message;}
      const n=c.players.length;c.players.push(...out);return {vue,erreur,n};})()`);
    const raisonGarde = garde.erreur;
    assert.ok(garde.n <= 23, 'effectif réduit : ' + garde.n);
    assert.match(raisonGarde, /^Après ce départ, tu ne pourrais plus aligner une feuille de 23 complète \(manque : [^)]+\)\.$/);
    assert.deepEqual(garde.vue, { available: false, reason: raisonGarde });
    assert.equal(lire(`venteGarde(player('${e}'))`), '', 'effectif complet : vente possible');
    // Piliers : deux de chaque côté.
    assert.equal(lire(`(()=>{const c={players:[...club().players,...Array.from({length:8},(_,i)=>({id:'x'+i,fam:5,pos:'X'}))]};const p=club().players.find(q=>q.fam===0);
      c.players=c.players.filter(q=>q.fam!==0||q.pos!==p.pos||q.id===p.id).concat([{id:'y',fam:0,pos:p.pos}]);return venteGarde(p,c);})()`), 'Tu dois garder au moins deux piliers de chaque côté.');

    // 11. Accords qui tombent à l'exécution, raison écrite (courrier « vente_annulee ») ; le joueur reste au club.
    // v2 (décision de Léo du 20/11/2026) : l'argent est passé à l'accord, l'acheteur sans moyens au changement de saison
    // reçoit quand même le joueur (rendu ensuite au club pour la suite du test).
    offrir(run, 'test-bascule', e, acheteur, 100000);
    r = jeu.brut('sale_answer', { offerId: 'test-bascule', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleAnswer.date, '2027-07-01');
    const honore = lire(`(()=>{const c=S.clubs[${acheteur}],cash=c.cash,caisse=club().cash,lu=S.lineup.slice(),re=S.reserves.slice();c.cash=-5e8;const n=venteExecuterAccords('ventes');c.cash=cash;
      const q=c.players.find(p=>p.id==='${e}');if(q){c.players=c.players.filter(p=>p!==q);club().players.push(q);S.lineup=lu;S.reserves=re;}return {n,parti:!!q,caisse,caisseApres:club().cash};})()`);
    jeu.call('save');
    assert.equal(honore.n, 1); assert.equal(honore.parti, true, 'accord honoré'); assert.equal(honore.caisseApres, honore.caisse);
    // Seul cas de chute : le joueur n'est plus au club ; l'argent est rendu (caisses, ligne de caisse).
    offrir(run, 'test-chute', e, acheteur, 100000);
    r = jeu.brut('sale_answer', { offerId: 'test-chute', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error);
    const chute = lire(`(()=>{const c=club(),p=c.players.find(q=>q.id==='${e}');c.players=c.players.filter(q=>q!==p);const caisse=c.cash,b=S.clubs[${acheteur}].cash;
      const n=venteExecuterAccords('ventes');c.players.push(p);return {n,ev:S.venteJoueurs.evenements.at(-1),caisse,caisseApres:c.cash,b,bApres:S.clubs[${acheteur}].cash,ligne:JSON.stringify(S.ledger[0])};})()`);
    jeu.call('save');
    assert.equal(chute.n, 0); assert.equal(chute.ev.type, 'annulee'); assert.equal(chute.ev.raison, 'Le joueur ne fait plus partie de l’effectif.');
    assert.equal(chute.caisseApres, chute.caisse - 100000); assert.equal(chute.bApres, chute.b + 100000);
    assert.ok(chute.ligne.includes('Vente annulée : '), chute.ligne);
    // Réglage « semaines » : accord exécuté à l'ouverture, garde revérifiée à la clôture de semaine.
    ancien();
    regler(x => { x.fenetres.periodes = [{ debut: '05-01', fin: '06-30' }]; });
    assert.equal(jeu.call('snapshot').sales.window.open, false);
    offrir(run, 'test-garde2', e, acheteur, 100000);
    r = jeu.brut('sale_answer', { offerId: 'test-garde2', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleAnswer.deferred, true);
    // a) Garde revérifiée : effectif réduit à la feuille entre-temps (exécution appelée directement, effectif rétabli ensuite).
    const tombeGarde = lire(`(()=>{${reduire}S.venteJoueurs.accords[0].date=CDWorldCareer.calendarToday(S);
      venteExecuterAccords();c.players.push(...out);return {ev:S.venteJoueurs.evenements.at(-1),accords:S.venteJoueurs.accords.length,reste:c.players.some(p=>p.id==='${e}')};})()`);
    jeu.call('save');
    assert.equal(tombeGarde.ev.type, 'annulee'); assert.equal(tombeGarde.ev.playerId, e); assert.equal(tombeGarde.ev.raison, raisonGarde);
    assert.equal(tombeGarde.accords, 0); assert.equal(tombeGarde.reste, true);
    assert.equal(lire(`venteCourriersAccords(S,'annulee',CDWorldCareer.calendarToday(S))`).find(x => x.key === tombeGarde.ev.id).vars.raison, raisonGarde);
    // b) À la clôture de semaine : l'acheteur n'a plus les moyens → l'accord tombe.
    offrir(run, 'test-moyens', e, acheteur, 100000);
    r = jeu.brut('sale_answer', { offerId: 'test-moyens', action: 'accept', confirmed: true });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleAnswer.deferred, true);
    run(`S.venteJoueurs.accords[0].date=CDWorldCareer.calendarToday(S);S.clubs[${acheteur}].cash=-5e8`);
    m = semaine();
    assert.equal(m.squad.some(p => p.id === e), true, 'il reste au club');
    const tombe = lire('S.venteJoueurs.evenements').filter(x => x.type === 'annulee').pop();
    assert.equal(tombe.playerId, e); assert.match(tombe.raison, /n’a plus les moyens ou plus de place/);
    assert.ok(!lire('S.ledger').slice(-10).some(l => JSON.stringify(l).includes('Vente : ' + lire(`player('${e}').name`))), 'aucune vente en caisse');
    assert.equal(m.sales.pending.length, 0);
    restaurer();

    // 12. Offre spontanée pour un joueur non proposé (meilleurs joueurs, acheteur dans le besoin), au-dessus de la valeur.
    run(`S.economy.offers=[];for(const id of Object.keys(S.economy.listings))delete S.economy.listings[id];`);
    regler(x => { x.spontanees.chanceSemaine = 1; x.spontanees.semaineMin = 0; x.spontanees.maxParSaison = 99; });
    m = semaine();
    const sp = m.sales.offers.filter(o => o.spontaneous);
    assert.equal(sp.length, 1, 'une offre spontanée');
    assert.equal(sp[0].listed, false);
    const js = lire(`player('${sp[0].playerId}')`), plafond = Math.max(10000, js.salary * 52 * (js.contractEnd - lire('S.season')));
    assert.ok(sp[0].fee >= Math.min(plafond, Math.round(sp[0].value * R.spontanees.fourchette[0] / 10000) * 10000) && sp[0].fee <= plafond, sp[0].fee + ' / ' + sp[0].value + ' / ' + plafond);
    const meilleurs = lire(`club().players.slice().sort((a,b)=>roleNote(b)-roleNote(a)||(a.id<b.id?-1:1)).slice(0,${R.spontanees.candidats + 3}).map(p=>p.id)`);
    assert.ok(meilleurs.includes(sp[0].playerId), 'parmi les meilleurs');
    assert.ok(lire(`venteBesoin(S.clubs[${sp[0].buyerId}],player('${sp[0].playerId}'))`) >= R.spontanees.besoinMin);
    assert.equal(lire('venteCourriers(S)').find(x => x.key === sp[0].id).vars.origine, 'Nous ne l’avions pas proposé : ils sont venus le chercher.');
    // Demander plus fonctionne aussi pour un joueur non proposé.
    const relancable = offreRelancable(sp[0], { id: sp[0].playerId }, 5);
    run(`S.clubs[${sp[0].buyerId}].cash=5e7;venteOffre('${sp[0].id}').fee=${relancable.fee}`);
    r = jeu.brut('sale_answer', { offerId: sp[0].id, action: 'counter', percent: 5 });
    assert.equal(r.ok, true, r.error); assert.equal(r.model.meta.saleAnswer.fee % 1000, 0);
    restaurer();

    // 13. Expiration : sans réponse, l'offre vaut la semaine en cours et la suivante, puis disparaît.
    const f = m.squad.find(p => !p.sale.blocked && !p.sale.listed && !p.sale.offerId);
    run(`S.economy.offers.push({id:'test-expire',playerId:'${f.id}',buyer:${acheteur},fee:90000,expires:S.economy.week})`);
    assert.ok(jeu.call('snapshot').sales.offers.some(o => o.id === 'test-expire'));
    m = semaine();
    assert.equal(m.sales.offers.some(o => o.id === 'test-expire'), false);

    // 14. Réglages « semaines » et « saison » : vente immédiate toute la saison (hors match).
    ancien();regler(x => { x.fenetres.mode = 'saison'; });
    assert.equal(jeu.call('snapshot').sales.window.open, true);
    restaurer();

    // 15. Passage de saison : liste et offres vidées.
    jeu.call('sale_list', { playerId: f.id, listed: true });
    offrir(run, 'test-saison', f.id, acheteur, 90000);
    const fin = lire(`(()=>{settleContracts();return {l:Object.keys(S.economy.listings).length,o:S.economy.offers.length,v:venteVue()};})()`);
    assert.equal(fin.l, 0); assert.equal(fin.o, 0); assert.equal(fin.v.listed.length, 0); assert.equal(fin.v.offers.length, 0);
  } finally { restaurer(); jeu.fermer(); }
});

// Temps de clôture de semaine : 5 joueurs proposés + offre spontanée forcée, comparé à la même clôture sans liste.
// Seuil documenté (GDD §8 critère 6) : au plus +1,5 s, et toujours sous la limite de 15 s du moteur.
const SURCOUT_MAX_MS = 1500;
// Seuil à la vitesse de la machine (29/11/2026) : sur un runner GitHub chargé, la semaine de base prend 8 à 9 s au lieu
// de 3 et le même surcoût relatif dépasse 1,5 s (1 504 et 1 544 ms mesurés). Plancher 1,5 s, sinon 20 % de la base.
const surcoutMax = baseMs => Math.max(SURCOUT_MAX_MS, Math.round(0.2 * baseMs));
test('Performance : clôture de semaine (cadence hebdomadaire) avec 5 joueurs proposés et une offre spontanée', { timeout: 600000 }, () => {
  const mesure = liste => {
    const jeu = ouvrir({ hebdomadaire: true, testVm: true });
    try {
      const m = creer(jeu, CLUB), { semaine } = outils(jeu);
      if (liste) {
        for (const p of m.squad.filter(x => !x.sale.blocked).slice(0, 5)) jeu.call('sale_list', { playerId: p.id, listed: true });
        regler(x => { x.spontanees.chanceSemaine = 1; x.spontanees.semaineMin = 0; x.spontanees.maxParSaison = 99; });
      }
      semaine(); // première clôture (préchauffe)
      const t = []; let dernier = null;
      for (let k = 0; k < 2; k++) { const d = Date.now(); dernier = semaine(); t.push(Date.now() - d); }
      return { ms: Math.min(...t), offres: dernier.sales.offers.length, sp: dernier.sales.offers.filter(o => o.spontaneous).length };
    } finally { restaurer(); jeu.fermer(); }
  };
  // Chrono au meilleur de 3 mesures, comme la cadence journalière ci-dessous (accord de Léo via le directeur, 01/12/2026) :
  // une charge ponctuelle du runner ne doit pas faire échouer le test (2 échecs sur 15 runs de main : 1 763 ms pour 1 500 et
  // 2 347 ms pour 2 334). Le seuil (surcoutMax) est inchangé.
  const essais = [];
  for (let i = 0; i < 3; i++) essais.push({ sans: mesure(false), avec: mesure(true) });
  const { sans, avec } = essais.reduce((a, b) => (b.avec.ms - b.sans.ms < a.avec.ms - a.sans.ms ? b : a));
  console.log(`clôture de semaine : sans liste ${sans.ms} ms, avec 5 joueurs proposés ${avec.ms} ms (${avec.offres} offres, ${avec.sp} spontanée ; surcoûts des 3 mesures : ${essais.map(e => e.avec.ms - e.sans.ms).join(' / ')} ms)`);
  for (const e of essais) assert.ok(e.avec.offres >= 5 && e.avec.sp >= 1, JSON.stringify(e.avec));
  assert.ok(avec.ms - sans.ms <= surcoutMax(sans.ms), `surcoût ${avec.ms - sans.ms} ms > ${surcoutMax(sans.ms)} ms`);
  assert.ok(avec.ms < 15000);
});

// Cadence journalière (celle du jeu) : deux carrières identiques jusqu'à la même semaine, l'une avec 5 joueurs proposés
// et une offre spontanée forcée ; on compare la journée qui clôt cette semaine (même date, même calendrier).
test('Performance et courrier : cadence journalière, clôture de semaine par « advance_day » avec 5 joueurs proposés', { timeout: 900000 }, () => {
  const mesure = liste => {
    const jeu = ouvrir({ testVm: true });
    try {
      let m = creer(jeu, CLUB);
      m = jusquAuMatch(jeu, m); // première semaine de la carrière : même calendrier avec ou sans liste
      if (liste) {
        for (const p of m.squad.filter(x => !x.sale.blocked).slice(0, 5)) m = jeu.call('sale_list', { playerId: p.id, listed: true });
        assert.equal(m.sales.listed.length, 5);
        regler(x => { x.spontanees.chanceSemaine = 1; x.spontanees.semaineMin = 0; x.spontanees.maxParSaison = 99; });
      }
      m = jouerLeMatch(jeu, m);
      const w = m.meta.week; let cloture = null;
      for (let j = 0; j < 12 && m.meta.week === w; j++) {
        m = jeu.regler(m);
        if (m.meta.week !== w) break;
        assert.equal(m.meta.calendarCadence?.canAdvance, true, 'journée autorisée');
        const jour = m.meta.calendarToday, d = Date.now();
        m = jeu.call('advance_day', { fromDate: jour });
        if (m.meta.week !== w) cloture = { jour, ms: Date.now() - d };
      }
      assert.ok(cloture, 'semaine close par advance_day');
      // Courrier « offre_transfert » en Réception (nature info : n'arrête pas « Continuer »).
      for (let j = 0; liste && j < 3 && !m.clubLife?.clubMail?.mails?.some(x => x.type === 'offre_transfert'); j++) {
        m = jeu.regler(m); if (m.meta.calendarCadence?.matchReady && m.next) break;
        m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
      }
      return { ...cloture, offres: m.sales.offers.map(o => o.name), mail: m.clubLife?.clubMail?.mails?.find(x => x.type === 'offre_transfert') ?? null };
    } finally { restaurer(); jeu.fermer(); }
  };
  // Chrono au meilleur de 3 mesures (comme #1324) : une charge ponctuelle du PC ne doit pas faire échouer le test.
  const essais = [];
  for (let i = 0; i < 3; i++) essais.push({ sans: mesure(false), avec: mesure(true) });
  const meilleur = essais.reduce((a, b) => (b.avec.ms - b.sans.ms < a.avec.ms - a.sans.ms ? b : a));
  const { sans, avec } = meilleur;
  console.log(`clôture de semaine (advance_day du ${avec.jour}) : sans liste ${sans.ms} ms, avec 5 joueurs proposés ${avec.ms} ms (surcoûts des 3 mesures : ${essais.map(e => e.avec.ms - e.sans.ms).join(' / ')} ms)`);
  for (const e of essais) assert.equal(e.avec.jour, e.sans.jour, 'même journée de clôture');
  assert.ok(avec.ms - sans.ms <= surcoutMax(sans.ms), `surcoût ${avec.ms - sans.ms} ms > ${surcoutMax(sans.ms)} ms`);
  assert.ok(avec.ms < 15000);
  assert.ok(avec.offres.length >= 5, 'offres reçues : ' + avec.offres.length);
  const mail = avec.mail;
  assert.ok(mail, 'courrier reçu');
  assert.equal(mail.nature, 'info'); assert.equal(mail.arret, false); assert.equal(mail.ecran, 'ventes');
  assert.ok(avec.offres.some(nom => mail.sujet.includes(nom)), mail.sujet);
});
