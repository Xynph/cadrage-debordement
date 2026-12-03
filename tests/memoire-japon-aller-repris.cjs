'use strict';
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ hebdomadaire: true, rapide: true, testVm: true, seed: 6731 });
const run = source => jeu.bridge.vm.run(source);
const lire = source => JSON.parse(run('JSON.stringify(' + source + ')'));
try {
  M.creer(jeu);
  assert.equal(run('CDWorldCareer.edition(S).mode'), 'world-champ');
  run(`
    const regular = S.worldMode.fixtures.find(f => f.competitionId === 'jlo-d1' && f.phase === 'league');
    const rencontres = CDWorldJapan.promotion({
      d1:S.worldMode.leagues['jlo-d1'].members.map((id,i)=>({id,rank:i+1,played:18,sportingTie:false})),
      d2:S.worldMode.leagues['jlo-d2'].members.map((id,i)=>({id,rank:i+1,played:14,sportingTie:false})),
      year:2026,anchor:'2026-08-31',
    }).fixtures.slice(0,2);
    function ajouterHistorique(f, score) {
      S.worldMode.week = S.round = f.week;
      const r = {fixtureId:f.id, competitionId:f.competitionId, phase:f.phase,
        season:S.season, pair:[f.homeId,f.awayId], score, round:f.week, week:f.week};
      S.history.push(r);
      return r;
    }

    // Résultats à la frontière du moteur de compétition et de la mémoire.
    worldRecordResult(ajouterHistorique(regular,[14,7]));
    const ancienneMemoire = JSON.stringify(S.interclubWorld);
    const aller = ajouterHistorique(rencontres[0],[7,7]);
    worldRecordResult(aller);
    S.interclubWorld = JSON.parse(ancienneMemoire);
    const retour = ajouterHistorique(rencontres[1],[21,14]);
  `);
  assert.equal(run('S.interclubWorld.seen.includes(S.season + ":" + aller.fixtureId)'), false);
  const avantRetour = lire('S.worldManagement.matches');
  const historique = lire('S.history');
  const clubs = run('JSON.stringify(S.clubs)');
  const graine = jeu.bridge.vm.seed();
  run('worldRecordResult(retour)');
  const memoire = lire('S.interclubWorld');
  assert.deepEqual(memoire.events.slice(-2).map(e => e.fixtureId), historique.slice(-2).map(r => r.fixtureId),
    'l’aller du parent rejoint le retour dans les échos, en ordre de jeu');
  assert.equal(memoire.seen.length, 3);
  assert.equal(memoire.seasonMatches, 3);
  const aller = historique.at(-2);
  const [a,b] = aller.pair.slice().sort((x,y) => x-y);
  const duel = memoire.pairs[a + ':' + b];
  assert.deepEqual([duel.games, duel.draws, duel.winsA + duel.winsB], [2,1,1]);
  assert.equal(duel.lastWinner, historique.at(-1).pair[0], 'le retour reste la dernière confrontation');
  assert.equal(run("nativeSystems.domain('clubWorld').validate(S)"), true);
  assert.deepEqual(lire('S.history'), historique);
  assert.deepEqual(lire('S.worldManagement.matches.slice(0,-1)'), avantRetour,
    'seuls les effets sportifs du retour ont été enregistrés');
  assert.equal(run('JSON.stringify(S.clubs)'), clubs, 'aucun effet d’effectif rejoué');
  assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage supplémentaire');
  run('worldRecordResult(retour)');
  assert.deepEqual(lire('S.interclubWorld'), memoire, 'la mémoire est idempotente');
  console.log('Barrage Japon Monde : aller rattrapé une fois dans les échos et le bilan, sans rejouer ses effets.');
} finally {
  jeu.fermer();
}
