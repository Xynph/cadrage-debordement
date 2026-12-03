'use strict';
const assert = require('node:assert/strict');
const { after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

let jeu;
function monde() {
  if (!jeu) {
    jeu = ouvrir({ hebdomadaire: true, testVm: true });
    creer(jeu, 0);
  }
  return jeu;
}
after(() => jeu?.fermer());

test('Monde : les face-à-face des saisons précédentes restent au bilan dans le bon sens', () => {
  const { bridge } = monde();
  const bilan = JSON.parse(bridge.vm.run(`(()=>{
    const adversaire=1, avant=S.interclubWorld, history=S.history, saison=S.season;
    try{
      const fixture=S.worldMode.fixtures.find(f=>f.homeId===adversaire&&f.awayId===S.club&&f.phase==='league');
      const r={fixtureId:fixture.id,competitionId:fixture.competitionId,phase:'league',week:S.round,season:saison,pair:[adversaire,S.club],score:[9,17]};
      if(!CDInterclubWorld.accept(S,r))throw Error('Confrontation non inscrite');
      S.history=[];S.season++;
      return JSON.stringify(nativeSystems.domain('clubSheet').sheet(adversaire).headToHead);
    }finally{S.interclubWorld=avant;S.history=history;S.season=saison;}
  })()`));
  assert.deepEqual([bilan.played, bilan.won, bilan.drawn, bilan.lost], [1, 1, 0, 0]);
});

test('Monde : la Coupe des champions annonce sa date et ouvre chaque poule sur son premier résultat', () => {
  const { bridge } = monde();
  const etats = JSON.parse(bridge.vm.run(`(()=>{
    const f=S.worldMode.fixtures.find(f=>f.competitionId==='champions'&&f.phase==='pool');
    const championnat=CDWorldCareer.leagueId(S,f.homeId), history=S.history;
    const journee=S.worldMode.fixtures.find(g=>g.competitionId===championnat&&g.phase==='league'&&g.round===0);
    const resultat=g=>({fixtureId:g.id,competitionId:g.competitionId,competitionRound:g.round,phase:g.phase,season:S.season,poolId:g.poolId,pair:[g.homeId,g.awayId],score:[17,12],tries:[2,0],date:g.date,week:g.week,round:g.week});
    const projection=()=>{const coupe=nativeModel().leagues.find(l=>l.id==='champions');return {date:coupe.openingDate,heure:coupe.openingKickoffLocal,poules:coupe.pools.map(p=>p.rows.map(r=>r.standingsOpen))};};
    try{
      S.history=[...history,resultat(journee)];
      const avant=projection();
      S.history.push(resultat(f));
      return JSON.stringify({avant,apres:projection()});
    }finally{S.history=history;}
  })()`));
  assert.equal(etats.avant.date, '2026-10-16');
  assert.equal(etats.avant.heure, '19:30');
  assert.ok(etats.avant.poules.flat().every(ouvert => ouvert === false));
  assert.equal(etats.apres.poules.filter(lignes => lignes.every(ouvert => ouvert === true)).length, 1);
  assert.ok(etats.apres.poules.some(lignes => lignes.every(ouvert => ouvert === false)));
});

test('Monde : la finale est neutre avant et après le score pour les deux clubs', () => {
  const { bridge } = monde();
  const finale = JSON.parse(bridge.vm.run(`(()=>{
    const fixtures=S.worldMode.fixtures,history=S.history;
    const f={id:'finale-test',homeId:S.club,awayId:1,date:'2027-06-26',competitionId:'elite',phase:'final',neutral:true};
    const sheet=id=>nativeSystems.domain('clubSheet').sheet(id);
    try{
      S.worldMode.fixtures=[f];
      const avant=sheet(1);
      S.history=[{fixtureId:f.id,date:f.date,competitionId:f.competitionId,phase:f.phase,pair:[f.homeId,f.awayId],score:[17,12],neutral:true}];
      return JSON.stringify({avant:avant.next,confrontation:avant.headToHead.upcoming,apres:[sheet(S.club),sheet(1)].map(s=>({match:s.fixtures[0],resultat:s.results[0]}))});
    }finally{S.worldMode.fixtures=fixtures;S.history=history;}
  })()`));
  assert.equal(finale.avant.neutral, true);
  assert.equal(finale.confrontation.stadium, 'Terrain désigné');
  for (const { match, resultat } of finale.apres) {
    assert.equal(match.neutral, true);
    assert.equal(match.venue, 'Terrain désigné');
    assert.equal(match.played, true);
    assert.equal(resultat.neutral, true);
  }
});

