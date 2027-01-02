'use strict';
// Une saison entière avec les lettres d'arrivée : chaque semaine, et chaque jour de la fin octobre, la carrière passe le contrôle de
// la sauvegarde (graine 7, club 29 : elle était refusée le 26/10, « boîte invalide » ; même refus vu le 31/10 avec 172 courriers). La
// veille, elle est reprise avec les réglages du vrai jeu, avancée de quelques jours et enregistrée. Autre graine et autre club :
// tests/arrivee-club-saison-entiere-2.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const GRAINE = Number(process.env.CD_SAISON_GRAINE || 7), CLUB = Number(process.env.CD_SAISON_CLUB || 29);

test('Saison entière sans refus de sauvegarde, graine ' + GRAINE + ', club ' + CLUB, { timeout: 840000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, arriveeClub: true, seed: GRAINE }), vm = c => jeu.bridge.vm.run(c);
  let veille = null, controles = 0;
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
    for (let n = 0; n < 500 && vm('S.phase') !== 'ended'; n++) {
      m = jeu.regler(m); if (vm('S.phase') === 'ended') break;
      const jour = m.meta.calendarToday;
      if (!veille && jour >= '2026-10-25' && !m.meta.calendarCadence?.matchReady) veille = jeu.bridge.vm.etat();
      if (m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical') m = M.jouerLeMatch(jeu, m);
      else m = jeu.call('advance_day', { fromDate: jour });
      const d = m.meta.calendarToday;
      if (d && (/^2026-10-[23]/.test(d) || new Date(d + 'T12:00:00Z').getUTCDay() === 1)) { controles++; assert.doesNotThrow(() => vm('validateCareer(S)'), 'carrière enregistrable le ' + d); }
    }
    assert.equal(vm('S.phase'), 'ended', 'saison jouée en entier'); vm('validateCareer(S)'); assert.ok(controles > 35, controles + ' contrôles'); assert.ok(veille, 'état de la veille');
  } finally { jeu.fermer(); }
  const vrai = M.ouvrir({ testVm: true, partieJoueur: true, arriveeClub: true, deferredCommits: true, journal: true, seed: GRAINE });
  try {
    vrai.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff' }); vrai.bridge.vm.reprendre(veille);
    let m = vrai.regler(vrai.call('snapshot'));
    for (let j = 0; j < 7; j++) { m = m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(vrai, m) : vrai.regler(vrai.call('advance_day', { fromDate: m.meta.calendarToday })); vrai.bridge.flush(); }
    vrai.call('save'); assert.ok(m.meta.calendarToday >= '2026-10-30', m.meta.calendarToday);
  } finally { vrai.fermer(); }
});
