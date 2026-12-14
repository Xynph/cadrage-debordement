'use strict';
// Retour en club du sélectionneur seul (décision de Léo, 14/12/2026) : qui a quitté son club pour « se consacrer à la
// sélection » postule à un club comme dans FM, est pris, et joue avec lui ; la sélection est gardée (mandat « double »).
// Un relevé du 12/12 disait ce départ « sans retour » : sur main, `manager_career_apply` répond « réservée au manager
// d’un club » et aucun poste de club n'est offert (essai rouge avant ce lot).
//   1. Fin de la saison du club (phase « ended »), puis départ de club : « Sélection seule » (national_take_job, role nation).
//      Carrière existante dans cet état comprise : sans candidatures activées (mobilité éteinte), elles s'ouvrent d'elles-mêmes.
//   2. Postes de club lus par l'écran (clubLife.managerCareer) : ouverts, un club au moins accepte, le club quitté exclu.
//   3. Candidature refusée hors fenêtre ; candidature acceptée, offre confirmée.
//   4. Intersaison jouée (matchs de la sélection compris), « Saison suivante » : le mandat devient « double », le club est
//      le nouveau, la sélection est la même, la prise de poste est au parcours ; le jeu avance avec ce club.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrirSaison, jouerSaison } = require('./helpers/carriere-reprise.cjs');

test('sélection seule : postes de club, candidature, prise de poste, jeu avec le club', { timeout: 1800000 }, () => {
  let { jeu, model } = ouvrirSaison({ graine: 4242, saison: 1, carriere: { mode: 'world-champ', club: 102, start: 'premiers-clubs' } });
  const vm = e => jeu.bridge.vm.run(e);
  try {
    model = jouerSaison(jeu, model);
    model = jeu.regler(jeu.call('snapshot')); // modèle complet (la reprise rapide n'envoie ni sélections ni carrière du manager)
    assert.equal(model.meta.phase, 'ended', 'saison du club terminée');
    const ancien = model.club.id;
    const nation = model.international.jobs.find(j => j.status !== 'en_place').nation;

    // 1. Départ de club, mobilité éteinte (carrière créée sans l'activer).
    assert.equal(vm('managerMobilityActive()'), false, 'mobilité éteinte au départ du club');
    let r = jeu.brut('national_take_job', { role: 'nation', nation, confirmed: true });
    assert.equal(r.ok, true, r.error);
    model = jeu.regler(r.model);
    assert.equal(model.international.role, 'nation');
    assert.equal(vm('S.national.role.club'), false);

    // 2. Postes de club.
    const mc = model.clubLife.managerCareer;
    assert.equal(mc.active, true, 'candidatures activées sans réglage');
    assert.equal(mc.window, true, 'candidatures ouvertes après la saison');
    assert.ok(mc.opportunities.length > 0, 'des postes de club sont offerts');
    assert.ok(mc.opportunities.every(o => o.clubId !== ancien), 'le club quitté n’est pas proposé');
    const cible = mc.opportunities.find(o => o.accepted);
    assert.ok(cible, 'au moins un club accepte ce manager');

    // 3. Candidature, offre, confirmation.
    r = jeu.brut('manager_career_apply', { context: mc.context, clubId: cible.clubId });
    assert.equal(r.ok, true, r.error);
    model = jeu.regler(r.model);
    const offre = model.clubLife.managerCareer.applications.find(a => a.clubId === cible.clubId);
    assert.equal(offre.status, 'offered', 'offre reçue');
    r = jeu.brut('manager_career_accept', { context: model.clubLife.managerCareer.context, offerId: offre.id, confirmed: true });
    assert.equal(r.ok, true, r.error);
    model = jeu.regler(r.model);
    assert.equal(model.clubLife.managerCareer.pending.toClub, cible.clubId, 'prise de poste annoncée pour la saison suivante');
    assert.equal(model.international.role, 'nation', 'sélectionneur seul jusqu’à la saison suivante');

    // 4. Intersaison, puis « Saison suivante ».
    for (let n = 0; n < 120 && !model.meta.canAdvanceSeason; n++) {
      const today = model.meta.calendarToday, match = model.international.currentManagedFixture;
      const jour = !!match && match.date === today;
      r = jour ? jeu.brut('national_play_match', { fromDate: today, fixtureId: match.id }) : jeu.brut('advance_until_event', { fromDate: today });
      assert.equal(r.ok, true, today + ' : ' + r.error);
      model = r.model;
    }
    assert.equal(model.meta.canAdvanceSeason, true, 'ouverture de la saison atteinte');
    r = jeu.brut('next_season', { confirmed: true });
    assert.equal(r.ok, true, r.error);
    model = jeu.regler(r.model);
    assert.equal(model.club.id, cible.clubId, 'le manager dirige le nouveau club');
    assert.equal(model.international.role, 'dual', 'mandat double : club et sélection');
    assert.equal(model.international.nation, nation, 'la sélection est gardée');
    assert.equal(vm('S.national.role.club'), true);
    assert.equal(model.clubLife.managerCareer.history.at(-1).toClub, cible.clubId, 'prise de poste au parcours');
    assert.equal(model.meta.canAdvanceSeason, false);

    // Le jeu avance avec ce club : un « Continuer » mène à un match du nouveau club, sans blocage.
    for (let n = 0; n < 30; n++) {
      const avant = model.meta.calendarToday;
      r = jeu.brut('advance_until_event', { fromDate: avant });
      assert.equal(r.ok, true, avant + ' : ' + r.error);
      model = r.model;
      if (model.next) break;
    }
    assert.equal(model.club.id, cible.clubId);
    assert.ok(model.next, 'un match du nouveau club est annoncé');
  } finally { jeu.fermer(); }
});
