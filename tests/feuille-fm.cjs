'use strict';
// Composition « comme FM » (03/12/2026), partie 1/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : création vide et validateur de sauvegarde', () => monde({ hebdomadaire: true }, jeu => {
  const model = creer(jeu, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE, 'le manager reçoit 23 places vides');
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false);
  assert.equal(run(jeu, '!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
  assert.throws(() => run(jeu, 'validateCareer({...S, manager:{...S.manager, delegation:{...S.manager.delegation, feuille:"autre"}}})'));
  assert.equal(jeu.brut('set_delegation', { key: 'feuille', mode: 'autre' }).ok, false);
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : la séance, la clôture et la vente laissent seulement les places touchées vides', () => monde({ hebdomadaire: true }, jeu => {
  creer(jeu, 'manuel');
  jeu.call('auto_lineup');
  const attendu = feuille(jeu);
  run(jeu, 'player(S.lineup[0]).injury=4;');
  attendu[0] = null;
  const entrainement = jeu.call('train', { mode: 'repos' });
  assert.equal(entrainement.meta.trained, true);
  jeu.regler(entrainement);
  assert.deepEqual(feuille(jeu), attendu, 'séance : seulement le blessé sort');
  assert.equal(jeu.call('snapshot').next, null, 'semaine sans match du club');
  const vendu = attendu[10];
  const ancienCalendrier = mutations.clubsGeres.calendrier, anciennesPeriodes = ventes.fenetres.periodes;
  try {
    mutations.clubsGeres.calendrier = 'semaines';
    ventes.fenetres.periodes = [{ debut: '01-01', fin: '12-31' }];
    run(jeu, `{
      const buyer=S.clubs.find(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=2000000).id;
      S.economy.offers.push({id:'fm-vente',playerId:${JSON.stringify(vendu)},buyer,fee:200000,expires:S.economy.week+1});
    }`);
    const model = jeu.call('sale_answer', { offerId: 'fm-vente', action: 'accept', confirmed: true });
    assert.ok(!model.squad.some(p => p.id === vendu), 'vente immédiate');
  } finally {
    mutations.clubsGeres.calendrier = ancienCalendrier;
    ventes.fenetres.periodes = anciennesPeriodes;
  }
  attendu[10] = null;
  assert.deepEqual(feuille(jeu), attendu, 'vente : seulement le vendu sort');
  jeu.call('finish_round');
  assert.deepEqual(feuille(jeu), attendu, 'clôture : les trous restent vides');
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : Continuer et les deux coups d’envoi signalent une feuille incomplète', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  run(jeu, `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`);
  const model = jeu.call('snapshot');
  assert.equal(model.meta.calendarCadence.matchReady, true);
  assert.deepEqual(model.meta.feuille, { complete: false, compte: 0, requis: 23 });
  assert.deepEqual(model.meta.calendarCadence.feuille, model.meta.feuille);
  const pause = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
  assert.equal(pause.meta.advanceUntilEvent.stop.kind, 'match');
  assert.match(pause.meta.advanceUntilEvent.stop.detail, /Feuille 0\/23/u);
  const direct = jeu.brut('begin_match');
  const delegue = jeu.brut('begin_match', { delegated: true, composition: true });
  for (const reponse of [direct, delegue]) {
    assert.equal(reponse.ok, false);
    assert.match(reponse.error, /Complète la feuille\./u);
  }
  assert.equal(direct.error, delegue.error);
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
}));
