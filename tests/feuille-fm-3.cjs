'use strict';
// Composition « comme FM » (03/12/2026), partie 3/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel, impasse : feuille vide non déclarée complète, rien n’est écrit, le jeune ne couvre que le poste impossible', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;');
  run(jeu, JOUR_DU_MATCH);
  assert.deepEqual(feuille(jeu), VIDE);
  const model = jeu.call('snapshot');
  assert.equal(model.meta.calendarCadence.matchReady, true);
  assert.equal(model.meta.feuille.complete, false, 'impasse : les autres places restent au manager');
  const pause = jeu.call('advance_until_event', { fromDate: model.meta.calendarToday });
  assert.equal(pause.meta.advanceUntilEvent.stop.kind, 'match');
  assert.equal(pause.meta.advanceUntilEvent.stop.ecran, 'Composition');
  const refus = jeu.brut('begin_match');
  assert.equal(refus.ok, false);
  assert.match(refus.error, /Complète la feuille\./u);
  assert.deepEqual(feuille(jeu), VIDE, 'rien n’est écrit');
  assert.deepEqual(jeunes(jeu), []);
  // Le refus rend la carrière de la dernière écriture (copie d'annulation) : la mise en situation est reposée.
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  const trous = pros.flatMap((id, i) => id ? [] : [i]);
  assert.ok(trous.length > 0 && trous.length < 23, 'seules les places sans pro apte restent vides : ' + trous);
  // Recours d'impasse appelé sur la feuille vide, puis carrière remise telle quelle : un jeune aux seules places impossibles.
  const recours = lire(jeu, `(()=>{const t=JSON.stringify(S);try{const ids=nativeSystems.domain("espoirsMatch").emergencyOwnSheet(S);return {ids,feuille:[...S.lineup,...S.reserves]};}finally{S=JSON.parse(t);}})()`);
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
  assert.equal(recours.ids.length, trous.length);
  recours.feuille.forEach((id, i) => trous.includes(i) ? assert.ok(recours.ids.includes(id), 'jeune à la place ' + i) : assert.equal(id, null, 'place ' + i + ' laissée au manager'));
  // Le manager remplit toutes les places tenables par un pro.
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true);
  assert.equal(statut.impasse, true);
  const coup = jeu.call('begin_match');
  assert.ok(coup.live, 'coup d’envoi');
  const apres = feuille(jeu), appeles = jeunes(jeu);
  assert.equal(appeles.length, trous.length, 'un jeune par place impossible');
  pros.forEach((id, i) => id ? assert.equal(apres[i], id, 'place du manager intacte') : assert.ok(appeles.includes(apres[i])));
  assert.equal(lire(jeu, 'S.manager.inbox.some(m=>m.title==="Renfort du centre")'), true, 'message court de l’adjoint');
}));

test('Manuel, impasse partielle : le coup d’envoi refusé ne place aucun jeune ni n’envoie de message (simulation rapide intacte)', () => monde({ hebdomadaire: true, rapide: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  run(jeu, TEMOIN_MESSAGES);
  assert.equal(jeu.call('snapshot').meta.feuille.complete, false, 'des places tenables par un pro restent vides');
  const refus = jeu.brut('begin_match');
  assert.equal(refus.ok, false);
  assert.match(refus.error, /Complète la feuille\./u);
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin'), [], 'refus d’abord : aucun renfort, aucun message');
  assert.deepEqual(feuille(jeu), VIDE);
  assert.deepEqual(jeunes(jeu), []);
  // La simulation rapide n'est pas arrêtée : le manager remplit les places tenables, le centre couvre la place impossible.
  run(jeu, SANS_PILIER_GAUCHE + 'S.trained=true;' + JOUR_DU_MATCH);
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'coup d’envoi');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre']);
}));

test('Manuel → staff en cours de saison : le staff compose dès le choix', () => monde({ hebdomadaire: true }, jeu => {
  creer(jeu, 'manuel');
  assert.deepEqual(feuille(jeu), VIDE);
  let model = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.ok(feuille(jeu).every(Boolean), 'feuille complète aussitôt');
  assert.equal(model.selection.valid, true);
  // Même choix par la délégation « sélection des 23 ».
  jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
  run(jeu, 'S.lineup=Array(15).fill(null);S.reserves=Array(8).fill(null);');
  model = jeu.call('set_delegation', { key: 'lineup', enabled: true });
  assert.equal(model.meta.feuilleMode, 'staff');
  assert.ok(feuille(jeu).every(Boolean), 'feuille complète aussitôt');
}));
