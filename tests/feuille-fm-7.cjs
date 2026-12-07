'use strict';
// Composition « comme FM » (03/12/2026), partie 7/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Manuel : un match délégué avec la composition confiée laisse la délégation durable fausse et la feuille suivante au manager', () => monde({ hebdomadaire: true }, jeu => {
  let model = M.jusquAuMatch(jeu, creer(jeu, 'manuel'));
  model = jeu.call('auto_lineup'); // le manager compose lui-même
  assert.equal(model.selection.valid, true);
  assert.equal(model.decisions.delegation.lineup, false);
  // Mise en place (accord du directeur, 05/12/2026) : la séance du coup d'envoi peut, selon la graine, blesser un
  // joueur de la feuille, et le mode manuel demande alors de la compléter. Ce blessé-là est soigné et reste à sa place
  // avant le coup d'envoi délégué ; sans blessé à cette séance, rien ne change. La séance suivante n'est pas touchée.
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      trainWeek=seance;
      if(S.trained)return seance();
      const avant=[[...S.lineup],[...S.reserves]],sains=new Set(avant.flat().filter(id=>id&&!player(id)?.injury));
      const result=seance();
      const soignes=[...sains].filter(id=>player(id)?.injury>0);
      for(const id of soignes){const p=player(id);p.injury=0;delete p.injuryOrigin;}
      [S.lineup,S.reserves].forEach((list,i)=>avant[i].forEach((id,slot)=>{if(soignes.includes(id)&&!list[slot])list[slot]=id;}));
      globalThis.feuilleFm7Soignes=soignes.map(id=>player(id).name);
      return result;
    };
  }`);
  const composee = feuille(jeu);
  // Match délégué, case « composition » cochée (matchLineup), joué jusqu'au bout.
  model = skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: true }), jeu.call);
  console.log('Séance du coup d’envoi, blessés de la feuille soignés : ' + JSON.stringify(lire(jeu, 'globalThis.feuilleFm7Soignes??null')));
  assert.ok(model.live, 'coup d’envoi délégué');
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  model = jeu.regler(jeu.call('finish_round'));
  assert.equal(model.live ?? null, null, 'match terminé');
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false, 'délégation durable toujours fausse');
  assert.equal(run(jeu, 'S.manager.delegation.lineup'), false);
  // Jusqu'au match suivant (séances et clôtures comprises) : le staff n'écrit rien, seuls des indisponibles sortent.
  model = M.jusquAuMatch(jeu, model);
  const suivante = feuille(jeu);
  suivante.forEach((id, i) => assert.ok(id === null || id === composee[i], 'place ' + i + ' : ' + composee[i] + ' → ' + id));
  assert.deepEqual(jeunes(jeu), []);
  assert.equal(model.meta.feuilleMode, 'manuel');
  assert.equal(model.decisions.delegation.lineup, false);
}));
