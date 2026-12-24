'use strict';
// Observations et missions payées pendant une avant-saison (16/12/2026) : le travail du recruteur n'avançait qu'à la
// clôture d'une journée jouée, un rapport « après 1 semaine » restait « en cours » jusqu'à la saison. Chaque lundi franchi
// compte désormais pour une semaine (avant-saison.cjs), avec le courrier habituel. Journal : marque `rapportsAvantSaison`.
process.env.CD_HARNAIS_COURRIER_LU = '1';
const { test } = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const CLUB = 29;
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')'));
const jobs = jeu => lire(jeu, 'S.playerKnowledge?.jobs??[]');
const statuts = jeu => jobs(jeu).map(j => j.status);
const courriers = (jeu, titre) => lire(jeu, 'S.manager.inbox').filter(m => m.title === titre);
const jusquAu = (jeu, model, jour) => {
  while (model.meta.calendarToday < jour) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  return model;
};
const observer = (jeu, model, playerId) => jeu.call('observe_player', { playerId, confirmed: true, context: { season: model.meta.season, week: model.meta.week, club: CLUB } });

function preparer(t) {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-observation-'));
  let jeu = ouvrir({ testVm: true, dataDir });
  t.after(() => { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); });
  const model = jeu.regler(jeu.call('new_career', { club: CLUB, mode: 'world-champ' }));
  return { get jeu() { return jeu; }, model, recharger() { jeu.fermer(); jeu = ouvrir({ testVm: true, dataDir }); return jeu.call('snapshot'); } };
}

test('avant-saison : le rapport arrive au lundi annoncé avec son courrier, un à la fois, rechargement compris', t => {
  const partie = preparer(t);
  let { model } = partie, jeu = partie.jeu;
  assert.equal(model.meta.calendarToday, '2026-07-13', 'lundi de reprise');
  const [a, b] = model.market.slice(0, 2).map(p => p.id);
  model = observer(jeu, model, a);
  model = observer(jeu, model, b);
  const cash = model.finance.cash;
  assert.match(courriers(jeu, 'Observation confiée au recruteur').map(m => m.body).join('|'), /après 2 semaine/, 'la 2e observation attend son tour : délai annoncé 2 semaines');
  model = jusquAu(jeu, model, '2026-07-19');
  assert.deepEqual(statuts(jeu), ['active', 'queued'], 'dimanche : rien encore');
  model = jusquAu(jeu, model, '2026-07-20');
  assert.deepEqual(statuts(jeu), ['done', 'active']);
  assert.equal(courriers(jeu, 'Rapport d’observation disponible').length, 1);
  assert.deepEqual(model.decisions.recruitment.reports.map(r => r.playerId), [a], 'onglet Rapports rempli');
  model = partie.recharger(); jeu = partie.jeu;
  assert.deepEqual(statuts(jeu), ['done', 'active'], 'rechargement : même file');
  model = jusquAu(jeu, model, '2026-07-27');
  assert.deepEqual(statuts(jeu), ['done', 'done']);
  assert.deepEqual(model.decisions.recruitment.reports.map(r => r.playerId).sort(), [a, b].sort());
  assert.equal(model.finance.cash, cash, 'rien n’est repayé');
});

test('avant-saison : une observation bloquée d’une carrière en cours aboutit sans repayer', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  model = observer(jeu, model, model.market[0].id);
  const cash = model.finance.cash;
  // Ligne d'avant la marque : l'ancien comportement, rien n'avance (rejeu à l'identique d'une ancienne carrière).
  jeu.bridge.vm.run('globalThis.nativeAncienRapportsAvantSaison=true');
  model = jusquAu(jeu, model, '2026-08-06');
  assert.deepEqual(statuts(jeu), ['active'], 'état bloqué reproduit : 24 jours plus tard, toujours en cours');
  jeu.bridge.vm.run('delete globalThis.nativeAncienRapportsAvantSaison');
  model = jusquAu(jeu, model, '2026-08-10');
  assert.deepEqual(statuts(jeu), ['done']);
  assert.equal(model.finance.cash, cash);
  assert.equal(courriers(jeu, 'Rapport d’observation disponible').length, 1);
});

test('avant-saison : « jusqu’à la saison » fait passer mission et observations', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  model = jeu.call('scout_mission', { family: 7, maxAge: 40, budget: 10000000, maxWage: 100000, confirmed: true });
  model = observer(jeu, model, model.market[0].id);
  model = jeu.call('preseason_advance', { fromDate: model.meta.calendarToday, until: 'saison' });
  assert.equal(model.meta.preseason, undefined, 'saison ouverte');
  assert.deepEqual(statuts(jeu), ['done']);
  assert.deepEqual(lire(jeu, 'S.manager.missions').map(j => j.status), ['done']);
});

test('journal : la marque est écrite pour les commandes et les jours avancés, et lue au rejeu', () => {
  const worker = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'worker.cjs'), 'utf8');
  assert.equal(worker.match(/rapportsAvantSaison:true/g)?.length, 2);
  assert.ok(require('../native/engine/journal-marques.cjs').MARQUES.some(m => m.ancien === 'nativeAncienRapportsAvantSaison' && m.marque === 'rapportsAvantSaison'), 'marque au registre du rejeu');
});
