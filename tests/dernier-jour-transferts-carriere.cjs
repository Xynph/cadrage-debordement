'use strict';
// Dernier jour des transferts branché dans une vraie carrière Monde (worker.cjs, dernier-jour-mutations.cjs BRANCHEMENT) :
// marqueur posé à la création seulement sur demande (les carrières d'avant n'ont rien : ni vue, ni courrier, ni offre) ;
// le 30 juin, offres de dernière minute déposées dans les offres reçues, courrier « Dernier jour des transferts » (action,
// écran dernier_jour), rumeurs ; Accepter / Refuser par sale_answer (commande existante), garde de vente revérifiée ; le
// 1er juillet, clôture : offres sans réponse tombées, vraies pistes conclues, fausses démenties.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

function carriere(marque) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, internationalCareer: false, dernierJourTransferts: marque });
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102 }));
  preparerFin(jeu, { derniereSemaine: true });
  let model = jeu.regler(jeu.call('snapshot'));
  const L = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')') ?? 'null');
  // Jour par jour jusqu'à `date` (comprise).
  const jusqua = date => {
    for (let garde = 0; garde < 12 && L('CDWorldCareer.calendarToday(S)') < date; garde++) {
      const r = jeu.brut('advance_day', { fromDate: L('CDWorldCareer.calendarToday(S)') });
      assert.ok(r.ok, 'avance refusée : ' + r.error);
      model = jeu.regler(r.model);
    }
    assert.equal(L('CDWorldCareer.calendarToday(S)'), date);
    return model;
  };
  return { jeu, L, jusqua, get model() { return model; }, set model(m) { model = m; } };
}

const courriers = m => (m.clubLife?.clubMail?.mails || []).filter(x => x.type === 'transferts_dernier_jour');

test('sans marqueur : rien (ni vue, ni courrier, ni offre de dernière minute)', () => {
  const c = carriere(false);
  const m = c.jusqua('2027-07-01');
  assert.equal(c.L('S.dernierJourTransferts ?? null'), null);
  assert.equal(m.mutations?.dernierJour, undefined);
  assert.deepEqual(courriers(m), []);
  assert.ok(!(m.sales?.offers || []).some(o => String(o.id).startsWith('dj-')));
});

test('avec marqueur : 30 juin, offres, courrier, rumeurs ; accepter, refuser ; 1er juillet, clôture', () => {
  const c = carriere(true);
  assert.deepEqual(c.L('S.dernierJourTransferts'), { version: 1 });
  const veille = c.jusqua('2027-06-29');
  assert.equal(veille.mutations.dernierJour.etat, 'derniers-jours');
  assert.equal(veille.mutations.dernierJour.restants, 1);
  assert.deepEqual(veille.mutations.dernierJour.offres, []);

  let m = c.jusqua('2027-06-30');
  const d = m.mutations.dernierJour;
  assert.equal(d.etat, 'dernier-jour');
  assert.equal(d.restants, 0);
  assert.deepEqual(d.echeances.map(e => e.id), ['sans-club', 'supplementaires', 'jokers', 'prets']);
  assert.ok(d.offres.length >= 1 && d.offres.length <= 2, 'offres : ' + d.offres.length);
  assert.ok(d.fil.some(x => x.type === 'temps-fort'));
  assert.ok(d.fil.some(x => x.type === 'rumeur'), 'au moins une rumeur');
  for (const o of d.offres) {
    assert.equal(o.etat, 'ouverte');
    assert.equal(o.echeance, '2027-06-30');
    // Déposée dans les offres reçues (écran Offre reçue, même commande).
    assert.ok((m.sales.offers || []).some(x => x.id === o.offerId), 'offre reçue ' + o.offerId);
  }
  // Courrier : action, écran du dernier jour, deux réponses.
  const [mail] = courriers(m);
  assert.ok(mail, 'courrier du dernier jour');
  assert.equal(mail.nature, 'action');
  assert.equal(mail.ecran, 'dernier_jour');
  assert.equal(mail.sujet.includes('transferts'), true);
  assert.deepEqual(mail.reponses.map(r => r.id), ['voir', 'laisser']);
  assert.ok(!/mutation/i.test(mail.sujet + mail.corps), 'le courrier dit « transferts »');
  // Garde de vente revérifiée : ce que montre la vue = la garde du jeu à l'instant.
  for (const o of d.offres) {
    const raison = c.L(`venteRaisonAccepter(S.economy.offers.find(x=>x.id===${JSON.stringify(o.offerId)}))`);
    assert.equal(o.accept.available, !raison, o.offerId + ' : ' + raison);
  }
  const [a, b] = d.offres;
  if (a.accept.available) {
    const r = c.jeu.brut('sale_answer', { offerId: a.offerId, action: 'accept', confirmed: true });
    assert.ok(r.ok, r.error);
    m = c.model = c.jeu.regler(r.model);
    assert.equal(m.mutations.dernierJour.offres.find(x => x.offerId === a.offerId).etat, 'acceptee');
    assert.ok(m.mutations.dernierJour.fil.some(x => x.type === 'accepte'));
    if (b) {
      // Seconde offre : la garde tient compte de la première vente conclue.
      const vue = m.mutations.dernierJour.offres.find(x => x.offerId === b.offerId);
      const raison = c.L(`venteRaisonAccepter(S.economy.offers.find(x=>x.id===${JSON.stringify(b.offerId)}))`);
      assert.equal(vue.accept.available, !raison);
    }
  }
  const restante = m.mutations.dernierJour.offres.find(x => x.etat === 'ouverte');
  if (restante && b) {
    const r = c.jeu.brut('sale_answer', { offerId: restante.offerId, action: 'decline' });
    assert.ok(r.ok, r.error);
    m = c.model = c.jeu.regler(r.model);
    assert.equal(m.mutations.dernierJour.offres.find(x => x.offerId === restante.offerId).etat, 'refusee');
    assert.ok(m.mutations.dernierJour.fil.some(x => x.type === 'refuse'));
  }
  const ouvertesAvant = m.mutations.dernierJour.offres.filter(x => x.etat === 'ouverte').map(x => x.offerId);

  m = c.jusqua('2027-07-01');
  const f = m.mutations.dernierJour;
  assert.equal(f.etat, 'clos');
  for (const id of ouvertesAvant) {
    assert.equal(f.offres.find(x => x.offerId === id).etat, 'expiree');
    assert.ok(!(m.sales.offers || []).some(x => x.id === id), 'offre tombée à minuit');
  }
  const rumeurs = c.L('S.dernierJourTransferts.courant.rumeurs');
  assert.ok(rumeurs.every(r => ['signe', 'dementi', 'sans-suite'].includes(r.suite)));
  for (const r of rumeurs.filter(x => x.piste === 'fausse')) assert.equal(r.suite, 'dementi');
  for (const r of rumeurs.filter(x => x.suite === 'signe')) {
    assert.equal(r.piste, 'vraie');
    // Le 1er juillet (15/12/2026) l'accord conclu le 30 juin est exécuté ce jour-là : encore en attente, ou déjà chez l'acheteur.
    assert.ok(c.L(`calIAListe('accordsIA').some(a=>a.playerId===${JSON.stringify(r.playerId)}&&a.date==='2027-06-30')||S.clubs[${JSON.stringify(r.interesseId)}].players.some(p=>p.id===${JSON.stringify(r.playerId)})`), 'accord conclu le 30 juin');
  }
  assert.ok(f.bilan && Number.isFinite(f.bilan.total));
  // Plus de courrier le lendemain ; le texte de la vue ne dit jamais « mutation ».
  assert.ok(!/mutation/i.test(JSON.stringify(f)));
});
