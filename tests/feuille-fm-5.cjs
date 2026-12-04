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
  // Par la composition du jeu (set_lineup), comme le manager : une place que les quotas de la League One refusent reste
  // vide (une écriture directe dans la VM posait une feuille que le jeu refuse, relevée par le contrôle d'avant le coup
  // d'envoi dès que la carrière est rouverte).
  const libres = lire(jeu, `(()=>{const ids=CDWorldJapanQuota.registrationIds(S,club()),pris=new Set([...S.lineup,...S.reserves]);
    return club().players.filter(p=>!p.injury&&!(p.suspension>0)&&ids.has(p.id)&&!pris.has(p.id)).map(p=>p.id)})()`);
  // Seulement les choix que la composition accepte (poste, inscription, quotas) : un refus arrêterait cette carrière de
  // test (modèle réduit, sans copie d'annulation).
  const accepte = (slot, id) => lire(jeu, `(()=>{const p=player(${JSON.stringify(id)}),all=[...S.lineup,...S.reserves];all[${slot}]=p.id;
    return (${slot}<15?slotEligible(p,${slot}):benchEligible(p,${slot}-15))&&CDWorldJapanQuota.nominations(S,club(),all.slice(0,15),all.slice(15),{partial:true})})()`);
  for (const [slot, id] of feuille(jeu).entries()) {
    if (id) continue;
    const k = libres.findIndex(candidat => accepte(slot, candidat));
    if (k >= 0) jeu.call('set_lineup', { slot, playerId: libres.splice(k, 1)[0] });
  }
  assert.ok(feuille(jeu).some(id => !id), 'des places restent ouvertes (poste impossible, quotas)');
  run(jeu, TEMOIN_MESSAGES);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.complete, true, 'impasse de quota : feuille déclarée complète');
  const coup = jeu.brut('begin_match');
  assert.equal(coup.ok, true, coup.error);
  assert.ok(coup.model.live, 'jamais de carrière bloquée : coup d’envoi');
  assert.equal(lire(jeu, 'sheetErrors().length'), 0, 'feuille du match réglementaire');
  assert.deepEqual(lire(jeu, 'globalThis.rl27Temoin.map(m=>m.titre)'), ['Renfort du centre'], 'message court de l’adjoint');
}));
