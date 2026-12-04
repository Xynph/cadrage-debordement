'use strict';
// Composition « comme FM » (03/12/2026), partie 5/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');
const P = require('./helpers/carrieres-preparees.cjs');

test('Manuel, League One : impasse de quota et poste impossible ensemble, jamais de carrière bloquée', () => monde({ hebdomadaire: true, dataDir: P.copie('league-one') }, jeu => {
  // Club 70 en « Je fais moi-même », mené une fois par lot au jour de son premier match (16 semaines) puis rouvert.
  assert.ok(jeu.call('snapshot').next, 'jour du premier match');
  run(jeu, JOUR_DU_MATCH + 'S.trained=true;');
  run(jeu, `{const c=club(),ids=CDWorldJapanQuota.registrationIds(S,c);
    const a1=c.players.filter(p=>!p.injury&&ids.has(p.id)&&CDWorldJapanQuota.classified(S,p).category==='A-1');
    for(const p of a1.filter(p=>!['Pilier gauche','Pilier droit','Talonneur'].includes(p.pos)).slice(0,Math.max(0,a1.length-13)))p.injury=4;}`);
  // En plus : aucun talonneur disponible (place 2 et remplaçant 16 impossibles).
  run(jeu, 'for(const p of club().players)if(slotEligible(p,1)||benchEligible(p,0))p.injury=4;');
  assert.equal(lire(jeu, 'club().players.filter(p=>!p.injury&&(slotEligible(p,1)||benchEligible(p,0))).length'), 0);
  // Le manager remplit toutes les places qu'il peut avec les pros disponibles (feuille hors quota).
  const pros = lire(jeu, '(()=>{const s=buildSheet(club());return [...s.lineup,...s.bench]})()');
  run(jeu, `S.lineup=${JSON.stringify(pros.slice(0, 15))};S.reserves=${JSON.stringify(pros.slice(15))};`);
  run(jeu, `{const ids=CDWorldJapanQuota.registrationIds(S,club()),pris=new Set([...S.lineup,...S.reserves]);
    const libres=club().players.filter(p=>!p.injury&&!(p.suspension>0)&&ids.has(p.id)&&!pris.has(p.id));
    for(const [l,o] of [[S.lineup,0],[S.reserves,15]])for(let i=0;i<l.length;i++)if(!l[i]){const k=libres.findIndex(p=>o?benchEligible(p,i):slotEligible(p,i));if(k>=0)l[i]=libres.splice(k,1)[0].id;}}`);
  run(jeu, TEMOIN_MESSAGES);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true, 'impasse de quota : feuille déclarée complète');
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'jamais de carrière bloquée : coup d’envoi');
  assert.equal(lire(jeu, 'sheetErrors().length'), 0, 'feuille du match réglementaire');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre'], 'message court de l’adjoint');
}));
