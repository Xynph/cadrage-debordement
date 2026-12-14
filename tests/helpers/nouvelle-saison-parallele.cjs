'use strict';
// Outils des essais « Nouvelle saison » et été des sélections (tests/nouvelle-saison-parallele*.cjs, 14/12/2026) :
// fin de saison 1 synthétique, intersaison jour par jour jusqu'au bouton, clic, été vécu jusqu'à l'ouverture.
const assert = require('node:assert/strict');
const { preparerFin } = require('./fin-de-saison-monde.cjs');

const OUVERTURE = '2027-08-16';
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')') ?? 'null');
const jourDuJeu = jeu => lire(jeu, 'new Date(CDReprise.today(S)*864e5).toISOString().slice(0,10)');
const dateNationale = jeu => lire(jeu, 'S.national.career.date');
const enEte = jeu => lire(jeu, '!!CDPreseason.pending(S)');
const amicauxJoues = jeu => lire(jeu, 'S.reprise.amicaux?.matchs ?? []');

// Fin de saison 1 (résultats synthétiques) : sélections au jour du club, comme à la fin d'une vraie saison.
function finDeSaison(jeu, club) {
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' }));
  jeu.bridge.vm.run('CDPreseason.open(S);CDReprise.handover(S)');
  preparerFin(jeu);
  jeu.bridge.vm.run('nativeNationalTo(' + JSON.stringify(jourDuJeu(jeu)) + ')');
  return jeu.regler(jeu.call('snapshot'));
}

// Le match de la sélection dirigée du jour se joue avant d'avancer, jamais sauté.
function jouerSelection(jeu, model, joues) {
  const match = model.international?.currentManagedFixture;
  if (match && match.date === dateNationale(jeu)) {
    model = jeu.regler(jeu.call('national_play_match', { fromDate: match.date, fixtureId: match.id }));
    joues.push(match.id);
  }
  return model;
}

// Un jour (ou une semaine, `pas: 'semaine'`, commande d'avant-saison) d'intersaison ou d'été.
function avancer(jeu, model, joues, pas) {
  model = jouerSelection(jeu, model, joues);
  const ete = lire(jeu, 'CDPreseason.pending(S)?.today ?? null');
  if (ete && pas === 'semaine') return jeu.regler(jeu.call('preseason_advance', { fromDate: ete, until: 'semaine' }));
  return jeu.regler(jeu.call('advance_day', { fromDate: ete ?? dateNationale(jeu) }));
}

// Intersaison jusqu'au bouton, clic, été jusqu'à l'ouverture (ou `jours` jours d'été au plus).
// h.jeu : le jeu ouvert (remplaçable par `milieu`, appelé au 10e jour d'été, pour un rechargement).
// continuer : au 2e jour d'été, « Continuer » remplace l'avance d'un jour. bouton : le modèle complet dit le bouton grisé avant la reprise, ouvert ce jour-là ; refus : l'avance d'un jour est refusée.
function saison(h, model, { reprise, joues = [], milieu = null, refus = false, bouton = false, pas = 'jour', jours: max = 90, continuer = false }) {
  const jeu = () => h.jeu;
  const vus = [jourDuJeu(jeu())];
  assert.equal(lire(jeu(), 'CDReprise.jourOuverture(S)'), reprise, 'jour où « Nouvelle saison » s\'ouvre');
  while (dateNationale(jeu()) < reprise) {
    if (bouton) assert.equal(model.meta.canAdvanceSeason, false, 'bouton grisé avant la reprise (' + dateNationale(jeu()) + ')');
    model = avancer(jeu(), model, joues, 'jour');
    vus.push(jourDuJeu(jeu()));
  }
  assert.equal(dateNationale(jeu()), reprise, 'l\'intersaison s\'arrête au jour de la reprise');
  if (bouton) assert.equal(model.meta.canAdvanceSeason, true, 'bouton ouvert au jour de la reprise');
  if (refus) {
    const r = jeu().brut('advance_day', { fromDate: reprise });
    assert.equal(r.ok, false);
    assert.match(r.error, /Commence la saison suivante/);
    assert.equal(dateNationale(jeu()), reprise, 'le refus ne bouge pas la date');
  }

  model = jeu().regler(jeu().call('next_season', { confirmed: true }));
  assert.equal(model.meta.season, 2);
  assert.equal(jourDuJeu(jeu()), reprise, 'pas de recul au clic');
  assert.equal(dateNationale(jeu()), reprise, 'sélections au jour du club');
  vus.push(jourDuJeu(jeu()));
  for (let n = 0; enEte(jeu()) && n < max; n++) {
    if (n === 10 && milieu) model = milieu(model);
    if (n === 1 && continuer) {
      // « Continuer » (avance jusqu'au prochain événement) en été : la date avance, les sélections la suivent.
      const avant = jourDuJeu(jeu());
      const r = jeu().brut('advance_until_event', { fromDate: avant });
      assert.equal(r.ok, true, 'Continuer en été : ' + r.error);
      model = jeu().regler(r.model);
      assert.ok(jourDuJeu(jeu()) > avant, 'Continuer avance la date en été');
    } else model = avancer(jeu(), model, joues, pas);
    if (!enEte(jeu())) break;
    const jour = jourDuJeu(jeu());
    assert.equal(dateNationale(jeu()), jour, 'sélections au jour du club, ' + jour);
    vus.push(jour);
  }
  vus.push(jourDuJeu(jeu()));
  for (let i = 1; i < vus.length; i++) assert.ok(vus[i] >= vus[i - 1], 'recul : ' + vus[i - 1] + ' -> ' + vus[i]);
  if (max >= 90) {
    assert.equal(jourDuJeu(jeu()), OUVERTURE, 'été vécu jusqu\'à l\'ouverture');
    assert.equal(dateNationale(jeu()), OUVERTURE);
    assert.equal(lire(jeu(), '(validateCareer(S),true)'), true);
  }
  return { model, vus };
}

module.exports = { OUVERTURE, lire, jourDuJeu, dateNationale, enEte, amicauxJoues, finDeSaison, jouerSelection, avancer, saison };
