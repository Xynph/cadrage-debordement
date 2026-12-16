'use strict';
// Sélectionneur seul créé tel quel (jamais de club) : le club de la partie lui est proposé comme les autres (14/12/2026). Chaque issue
// d'une candidature à ce club doit laisser une carrière qui se sauvegarde et se recharge après la saison suivante :
//   - il signe avec ce club (mandat « double », sauvegarde valide) ;
//   - ce club refuse (rejected), il refuse l'offre (declined), annule (cancelled) ou l'offre expire (expired), puis il signe ailleurs.
// Carrière : CD_FIN_SAISON_SANS_PASSE=<export à la fin de la saison> (sinon la sauvegarde générée par scripts/generer-sauvegardes-retour-club.cjs, mise en cache).
// Chaque issue joue une saison entière (~2 min 15 en CI) : les cinq ensemble (670 à 685 s sur un runner ordinaire) dépassaient
// la limite de 900 s d'une suite sur un runner plus lent (run 49868777443, toutes les suites du lot ×1,33). Réparties en
// tranches (tests/selection-retour-club-sans-passe-1..4.cjs) : les tranches ensemble jouent exactement les mêmes cinq essais.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { test, before, after } = require('node:test');
const M = require('./carriere-monde.cjs');
const { lire } = require('./fin-de-saison-retour-club.cjs');

let texte, jeu;
const vm = e => jeu.bridge.vm.run(e);

function ouvrir() {
  jeu?.fermer();
  jeu = M.ouvrir({ seed: 4242, testVm: true, simulation: true }); // pas de sauvegarde du jeu à chaque commande (export et import sont explicites ici)
  const model = jeu.regler(jeu.call('import', { text: texte }));
  assert.equal(model.meta.phase, 'ended');
  assert.equal(vm('managerMobilitySansPasse()'), true, 'aucun club dirigé avant');
  if (!vm('managerMobilityActive()')) jeu.call('manager_career_activate', { context: model.clubLife.managerCareer.context });
  return jeu.regler(jeu.call('snapshot'));
}
const contexte = model => model.clubLife.managerCareer.context;
// Le club de la partie accepte (réputation et finances favorables) ou refuse (caisse en négatif).
const accueil = oui => vm(oui
  ? 'worldClub(S.club).reputation=20;worldClub(S.club).coachConfidence=0;S.clubs[S.club].cash=Math.max(S.clubs[S.club].cash,1e7)'
  : 'S.clubs[S.club].cash=-1');
function postuler(model, clubId) {
  const r = jeu.brut('manager_career_apply', { context: contexte(model), clubId });
  assert.equal(r.ok, true, r.error);
  return jeu.regler(r.model);
}
const candidature = (model, clubId) => model.clubLife.managerCareer.applications.find(a => a.clubId === clubId);
function accepter(model, offre) {
  const r = jeu.brut('manager_career_accept', { context: contexte(model), offerId: offre.id, confirmed: true });
  assert.equal(r.ok, true, r.error);
  return jeu.regler(r.model);
}
function saisonSuivante(model) {
  for (let n = 0; n < 120 && !model.meta.canAdvanceSeason; n++) {
    const today = model.meta.calendarToday, match = model.international.currentManagedFixture;
    const jour = !!match && match.date === today;
    const r = jour ? jeu.brut('national_play_match', { fromDate: today, fixtureId: match.id }) : jeu.brut('advance_until_event', { fromDate: today });
    assert.equal(r.ok, true, today + ' : ' + r.error);
    model = r.model;
  }
  assert.equal(model.meta.canAdvanceSeason, true);
  const r = jeu.brut('next_season', { confirmed: true });
  assert.equal(r.ok, true, r.error);
  return jeu.regler(r.model);
}
// Sauvegarde puis rechargement : la validation de la carrière accepte l'état.
function rechargement() {
  const sauve = jeu.call('export').meta.exportText;
  const r = jeu.brut('import', { text: sauve });
  assert.equal(r.ok, true, 'rechargement : ' + r.error);
  return jeu.regler(r.model);
}
function autreClub(model) {
  const o = model.clubLife.managerCareer.opportunities.find(c => c.clubId !== vm('S.club'));
  assert.ok(o, 'un autre club est proposé');
  // Un autre club accepte (réputation et finances favorables).
  vm('(()=>{const id=' + o.clubId + ',w=worldClub(id),c=S.clubs[id];w.reputation=5;w.coachConfidence=0;w.debt=0;c.cash=Math.max(c.cash,1e8)})()');
  return o.clubId;
}

