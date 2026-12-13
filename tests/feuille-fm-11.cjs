'use strict';
// Composition « comme FM » (03/12/2026), partie 11/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : un international retenu le jour du match est refusé dès le choix', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  const choix = lire(jeu, `(()=>{
    const date=CDWorldCareer.userFixture(S).date,sheet=new Set([...S.lineup,...S.reserves]);
    const p=club().players.find(p=>!p.injury&&!sheet.has(p.id)&&slotEligible(p,10));
    return {id:p.id,date};
  })()`);
  // Convocation couvrant le jour du match (même forme que la carrière internationale).
  const appel = `S.national=S.national||{};S.national.career=S.national.career||{};S.national.career.callups=S.national.career.callups||[];
    S.national.career.callups.push({from:${JSON.stringify(choix.date)},through:${JSON.stringify(choix.date)},playerIds:[${JSON.stringify(choix.id)}]});`;
  run(jeu, appel);
  assert.ok(run(jeu, `!!CDWorldCareer.clubReleaseOn(S,${JSON.stringify(choix.id)})`), 'convocation prise en compte');
  const r = jeu.brut('set_lineup', { slot: 10, playerId: choix.id });
  assert.equal(r.ok, false, 'joueur retenu en sélection refusé');
  assert.match(r.error, /absent/u);
}));

test('Manuel : un absent déjà sur la feuille le jour du match est une place à corriger à l’écran', () => monde({ hebdomadaire: true, leanModel: false }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  jeu.call('auto_lineup');
  const choix = lire(jeu, `({id:S.lineup[10],date:CDWorldCareer.userFixture(S).date})`);
  // Absent le jour du match (international encore en tournée, comme le jour d'un amical : CDReprise.absentsAmical).
  run(jeu, `globalThis.CDReprise={...CDReprise,absentsAmical:(s,d)=>d===${JSON.stringify(choix.date)}?[{playerIds:[${JSON.stringify(choix.id)}]}]:[]};`);
  assert.ok(run(jeu, `!!CDWorldCareer.clubReleaseOn(S,${JSON.stringify(choix.id)})`), 'absence prise en compte');
  const m = jeu.call('snapshot');
  const place = m.selection.slots[10];
  assert.equal(place.playerId, choix.id, 'l’absent est encore sur la feuille');
  assert.ok(!place.eligibleIds.includes(choix.id), 'sa place est à corriger à l’écran');
}));
