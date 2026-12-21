'use strict';
// Composition « comme FM » (03/12/2026), partie 2/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : le blessé du jour sort de la feuille et la séance reste faite', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  jeu.call('auto_lineup');
  const attendu = feuille(jeu);
  const joueur = lire(jeu, 'player(S.lineup[0]).name');
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      const avant=new Set(club().players.filter(p=>p.injury>0).map(p=>p.id));
      const result=seance();
      if(!deja){globalThis.blessesSeanceTest=club().players.filter(p=>p.injury>0&&!avant.has(p.id)).map(p=>p.id);player(S.lineup[0]).injury=3;repairSheet();}
      return result;
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.equal(r.model.live, null);
  assert.equal(r.model.meta.trained, true);
  assert.equal(r.model.meta.feuilleMessage, joueur + ' blessé à la séance. Complète la feuille.');
  attendu[0] = null;
  // Un autre joueur de la feuille blessé par la séance elle-même sort aussi (même règle).
  const blessesSeance = lire(jeu, 'globalThis.blessesSeanceTest||[]');
  for (let i = 1; i < attendu.length; i++) if (blessesSeance.includes(attendu[i])) attendu[i] = null;
  assert.deepEqual(feuille(jeu), attendu);
  assert.deepEqual(jeunes(jeu), []);
}));

test('Manuel : le centre ouvre une sortie lorsqu’aucune feuille professionnelle n’est possible', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'manuel', 0));
  jeu.call('auto_lineup');
  run(jeu, `for(const p of club().players)if(p.pos==='Pilier gauche')p.injury=4;S.trained=true;`);
  assert.ok(lire(jeu, 'buildSheet(club()).lineup').some(id => !id), 'aucun XV pro possible');
  run(jeu, `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`);
  const statut = jeu.call('snapshot').meta.feuille;
  assert.equal(statut.impasse, true, 'impasse signalée : coup d’envoi ouvert');
  assert.equal(statut.complete, true);
  const model = jeu.call('begin_match');
  assert.ok(model.live, 'coup d’envoi possible');
  assert.ok(jeunes(jeu).length > 0, 'le centre couvre le poste manquant');
}));
