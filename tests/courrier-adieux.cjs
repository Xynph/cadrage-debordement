'use strict';
// Courrier « Les adieux de … » (club-mail.cjs) : carrière Monde (club 32, qui compte un cadre en fin de contrat), saison
// close par des scores fixes (comme tests/legendes-club.cjs), puis la même observation que celle qui suit chaque commande.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const creerMoteur = require('../native/engine/world-career.cjs');

test('Courrier d’adieux : après le dernier match à domicile, une fois, pour les cadres de la scène', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const nombre = () => run('(S.clubMail?.mails||[]).filter(m=>m.type==="adieux").length');
  const observer = commande => run(`nativeSystems.domain('clubMail').observe(${commande ? `'${commande}'` : ''});''`);
  const oublier = () => run('S.clubMail.mails=S.clubMail.mails.filter(x=>x.type!=="adieux");for(const k of Object.keys(S.clubMail.sent))if(k.startsWith("adieux:"))delete S.clubMail.sent[k];\'\'');
  try {
    // Carrière jour par jour (celle du jeu : le courrier n'existe pas sans calendrier journalier).
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    assert.ok(run('!!S.clubMail'), 'boîte ouverte');
    assert.equal(nombre(), 0, 'des matchs restent à domicile : rien');
    run(`(()=>{const ed=CDWorldCareer.edition(S);const W=(${creerMoteur})(ed,e=>CDWorldCareer.edition(e)===ed,CDWorldInitialContracts,CDWorldLnrCalendar,CDWorldSeniorCalibration,CDWorldPlayerCorrections);
      const joues=new Set(S.history.map(r=>r.fixtureId));
      while(S.worldMode.fixtures.some(f=>!joues.has(f.id))){
       for(const f of S.worldMode.fixtures.filter(f=>!joues.has(f.id))){
        const pair=[f.homeId,f.awayId],gagne=Math.min(...pair),tries=pair.map(id=>id===gagne?3:1);
        const r={pair,tries,score:tries.map(k=>7*k),duration:80,weather:'Sec',season:S.season,competitionId:f.competitionId,leagueId:f.competitionId,
         fixtureId:f.id,phase:f.phase,week:f.week,round:f.week,competitionRound:f.round,date:f.date,poolId:f.poolId??null,neutral:f.neutral,
         stats:tries.map(k=>({...makeStats(),conversions:k,conversionAttempts:k})),...(f.neutral?{}:{affluence:4000+f.week})};
        if(!['league','pool','promotion'].includes(f.phase)){r.winner=gagne;r.decision={method:'score',extraTime:false,redCards:[0,0]};}
        S.history.push(r);joues.add(f.id);
       }
       W.planStages(S);
      }
      S.worldMode.week=W.sizing(S).rounds;W.sync(S,new Map());S.worldMode.day=0;delete S.worldMode.resultConfirmed;delete S.worldMode.suspensionPurges;delete S.worldMode.weeklySuspensionCredits;S.ending='Fin de saison.';
      const ordre=new Map(S.worldMode.fixtures.map((f,i)=>[f.id,i]));S.history.sort((a,b)=>ordre.get(a.fixtureId)-ordre.get(b.fixtureId));''})()`);
    // Journal d'avant la règle, ou réglage tactique (ligne sans le marqueur) : rien d'écrit.
    run('globalThis.nativeAncienAdieux=true;\'\'');
    observer();
    assert.equal(nombre(), 0, 'ancien journal : rien');
    run('delete globalThis.nativeAncienAdieux;\'\'');
    observer('set_tactics');
    assert.equal(nombre(), 0, 'réglage tactique : rien');

    observer();
    model = jeu.regler(jeu.call('snapshot'));
    const scenes = model.legendesClub.scenes;
    assert.ok(scenes.length >= 1, 'un cadre part');
    const courriers = model.clubLife.clubMail.mails.filter(m => m.type === 'adieux');
    assert.deepEqual(courriers.map(m => m.joueur).sort(), scenes.map(s => s.joueur.id).sort(), 'un courrier par scène, mêmes joueurs');
    for (const m of courriers) {
      assert.equal(m.ecran, 'adieux');
      assert.equal(m.status, 'info');
      assert.ok(m.sujet.includes(scenes.find(s => s.joueur.id === m.joueur).joueur.nom), m.sujet);
      assert.ok(!/\{/.test(m.sujet + m.corps), m.corps);
    }
    observer();
    assert.equal(nombre(), scenes.length, 'jamais deux fois');
    assert.equal(run("nativeSystems.domain('clubMail').validate(S)"), true, 'boîte valide');

    // Cadre prolongé après l'annonce : son courrier n'est plus montré (il reste dans la boîte).
    const id = courriers[0].joueur;
    run(`(()=>{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(id)});p.contractEnd=S.season+2;p.age=Math.min(p.age,25);return ''})()`);
    model = jeu.regler(jeu.call('snapshot'));
    assert.ok(!model.clubLife.clubMail.mails.some(m => m.type === 'adieux' && m.joueur === id), 'prolongé : courrier retiré de l’écran');
    assert.equal(nombre(), scenes.length);
    oublier();
    observer();
    assert.equal(nombre(), scenes.length - 1, 'et aucun nouveau pour lui');
  } finally { jeu.fermer(); }
});
