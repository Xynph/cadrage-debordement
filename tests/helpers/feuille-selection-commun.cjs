'use strict';
// Feuille de match de la sélection « comme FM » (04/12/2026) : aides des suites tests/feuille-selection*.cjs.
// Même réglage que le club (S.manager.delegation.feuille) : « Je fais moi-même » = le staff n'écrit rien et le match
// de sélection attend 23 joueurs choisis ; feuille gardée dans S.national.sheet (commande national_set_sheet).
const assert = require('node:assert/strict');
const M = require('./carriere-monde.cjs');

const run = (jeu, code) => jeu.bridge.vm.run(code);
const lire = (jeu, code) => JSON.parse(run(jeu, 'JSON.stringify(' + code + ')'));
const VIDE_XV = Array(15).fill(null), VIDE_BANC = Array(8).fill(null);

// Carrière Monde (club 102, graine 4242) au réglage de feuille demandé, puis poste de la première sélection libre
// qui joue (États-Unis, test du 22/08/2026, rassemblement ouvert le 17/08).
function selectionneur(role, mode, options = {}) {
  const jeu = M.ouvrir({ testVm: true, ...options });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs', feuille: mode }));
    const today = model.meta.calendarToday;
    const libres = new Set(model.international.jobs.filter(j => j.status !== 'en_place').map(j => j.nation));
    const match = model.international.editions.flatMap(e => e.fixtures)
      .filter(f => f.date >= today && !f.result && (libres.has(f.homeId) || libres.has(f.awayId)))
      .sort((a, b) => a.date.localeCompare(b.date) || a.id.localeCompare(b.id))[0];
    assert.ok(match, 'une sélection libre joue bientôt');
    const nation = libres.has(match.homeId) ? match.homeId : match.awayId;
    model = jeu.call('national_take_job', { role, nation, confirmed: true });
    assert.equal(model.international.role, role);
    return { jeu, model, nation, match };
  } catch (error) { jeu.fermer(); throw error; }
}

// « Continuer » jusqu'à la condition (rendez-vous et décisions du club réglés en chemin). Le jour d'un amical du club
// (double poste), « Continuer » refuse : « Jour suivant » le laisse à Gabi, comme le manager.
function jusqua(jeu, model, condition, ou) {
  for (let n = 0; n < 30 && !condition(model); n++) {
    const amical = model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical';
    model = jeu.regler(jeu.call(amical ? 'advance_day' : 'advance_until_event', { fromDate: model.meta.calendarToday }));
  }
  assert.ok(condition(model), ou + ' : non atteint au ' + model.meta.calendarToday);
  return model;
}

// Feuille complète : premier joueur libre proposé à chaque place (choix par place du moteur).
function completer(choices) {
  const pris = new Set();
  return [...choices.lineup, ...choices.reserves].map(ids => {
    const id = ids.find(x => !pris.has(x)) ?? null;
    if (id) pris.add(id);
    return id;
  });
}
const poser = (jeu, feuille) => jeu.brut('national_set_sheet', {
  lineup: feuille.slice(0, 15), reserves: feuille.slice(15),
});
// Joueurs entrés en jeu pour la sélection dirigée (apparitions du moteur : le XV, puis les premiers remplaçants dans l'ordre).
const jouee = (jeu, fixtureId, nation) =>
  lire(jeu, `S.national.career.appearances.find(r=>r.fixtureId===${JSON.stringify(fixtureId)}&&r.nation===${JSON.stringify(nation)})?.playedIds||null`);

module.exports = { assert, M, run, lire, VIDE_XV, VIDE_BANC, selectionneur, jusqua, completer, poser, jouee };