// Issues de chaque tranche : leur réunion est la liste des cinq issues de l'ancien essai unique. Répartition choisie pour que
// le rejeu tests/ci-shard-replay.cjs, avec les poids mesurés des tranches, reste sous ses plafonds.
const ISSUES = ['signe', 'rejected', 'declined', 'cancelled', 'expired'];
const TRANCHES = [['signe', 'expired'], ['rejected'], ['declined'], ['cancelled']];
function lancer(numero) {
const issues = TRANCHES[numero - 1];
assert.ok(issues, 'tranche inconnue : ' + numero);
assert.deepEqual(TRANCHES.flat().sort(), ISSUES.slice().sort(), 'les tranches couvrent chaque issue une fois');
before(() => {
  if (process.env.CD_FIN_SAISON_SANS_PASSE) { texte = fs.readFileSync(process.env.CD_FIN_SAISON_SANS_PASSE, 'utf8'); return; }
  texte = lire('selection');
});
after(() => { jeu?.fermer(); });

if (issues.includes('signe')) test('signe avec le club de la partie : mandat double, sauvegarde et rechargement valides', { timeout: 1800000 }, () => {
  let model = ouvrir();
  const club = vm('S.club');
  accueil(true);
  model = postuler(model, club);
  const offre = candidature(model, club);
  assert.equal(offre.status, 'offered');
  model = accepter(model, offre);
  model = saisonSuivante(model);
  assert.equal(model.international.role, 'dual');
  assert.equal(model.club.id, club);
  rechargement();
  assert.equal(vm('S.national.role.club'), true);
});

for (const statut of ['rejected', 'declined', 'cancelled', 'expired'].filter(s => issues.includes(s))) {
  test('candidature au club de la partie « ' + statut + ' », puis signature ailleurs : sauvegarde valide à la saison suivante', { timeout: 1800000 }, () => {
    let model = ouvrir();
    const club = vm('S.club');
    if (statut === 'rejected') {
      accueil(false);
      model = postuler(model, club);
      assert.equal(candidature(model, club).status, 'rejected');
    } else if (statut === 'declined') {
      accueil(true);
      model = postuler(model, club);
      const r = jeu.brut('manager_career_decline', { context: contexte(model), offerId: candidature(model, club).id });
      assert.equal(r.ok, true, r.error);
      model = jeu.regler(r.model);
      assert.equal(candidature(model, club).status, 'declined');
    } else if (statut === 'cancelled') {
      accueil(true);
      model = postuler(model, club);
      model = accepter(model, candidature(model, club));
      const r = jeu.brut('manager_career_cancel', { context: contexte(model) });
      assert.equal(r.ok, true, r.error);
      model = jeu.regler(r.model);
      assert.equal(candidature(model, club).status, 'cancelled');
    } else {
      // Offre d'une saison passée devenue « expired » : posée telle que le moteur l'écrit.
      vm("S.managerMobility.applications.push({id:'job-'+S.season+'-'+S.club,season:S.season,fromClub:S.club,clubId:S.club,status:'expired',reason:'expired',reputation:50,risk:50,affinity:50,coachChanges:0})");
      model = jeu.regler(jeu.call('snapshot'));
      rechargement();
    }
    const ailleurs = autreClub(model);
    model = postuler(model, ailleurs);
    model = accepter(model, candidature(model, ailleurs));
    model = saisonSuivante(model);
    assert.equal(model.international.role, 'dual');
    assert.equal(model.club.id, ailleurs);
    rechargement();
    assert.equal(vm('S.national.role.club'), true);
  });
}
}
module.exports = { lancer, ISSUES, TRANCHES };
