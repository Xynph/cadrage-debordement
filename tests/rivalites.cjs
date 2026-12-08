'use strict';
// Compétitions › Rivalités (maquette A, 08/12/2026) : la projection des duels (prochaine affiche, dernières rencontres,
// chaleur du derby) est lue sur la carrière, sans rien y écrire. Carrière Monde, quelques journées réelles.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

test('Rivalités : prochaine affiche, rencontres et chaleur des duels, en lecture seule', t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  const club = 102;
  let model = creer(jeu, club);
  assert.deepEqual(model.clubLife.clubWorld.pairs, [], 'aucun duel avant la première journée');
  model = jouer(jeu, model, 3);
  const vm = jeu.bridge.vm;
  const lire = code => JSON.parse(vm.run('JSON.stringify(' + code + ')'));
  const etat = () => vm.run('JSON.stringify([S.interclubWorld,S.clubSheet,S.history,S.worldMode.fixtures,S.seed??null])');
  const avant = etat();
  const pairs = jeu.call('snapshot').clubLife.clubWorld.pairs;
  assert.equal(etat(), avant, 'la lecture n’écrit rien');
  const history = lire('S.history'), fixtures = lire('S.worldMode.fixtures');
  const cle = (a, b) => Math.min(a, b) + ':' + Math.max(a, b);
  const joues = new Set(history.map(r => r.fixtureId));
  assert.ok(pairs.length > 12, 'duels de plusieurs championnats');
  let prochains = 0;
  for (const p of pairs) {
    const k = cle(p.a, p.b);
    const rencontres = history.filter(r => cle(...r.pair) === k);
    assert.equal(p.meetings.length, Math.min(5, rencontres.length), 'rencontres de ' + k);
    for (const [saison, date, id, bas, haut] of p.meetings) {
      const r = rencontres.find(x => x.fixtureId === id);
      assert.ok(r, 'rencontre réelle ' + id);
      assert.equal(saison, r.season);
      assert.equal(date, r.date);
      assert.deepEqual([bas, haut], r.pair[0] < r.pair[1] ? r.score : [r.score[1], r.score[0]], 'score du plus petit identifiant d’abord');
    }
    const attendu = fixtures.filter(f => f.homeId != null && f.awayId != null && !joues.has(f.id) && cle(f.homeId, f.awayId) === k)
      .sort((a, b) => a.date.localeCompare(b.date) || a.id.localeCompare(b.id))[0];
    assert.equal(p.next?.fixtureId, attendu?.id, 'prochaine affiche de ' + k);
    if (attendu) { prochains++; assert.equal(p.next.date, attendu.date); assert.equal(p.next.homeId, attendu.homeId); }
    const chaleur = lire(`derbyTension(S,${p.a},${p.b})`);
    assert.equal(p.heat ?? p.tension, Math.max(p.tension, chaleur), 'chaleur de ' + k);
  }
  assert.ok(prochains > 0, 'au moins un match retour au calendrier');
  const notres = pairs.filter(p => [p.a, p.b].includes(model.club.id));
  assert.equal(notres.length, new Set(history.filter(r => r.pair.includes(model.club.id)).map(r => cle(...r.pair))).size);

  // Saison close : les rencontres restent, lues dans l'archive des confrontations.
  const duel = notres[0];
  vm.run('nativeSystems.domain("clubSheet").archiverConfrontations({...S,season:S.season+1,clubSheet:S.clubSheet});S.season++;S.history=[]');
  const garde = lire('[...nativeSystems.domain("clubSheet").rencontresDuels(S)]');
  const liste = new Map(garde).get(cle(duel.a, duel.b));
  assert.deepEqual(liste.map(r => [r[2], r[3], r[4]]), duel.meetings.map(r => [r[2], r[3], r[4]]), 'rencontres gardées après la saison');
});
