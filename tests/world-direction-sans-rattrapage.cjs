'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');

test('Monde : reprendre après J3 conserve la confiance et le bilan absent', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    const depart = creer(jeu, 88);
    jeu.call('preseason_advance', { fromDate: depart.meta.calendarToday, until: 'saison' });
    const { run } = jeu.bridge.vm;
    run(`{
      const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), CDWorldCareer.active,
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const entry = CDWorldCareer.multiplex(S).entry;
      const stats = [4, 3].map(goals => ({ ...makeStats(), goals, goalAttempts: goals,
        conversions: 0, conversionAttempts: 0, drops: 0 }));
      // Une sauvegarde de la base avec les résultats officiels de J3 et une dépense ultérieure.
      for (const f of S.worldMode.fixtures.filter(f => f.week < 3)) {
        S.round = f.week;
        S.history.push(entry(f, { pair: [f.homeId, f.awayId], score: [12, 9], tries: [0, 0],
          stats, weather: 'Sec', duration: 80 }));
      }
      S.worldMode.week = 3;
      calendrier.planStages(S);
      calendrier.sync(S);
      club().cash = 0;
      S.trust = 55;
    }`);
    assert.equal(run('club().played'), 3);
    assert.equal(run('S.careerManagement.boardHistory.length'), 0);
    const ancien = jeu.call('export').meta.exportText;
    jeu.call('import', { text: ancien });
    assert.deepEqual(JSON.parse(run('JSON.stringify([S.trust, S.careerManagement.boardHistory])')),
      [55, []], 'la reprise conserve la confiance et le journal de la direction');
  } finally {
    jeu.fermer();
  }
});
