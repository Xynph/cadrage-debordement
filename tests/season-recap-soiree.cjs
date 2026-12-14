'use strict';

// Soirée de fin de saison (maquette A du 14/12/2026) : révélation, départs et arrivées du 1er juillet, saison suivante.
// Lecture seule : le récap ne change ni l'état ni la suite de la carrière.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : le récap nomme la révélation, les départs et arrivées du 1er juillet, la saison suivante', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 13);
  const run = src => jeu.bridge.vm.run(src);
  run(`S = { ...S, season: 3, phase: 'ended', worldMode: JSON.parse(JSON.stringify(S.worldMode)) };`);

  // Un jeune ayant joué (révélation), un vétérinaire qui arrête, un contrat qui s'achève, une recrue signée en pré-contrat.
  const ids = JSON.parse(run(`JSON.stringify((() => {
    const joueurs = club().players, saison = S.season;
    S.matchNotes = { version: 2, saison, joueurs: {}, detail: {}, passees: {}, confiance: {}, semaine: null, recompenses: [], dernier: null, reg: {}, regJ: {}, equipes: {}, saisons: [] };
    const [jeune, ancien, echu, autre] = joueurs;
    jeune.age = 19; ancien.age = 35; ancien.dev = { ...(ancien.dev || {}), retireAge: 36 };
    echu.age = 27; echu.contractEnd = saison; autre.contractEnd = saison;
    S.manager.recapContrats = { season: saison, choix: { [echu.id]: 'liberer', [autre.id]: 'prolonger' } };
    for (const p of [ancien, echu, jeune]) S.matchNotes.joueurs[p.id] = { s: [20, 70 * 20 + 0, 1500, 2, 0, 0, 1, 0, 0, 0, 12] };
    S.matchNotes.joueurs[echu.id] = { s: [20, 79 * 20, 1500, 2, 0, 0, 1, 0, 0, 0, 12] };
    S.matchNotes.joueurs[jeune.id] = { s: [18, 75 * 18, 1300, 4, 0, 0, 2, 0, 0, 0, 20] };
    const autreClub = S.clubs.find(c => c.id !== S.club);
    const recrue = autreClub.players[0];
    S.calendrierMutations = { version: 1, seq: 1, supplementaires: { saison, ids: [] }, preContrats: [{
      id: 'pre-1', sens: 'arrivee', etat: 'signe', clubId: S.club, playerId: recrue.id, nom: recrue.name, pos: recrue.pos,
      autreId: autreClub.id, autre: autreClub.name, saison, salaire: 250000, annees: 2, prime: 0, arrivee: (2026 + saison) + '-07-01' }] };
    return { jeune: jeune.id, ancien: ancien.id, echu: echu.id, autre: autre.id, recrue: recrue.id, effectif: joueurs.length };
  })())`));

  const avant = JSON.stringify(run('JSON.stringify(S)'));
  const recap = jeu.call('snapshot').seasonRecap;
  assert.equal(JSON.stringify(run('JSON.stringify(S)')), avant, 'lecture seule : S est identique');
  const s = recap.soiree;
  assert.ok(s, 'le récap porte la soirée');
  assert.equal(recap.players.seasonPlayer?.id, ids.echu, 'le meilleur joueur est l’autre');
  assert.equal(s.revelation?.id, ids.jeune, 'la révélation est le jeune le mieux noté, hors meilleur joueur');
  assert.ok(s.revelation.moyenne > 0 && s.revelation.matchs === 18);
  const raisons = Object.fromEntries(s.departs.map(d => [d.id, d.raison]));
  assert.equal(raisons[ids.ancien], 'retraite');
  assert.equal(raisons[ids.echu], 'contrat');
  assert.equal(raisons[ids.autre], undefined, 'un contrat qu’on prolonge ne part pas');
  assert.equal(s.arrivees.length, 1);
  assert.equal(s.arrivees[0].id, ids.recrue);
  assert.ok(s.arrivees[0].de, 'le club d’origine est nommé');
  assert.equal(s.prochaine.label, '2029-2030'.replace('2029-2030', recap.label.replace(/\d{4}-\d{4}/, m => `${+m.slice(0, 4) + 1}-${+m.slice(5) + 1}`)));
  assert.equal(s.prochaine.effectif, ids.effectif - s.departs.length + 1);
  assert.ok(s.prochaine.masse > 0);
});
