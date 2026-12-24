'use strict';
// Sélectionneur sans club (23/12/2026) : « Continuer » ne s'arrête que pour sa sélection et le calendrier de la saison. Les
// affaires du club de fond (entretien, jeunes, marché, match déplacé, offres, arrivées et départs) se règlent seules.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const C = require('../native/engine/continuer.cjs');
const M = require('./helpers/carriere-monde.cjs');

const jour = extra => ({ today: '2026-09-01', canAdvance: true, matchReady: false, serial: 0, inbox: [], national: [], nationalTitles: {},
  pressIds: [], sceneIds: [], fixtures: 'a', starters: ['p1'], injured: [], tired: [], names: {}, squad: 'p1', window: null, offers: [], decisions: [],
  notes: [], courrier: [], boite: [], actualites: [], longInjured: [], missions: [], phases: {}, round: 3, ...extra });
const arret = (sansClub, extra, repriseDate = null) => {
  const vu = s => C.pourLeManager({ ...s, ...(sansClub ? { sansClub: true } : {}) });
  return C.arrets(vu(jour({})), vu(jour({ today: '2026-09-02', ...extra })), C.validate({ fromDate: '2026-09-01', stops: { courrier: true } }), repriseDate).stop?.kind ?? null;
};

test('chaque affaire du club arrête le manager du club, jamais le sélectionneur sans club', () => {
  const affaires = {
    entretien: { sceneIds: ['s1'] }, presse: { pressIds: ['i1'] }, 'match déplacé': { fixtures: 'b' }, effectif: { squad: 'p1,p2' },
    marché: { window: 4 }, offre: { offers: [{ id: 'o1', player: 'X' }] }, blessure: { injured: ['p1'], names: { p1: 'X' } },
    'blessure longue': { longInjured: ['p1'], names: { p1: 'X' } }, message: { serial: 1, inbox: [{ n: 1, title: '23 cracks au centre' }] },
    courrier: { courrier: [{ id: 'm1', expediteur: 'A', sujet: 'B', nature: 'action' }] }, boîte: { boite: [{ id: 'm1', sujet: 'B' }] },
    actualité: { actualites: ['Nouvelle.'] }, 'fenêtre du marché': { round: 12 },
  };
  for (const [nom, extra] of Object.entries(affaires)) {
    assert.notEqual(arret(false, extra), null, nom + ' arrête un manager de club');
    assert.equal(arret(true, extra), null, nom + ' n’arrête pas un sélectionneur sans club');
  }
  assert.equal(arret(false, {}, '2026-09-02'), 'reprise');
  assert.equal(arret(true, {}, '2026-09-02'), null);
});

test('sa sélection et le calendrier de la saison l’arrêtent toujours', () => {
  assert.equal(arret(true, { matchReady: true }), 'match');
  assert.equal(arret(true, { national: ['camp/1'], nationalTitles: { 'camp/1': 'Rassemblement' } }), 'international');
  assert.equal(arret(true, { ended: true }), 'blocage');
  assert.equal(arret(true, { meeting: { kind: 'board', id: 1 } }), 'rendez_vous', 'ce que le moteur exige encore reste montré');
});

test('vraie carrière : de juillet à novembre, aucun arrêt pour le club de fond', { timeout: 1800000 }, () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, partieJoueur: true });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    const permis = ['international', 'match', 'ouverture', 'limite'], vus = new Set();
    let matchs = 0;
    for (let n = 0; n < 200 && model.meta.calendarToday < '2026-11-20'; n++) {
      const fromDate = model.meta.calendarToday, match = model.international.currentManagedFixture;
      if (match && match.date === fromDate) { model = jeu.call('national_play_match', { fromDate, fixtureId: match.id }); matchs++; continue; }
      model = jeu.call('advance_until_event', { fromDate, stops: { courrier: true } });
      const stop = model.meta.advanceUntilEvent.stop;
      vus.add(stop.kind);
      // Lettre d'un club qui lui propose son banc (renvoi-manager.cjs, #2035) : son courrier à lui, elle l'arrête ; rien d'autre du club.
      if (stop.kind === 'info') {
        const lettre = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubMail)')).mails.find(m => m.id === stop.mail);
        assert.equal(lettre?.type, 'renvoi_poste', 'arrêt « info » le ' + model.meta.calendarToday + ' : ' + stop.detail);
        continue;
      }
      assert.ok(permis.includes(stop.kind), 'arrêt « ' + stop.kind + ' » le ' + model.meta.calendarToday + ' : ' + stop.detail);
      // Au plus une lettre en file le même jour : l'appel suivant la montre et la contrôle ci-dessus.
      assert.ok(model.meta.advanceUntilEvent.queued <= 1, 'file du ' + model.meta.calendarToday);
    }
    assert.ok(model.meta.calendarToday >= '2026-11-20', 'arrêté au ' + model.meta.calendarToday);
    assert.ok(matchs >= 2 && vus.has('international'), 'la sélection l’arrête bien (' + matchs + ' matchs, ' + [...vus] + ')');
  } finally { jeu.fermer(); }
});
