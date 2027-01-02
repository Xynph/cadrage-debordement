'use strict';
// Boîte de courrier pleine en octobre, lettres d'arrivée comprises : du 1er septembre au 12 novembre, la carrière passe le contrôle
// de la sauvegarde chaque jour (graine 7, club 29 : elle était refusée le 26/10, « boîte invalide » ; même refus vu le 31/10 avec 172
// courriers). La veille, elle est reprise avec les réglages du vrai jeu, avancée de quelques jours et enregistrée. Autre graine et
// autre club : tests/arrivee-club-octobre-2.cjs. Club 29 : première partie jouée sans la règle des deux
// semaines, qui ne laisse plus la boîte se remplir ; la reprise du vrai jeu range cette boîte pleine. Club 102 : le vrai jeu chaque jour.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const GRAINE = Number(process.env.CD_SAISON_GRAINE || 7), CLUB = Number(process.env.CD_SAISON_CLUB || 29);

test('Aucun refus de sauvegarde jusqu’en novembre, graine ' + GRAINE + ', club ' + CLUB, { timeout: 840000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, arriveeClub: true, courrierDeuxSemaines: CLUB === 29 ? false : undefined, seed: GRAINE }), vm = c => jeu.bridge.vm.run(c);
  let veille = null, controles = 0;
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
    for (let n = 0; n < 200; n++) {
      m = jeu.regler(m); const jour = m.meta.calendarToday; if (jour >= '2026-11-12') break;
      if (!veille && jour >= '2026-10-25' && !m.meta.calendarCadence?.matchReady) veille = jeu.bridge.vm.etat();
      if (m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical') m = M.jouerLeMatch(jeu, m);
      else m = jeu.call('advance_day', { fromDate: jour });
      const d = m.meta.calendarToday;
      if (d >= '2026-09-01') { controles++; assert.doesNotThrow(() => vm('validateCareer(S)'), 'carrière enregistrable le ' + d); }
    }
    assert.ok(controles > 50, controles + ' contrôles'); assert.ok(veille, 'état de la veille');
    if (CLUB === 29) assert.ok(Number(vm('S.clubMail.mails.length')) >= 160, 'boîte pleine');
  } finally { jeu.fermer(); }
  const vrai = M.ouvrir({ testVm: true, partieJoueur: true, arriveeClub: true, deferredCommits: true, journal: true, seed: GRAINE });
  try {
    vrai.call('new_career', { mode: 'world-champ', club: CLUB, feuille: 'staff' }); vrai.bridge.vm.reprendre(veille);
    let m = vrai.regler(vrai.call('snapshot'));
    for (let j = 0; j < 7; j++) { m = m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(vrai, m) : vrai.regler(vrai.call('advance_day', { fromDate: m.meta.calendarToday })); vrai.bridge.flush(); }
    vrai.call('save'); assert.ok(m.meta.calendarToday >= '2026-10-30', m.meta.calendarToday);
  } finally { vrai.fermer(); }
});
