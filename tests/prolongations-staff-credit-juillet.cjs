'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
try {
  creer(jeu, 30);
  const { run, seed } = jeu.bridge.vm;
  const graine = seed();
  const cas = JSON.parse(run(`JSON.stringify((()=>{
    const c=club(), autre=S.clubs[31], ds=dsContratsDirecteur();
    S.round=31;
    Object.assign(c,{cash:9000000,played:10,won:10});
    S.clubBudget.clubs[c.id].type='entreprise';
    S.clubStatuts={...S.clubStatuts,[c.id]:98};
    S.manager.delegation.contracts=true;
    const forme=S.development.academy.find(p=>p.age>=18);
    S.development.academy=S.development.academy.filter(p=>p!==forme);
    Object.assign(forme,{academy:false,age:22,salary:1100,contractEnd:S.season});
    Object.assign(forme.dev,{minutes:800,appearances:10,seasonStart:forme.rating-3});
    c.base=Math.round(dsContratsVue(forme,ds.evaluation).estime)+4;
    for (const p of c.players) {
      p.contractEnd=S.season+1;
      p.dev.retireAge=Math.max(p.dev.retireAge,p.age+3);
      if(p.id.startsWith('youth-'+c.id+'-'))p.age=24;
    }
    const recrue=autre.players.find(p=>p.age>=24&&p.age<=29);
    recrue.contractEnd=S.season;
    const calendrier=calEtat(true), jour=CDWorldCareer.calendarToday(S), salaireRecrue=3000;
    calendrier.preContrats.push({id:'pre-'+ ++calendrier.seq,sens:'arrivee',etat:'signe',clubId:c.id,
      playerId:recrue.id,nom:recrue.name,pos:recrue.pos,autreId:autre.id,autre:autre.name,
      salaire:salaireRecrue,annees:2,prime:0,date:jour,echeance:jour,arrivee:calArrivee(),saison:S.season});
    const restants=c.players.slice();
    c.players.push(forme);
    const actuel=budgetLimites(false).get(c.id).limite, demande=askingWage(forme,'renew');
    const projete=Math.floor(actuel/52)+500, masseSansCandidat=projete-demande-salaireRecrue;
    const salaire=Math.floor(masseSansCandidat/restants.length);
    for (const p of restants) p.salary=salaire;
    restants[0].salary+=masseSansCandidat-restants.length*salaire;
    const ligue=budgetLigue(c.id);
    const credit=nativeClubBudget.creditAcademie(ligue,[{id:forme.id,age:23,salary:demande}],c.id);
    const juillet=nativeClubBudget.limites(budgetForces(),S.season,{types:budgetTypes(),credits:{[c.id]:credit}}).get(c.id).limite;
    dsContratsTrancher(false);
    const decision=S.manager.contractDesk.decisions.find(x=>x.id===forme.id);
    return {ligue,credit,actuel,juillet,masse:projete*52,decision:decision?.d,raison:decision?.raison};
  })())`));
  assert.equal(cas.ligue, 'prem');
  assert.equal(cas.credit, 115000, JSON.stringify(cas));
  assert.ok(cas.masse > cas.actuel && cas.masse <= cas.juillet, JSON.stringify(cas));
  assert.equal(cas.decision, 'prolonge', JSON.stringify(cas));
  assert.equal(seed(), graine);
  console.log('Premiership Monde : le crédit de juillet couvre la prolongation et le précontrat signé.');
} finally {
  jeu.fermer();
}
