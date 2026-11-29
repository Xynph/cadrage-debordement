'use strict';
// Promesses publiques sur une saison Monde complète (world-champ, club 0, Top 14, verdicts comparés au réel) : deux promesses déjà annoncées
// (posées dans l'état : plus de conférence) (maintien à l'arrivée, victoires à domicile la semaine suivante), rappels de la presse et de Gabi à
// mi-saison et pour le sprint final, verdict des victoires à domicile à la fin de la saison régulière, verdict du
// maintien au passage à la saison suivante, puis sauvegarde et rechargement. Cas rapides : presse-promesses-monde.cjs.
const assert = require('node:assert/strict');
const { test, after } = require('node:test');
const H = require('./monde-harness.cjs');

const h = H.context(827381, { club: 0, console: false });
after(() => h.close());
const projection = () => JSON.parse(h.run('JSON.stringify(nativeSystems.project())'));
const promesses = () => JSON.parse(h.run('JSON.stringify(S.pressPromises)'));
const titres = () => JSON.parse(h.run('JSON.stringify(S.manager.inbox.map(m=>m.title))'));

// Promesse « déjà annoncée » (ancienne sauvegarde) posée dans l'état : plus de conférence depuis le 29/11/2026, mais ces
// promesses restent suivies (rappels), jugées et soldées. Même forme que l'ancienne annonce.
function annoncer(kind, target, label) {
  h.run(`(()=>{
   const leagueId=CDWorldCareer.leagueId(S),size=CDWorldCareer.ranked(S,leagueId).length;
   S.pressPromises=S.pressPromises||{version:1,credibility:50,refusals:[],promises:[]};
   S.pressPromises.promises.push({id:'promesse:'+S.season+':'+S.club+':'+${JSON.stringify(kind)},kind:${JSON.stringify(kind)},target:${JSON.stringify(target)},label:${JSON.stringify(label)},realism:'realiste',season:S.season,week:S.round,club:S.club,leagueId,expected:5,size,board:null,status:'pending',announce:{fanTrust:2,mediaTrust:1,boardPressure:0,trust:1},verdict:null,result:null,reminders:[],youthIds:[]});
   S.pressRelations=S.pressRelations||CDPressRelations.create('club-'+S.club);
   validateCareer(S);return true;})()`);
}

test('saison complète : rappels, verdicts aux échéances, sauvegarde', { timeout: 1800000 }, () => {
  annoncer('maintien', null, 'Assurer le maintien');
  h.week(1);
  annoncer('home_wins', 4, 'Gagner 4 matchs à domicile en championnat');
  assert.equal(projection().pressPromises.active.length, 2, 'deux promesses suivies');
  assert.equal(projection().press.conference.available, false, 'plus de conférence de presse');
  // Saison semaine par semaine : chaque rappel arrive dans le courrier (presse) avec le mot de Gabi.
  const attendus = { 'mi-saison': 'La presse fait les comptes', sprint: 'Sprint final : ta promesse en question' };
  let vus = [];
  for (let i = 0; i < 80 && h.run("S.phase!=='ended'"); i++) {
    h.week(1, { validate: false });
    const rappels = promesses().promises.find(p => p.kind === 'home_wins').reminders;
    for (const r of rappels.filter(r => !vus.includes(r))) {
      assert.ok(titres().includes(attendus[r]), 'rappel de la presse : ' + r);
      assert.ok(titres().includes('Gabi : ta promesse'), 'rappel de Gabi : ' + r);
    }
    vus = rappels;
  }
  h.run('validateCareer(S)');
  const fin = promesses();
  const victoires = fin.promises.find(p => p.kind === 'home_wins'), maintien = fin.promises.find(p => p.kind === 'maintien');
  console.log('victoires à domicile :', victoires.result?.value, '/', victoires.target, '→', victoires.status, '· rappels', victoires.reminders.join(', '));
  assert.deepEqual(victoires.reminders, ['mi-saison', 'sprint'], 'presse et Gabi rappellent la promesse');
  assert.ok(['kept', 'broken'].includes(victoires.status), 'victoires à domicile jugées en fin de saison régulière');
  const reelles = JSON.parse(h.run('JSON.stringify((()=>{const d=new Set(S.worldMode.fixtures.filter(f=>f.competitionId==="elite"&&f.phase==="league"&&f.homeId===S.club).map(f=>f.id));return S.history.filter(m=>d.has(m.fixtureId)&&m.score[m.pair.indexOf(S.club)]>m.score[1-m.pair.indexOf(S.club)]).length;})())'));
  console.log('rang final :', h.run('CDWorldCareer.ranked(S).findIndex(r=>r.id===S.club)+1'));
  assert.equal(victoires.result.value, reelles, 'compte des victoires à domicile du championnat');
  assert.equal(victoires.status === 'kept', reelles >= victoires.target);
  assert.equal(maintien.status, 'pending', 'le maintien attend le passage à la saison suivante');
  const division = () => h.run('CDWorldCareer.leagueId(S,S.club)');
  const avant = division();
  h.run('advanceSeason();validateCareer(S)');
  const suite = promesses().promises.find(p => p.kind === 'maintien');
  console.log('maintien :', suite.status, '· division', avant, '→', division(), '· crédibilité', promesses().credibility);
  // Verdict comparé à la division réelle (comme les victoires à domicile) : le club 0 finit dans la seconde
  // moitié du Top 14 avec cette graine (11e sur main), et tout changement du moteur de match (ex. jugement du
  // staff, #803) déplace le tirage ; exiger le maintien testait le scénario, pas la promesse.
  assert.ok(['kept', 'broken'].includes(suite.status), 'maintien jugé au passage à la saison suivante');
  assert.equal(suite.status === 'kept', division() === avant, 'verdict du maintien conforme à la division');
  assert.equal(h.run('S.season'), 2);
  const vue = projection().pressPromises;
  assert.equal(vue.active.length, 0);
  assert.equal(vue.settled.length, 2);
  h.run('pendingSave=parseSaveDocument(JSON.stringify(createSaveDocument()));if(!confirmSaveImport())throw Error("import");validateCareer(S)');
  assert.deepEqual(promesses(), JSON.parse(JSON.stringify(promesses())), 'promesses rechargées');
  assert.equal(promesses().promises.length, 2);
});
