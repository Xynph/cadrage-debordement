'use strict';
// Amicaux confiés au staff (lot 1), saison 2 : l'été est vécu jour par jour (lot 4) ; les amicaux laissés au staff sont
// disputés et leurs blessés soignés semaine par semaine jusqu'à l'ouverture.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

const effectif = jeu => A.lire(jeu, 'Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,{nom:p.name,blessure:p.injury||0}]))');
const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux??null');

test('Nouvelle saison : les amicaux de l’été laissés au staff sont disputés et soignés jusqu’à l’ouverture', { timeout: 1800000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    let model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    assert.ok(model.meta.preseason, 'été vécu');
    for (let i = 0; i < 90 && model.meta.preseason; i++) { model = jeu.regler(model); model = jeu.call('advance_day', { fromDate: model.meta.calendarToday }); }
    const b = amicaux(jeu), ouverture = A.lire(jeu, 'CDWorldCareer.calendarToday(S)');
    assert.equal(b.season, 2);
    const passes = b.matchs.filter(m => m.date <= ouverture);
    assert.ok(passes.length >= 1, 'au moins un amical avant l’ouverture : ' + JSON.stringify(b.matchs.map(m => m.date)));
    assert.ok(passes.every(m => m.r) && b.matchs.filter(m => m.date > ouverture).every(m => !m.r), 'amicaux passés disputés, pas les suivants');
    assert.equal(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical ')).length, passes.length);
    // Blessure d'un amical : décomptée d'une semaine par semaine écoulée avant l'ouverture.
    const joueurs = effectif(jeu);
    for (const m of passes) for (const x of m.r.blesses) {
      const p = joueurs[x.id];
      if (!p || x.commotion || passes.some(o => o !== m && o.r.blesses.some(y => y.id === x.id))) continue;
      assert.equal(p.blessure, Math.max(0, x.semaines - Math.floor((Date.parse(ouverture) - Date.parse(m.date)) / 604800000)), p.nom);
    }
    jeu.bridge.vm.run('validateCareer(S)');
  } finally { jeu.fermer(); }
});
