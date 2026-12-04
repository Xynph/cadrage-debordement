'use strict';
// Composition « comme FM » (03/12/2026), partie 4/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');
const P = require('./helpers/carrieres-preparees.cjs');

test('Manuel, League One : impasse de quota, feuille déclarée complète et le staff complète au coup d’envoi', () => monde({ hebdomadaire: true, dataDir: P.copie('league-one') }, jeu => {
  // Club 70 en « Je fais moi-même », mené une fois par lot au jour de son premier match (16 semaines) puis rouvert.
  assert.ok(jeu.call('snapshot').next, 'jour du premier match');
  assert.equal(lire(jeu, 'CDWorldJapanQuota.activeClub(S,S.club)'), true, 'club qui inscrit ses joueurs');
  run(jeu, JOUR_DU_MATCH + 'S.trained=true;');
  // A-1 disponibles ramenés à 13 (première ligne épargnée) : la feuille en exige 14 au moins, 6 B/C au plus.
  run(jeu, `{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    const a1=c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1');
    for(const p of a1.filter(p=>!['Pilier gauche','Pilier droit','Talonneur'].includes(p.pos)).slice(0,Math.max(0,a1.length-13)))p.injury=4;}`);
  assert.equal(lire(jeu, `(()=>{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    return c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1').length})()`), 13);
  assert.equal(lire(jeu, 'nativeSystems.domain("espoirsMatch").impasse(S)'), true, 'aucune feuille professionnelle possible');
  // Le manager met la meilleure feuille professionnelle possible ; des places restent ouvertes, aucune n'est impossible.
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  assert.ok(pros.some(id => !id), 'quota : places ouvertes');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  run(jeu, TEMOIN_MESSAGES);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true, 'impasse de quota : feuille déclarée complète');
  assert.equal(statut.impasse, true);
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'jamais de carrière bloquée : coup d’envoi');
  assert.equal(lire(jeu, 'sheetErrors().length'), 0, 'feuille du match réglementaire');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre'], 'message court de l’adjoint');
  assert.ok(lire(jeu, 'globalThis.rl27Temoin[0].jeunes') > 0, 'des jeunes complètent la feuille');
}));
