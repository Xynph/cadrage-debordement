'use strict';
const files=[],commands=['staff_employment_enable','staff_employment_adopt','staff_employment_hire','staff_employment_renew','staff_employment_release','staff_employment_retire'];
function factory(){
 const LEGACY_POLICY='voluntary-role-wages-v1',POLICY='normal-staff-wages-v2',RATES={coach:500,assistant:350,formation:300,scout:250,analyst:250,medical:400,fitness:300,support:200},RESERVE=50000,MAX_CONTRACTS=512,CLAUSES=['formation','maintien','relegation'];
 const copy=x=>JSON.parse(JSON.stringify(x)),object=x=>!!x&&typeof x==='object'&&!Array.isArray(x),shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const int=(v,a,b)=>Number.isSafeInteger(v)&&v>=a&&v<=b,id=v=>typeof v==='string'&&/^[A-Za-z0-9:._-]{1,240}$/.test(v);
 const check=(ok,msg)=>{if(!ok)throw Error('Emploi rémunéré du staff : '+msg+'.');};
 const state=()=>typeof S==='undefined'?null:S,week=s=>s.worldMode?.week??s.franceMode?.week??(s.phase==='league'?s.round:({barrage:26,semi:27,final:28,ended:29}[s.phase]??s.round)),context=s=>({season:s.season,week:week(s),club:s.club});
 const people=s=>(s?.staffCareer?.people||[]).flat(),enabled=(s,club=s.club)=>s.staffEmployment?.clubs.some(c=>c.clubId===club)===true;
 const contractPerson=(s,c)=>c.endSeason>=s.season?people(s).find(p=>p.id===c.staffId&&p.clubId===c.clubId&&p.contractEnd>=s.season):null;
 const validContract=(s,c)=>!!contractPerson(s,c);
 const paid=s=>s.staffEmployment?.lastPayroll?.season===s.season&&s.staffEmployment.lastPayroll.week===week(s);
 const seasonWeeks=s=>typeof wageForecastWeeks==='function'?wageForecastWeeks(s):29;
 const remaining=(s,c)=>{const person=c.staffId?people(s).find(p=>p.id===c.staffId):null;const end=person&&Number.isSafeInteger(person.retireAge)&&Number.isSafeInteger(person.age)?Math.min(c.endSeason,s.season+Math.max(0,person.retireAge-person.age-1)):c.endSeason;return Math.max(0,seasonWeeks(s)-week(s)-(paid(s)?1:0))+Math.max(0,end-s.season)*seasonWeeks(s);};
 const remainingCommitment=(s,c)=>remaining(s,c)-(!paid(s)&&week(s)<seasonWeeks(s)&&!globalThis.nativeAncienForfaitStaff&&forfaitCouvre(s,c)?1:0);
 const legacyReplay=()=>typeof nativeLegacyStaffWage!=='undefined'&&nativeLegacyStaffWage;
 const normalPay=s=>!legacyReplay()&&!!(s.worldMode||s.franceMode);
 const policy=s=>normalPay(s)?POLICY:LEGACY_POLICY;
 // Les cotisations font partie du coût patronal. Une fois signé, le salaire reste fixe.
 function wageBasis(s,p,clubId){
  if(!normalPay(s))return null;
  const division=s.franceMode?CDFranceCompetition.leagueId(s,clubId):CDWorldCareer.leagueId(s,clubId);
  return {category:nativeStaffWageBudget.categorieStaff(p),division,level:p.level,weeks:seasonWeeks(s)};
 }
 const forfaitService=id=>globalThis.CDStaffServices?.RULES.SERVICES.find(sv=>sv.id===id);
 function weeklyWage({category,division,level,weeks,forfait}){
  if(forfait!==undefined)return forfaitService(forfait).salaire;
  const budget=nativeStaffWageBudget;
  return Math.round(budget.salaireStaffCategorie(category,division,level)*(1+budget.COTISATIONS)/weeks);
 }
 // Contrat négocié (staff-negociation.cjs, champ `nego`) : le montant signé reste le montant payé, jamais le barème.
 function contractWage(s,c,p=contractPerson(s,c)){
  const basis=!c.wageBasis&&!c.nego&&p?wageBasis(s,p,c.clubId):null;
  return basis?weeklyWage(basis):c.salary;
 }
 function basisForOffer(s,p,current,forfaits){
  const basis=wageBasis(s,p,s.club);
  if(!basis||globalThis.nativeAncienForfaitStaff)return basis;
  // Règle C : un renfort au forfait renouvelle au tarif de la place qu'il occupe sans son propre contrat
  // (renfort encore visé : forfait du service ; sinon barème ordinaire). Le contrat en cours garde son salaire.
  const forfait=current?.wageBasis?.forfait?globalThis.CDStaffServices?.forfaitsActifs(s,p.id).get(p.id):!current&&forfaits?.get(p.id);
  return forfait?{...basis,forfait}:basis;
 }
 const displayWage=(s,perPay)=>Math.round(perPay*seasonWeeks(s)/52);
 function quote(s,p,forfaits){
  const c=s.staffEmployment?.contracts.find(c=>c.staffId===p.id&&c.clubId===s.club&&validContract(s,c));
  const basis=basisForOffer(s,p,c,forfaits),salary=basis?weeklyWage(basis):RATES[p.role],paidSalary=c?contractWage(s,c,p):0;
  const adoption={staffId:p.id,clubId:s.club,startSeason:s.season,startWeek:week(s),endSeason:p.contractEnd,wageBasis:basis};
  // Affichage seulement (règle des joueurs) : salaire dû sur 52 semaines = montant par paie × paies de la saison ÷ 52.
  // salary et paidSalary restent les montants exacts de chaque paie, ceux du devis renvoyé au moteur.
  return {...copy(p),salary,employed:!!c,paidSalary,displaySalary:displayWage(s,salary),displayPaidSalary:displayWage(s,paidSalary),remainingPayments:c?remainingCommitment(s,c):0,adoptionCommitment:p.clubId===s.club?salary*remainingCommitment(s,adoption):0,severance:c?Math.min(2,remaining(s,c))*paidSalary:0};
 }
 function validate(s){
  if(!s||s.staffEmployment===undefined)return true;
  const st=s.staffEmployment;check(s.staffCareer?.version===1&&shape(st,['version','policy','clubs','contracts','payments','lastPayroll'])&&st.version===1&&[LEGACY_POLICY,POLICY].includes(st.policy),'version ou cycle staff requis');
  check(Array.isArray(st.clubs)&&st.clubs.length<=s.clubs.length&&new Set(st.clubs.map(c=>c.clubId)).size===st.clubs.length,'clubs invalides');
  for(const c of st.clubs)check(shape(c,['clubId','season','week'])&&int(c.clubId,0,s.clubs.length-1)&&int(c.season,1,s.season)&&int(c.week,0,100)&&(c.season<s.season||c.week<=week(s)),'activation invalide');
  check(Array.isArray(st.contracts)&&st.contracts.length<=MAX_CONTRACTS&&new Set(st.contracts.map(c=>c.staffId)).size===st.contracts.length,'contrats excessifs ou en double');
  const normal=st.policy===POLICY,budget=normal?nativeStaffWageBudget:null;
  for(const c of st.contracts){
   const fields=['staffId','clubId','role','salary','startSeason','startWeek','endSeason'];
   if(c?.wageBasis!==undefined)fields.push('wageBasis');
   if(c?.nego!==undefined)fields.push('nego');
   check(shape(c,fields)&&id(c.staffId)&&enabled(s,c.clubId)&&Object.hasOwn(RATES,c.role)&&int(c.startSeason,1,s.season)&&int(c.startWeek,0,100)&&(c.startSeason<s.season||c.startWeek<=week(s))&&int(c.endSeason,c.startSeason,Math.min(9999,s.season+3)),'engagement invalide');
   const basis=c.wageBasis;
   if(c.nego!==undefined)check(normal&&basis===undefined&&shape(c.nego,['prime','clauses','hebdo'])&&int(c.salary,25,1000000)&&int(c.nego.hebdo,1,1000000)&&int(c.nego.prime,0,100000000)
    &&Array.isArray(c.nego.clauses)&&c.nego.clauses.every(x=>CLAUSES.includes(x))&&new Set(c.nego.clauses).size===c.nego.clauses.length,'contrat négocié invalide');
   else if(basis===undefined)check(c.salary===RATES[c.role],'ancien salaire invalide');
   else check(normal&&shape(basis,['category','division','level','weeks',...(basis.forfait===undefined?[]:['forfait'])])
    &&(basis.forfait===undefined||!!forfaitService(basis.forfait))&&Object.hasOwn(budget.STAFF_REFERENCE,basis.category)
    &&Object.hasOwn(budget.DIVISIONS,basis.division)&&int(basis.level,40,85)&&int(basis.weeks,1,200)
    &&c.salary===weeklyWage(basis),'salaire du contrat invalide');
   const activation=st.clubs.find(x=>x.clubId===c.clubId);
   check(c.startSeason>activation.season||c.startSeason===activation.season&&c.startWeek>=activation.week,'engagement avant activation');
   const person=people(s).find(p=>p.id===c.staffId);
   if(person&&person.clubId===c.clubId){
    // Le réalignement du rôle dans la carrière ne rend pas le contrat invalide.
    const roleValide=person.role===c.role||CDStaffCareer.previousReferenceRole?.(s,person)===c.role;
    check(roleValide&&c.endSeason<=person.contractEnd,'rôle ou échéance incompatibles avec le contrat de carrière');
   }
  }
  check(Array.isArray(st.payments)&&st.payments.length<=256,'reçus excessifs');const seen=new Set();let previous=null;
  // Le plafond d'un reçu reste la capacité contractuelle multipliée par le plus haut salaire du barème.
  const maxPayment=normal?MAX_CONTRACTS*Math.max(...Object.keys(budget.DIVISIONS).map(division=>weeklyWage({category:'chef',division,level:85,weeks:seasonWeeks(s)}))):MAX_CONTRACTS*500;
  for(const p of st.payments){const key=p.season+':'+p.week+':'+p.clubId;check(shape(p,['season','week','clubId','amount'])&&int(p.season,1,s.season)&&int(p.week,0,100)&&(p.season<s.season||p.week<=week(s))&&enabled(s,p.clubId)&&int(p.amount,25,maxPayment)&&(normal||p.amount%25===0)&&!seen.has(key),'reçu invalide');seen.add(key);check(!previous||p.season>previous.season||p.season===previous.season&&p.week>=previous.week,'reçus désordonnés');previous=p;}
  check(st.lastPayroll===null||shape(st.lastPayroll,['season','week'])&&int(st.lastPayroll.season,1,s.season)&&int(st.lastPayroll.week,0,100)&&(st.lastPayroll.season<s.season||st.lastPayroll.week<=week(s)),'horloge invalide');
  if(previous)check(st.lastPayroll&&(st.lastPayroll.season>previous.season||st.lastPayroll.season===previous.season&&st.lastPayroll.week>=previous.week),'paie sans horloge');return true;
 }
 let delegating=false;
 function withCareer(command,p){delegating=true;try{return CDStaffCareer.execute(command,p);}finally{delegating=false;}}
 function execute(command,p){
  const s=state(),type=command?.replace('staff_employment_','');let actionCost=0;check(s&&['enable','adopt','hire','renew','release','retire'].includes(type),'commande inconnue');
  const fields=type==='enable'?[]:type==='hire'?['candidateId','years','salary']:type==='renew'?['staffId','years','salary']:type==='adopt'?['staffId','salary']:['staffId','severance'];
  check(shape(p,['confirmed','context',...fields])&&p.confirmed===true&&shape(p.context,['season','week','club']),'paramètres invalides');check(Object.keys(context(s)).every(k=>p.context[k]===context(s)[k]),'contexte périmé');check(!s.live&&s.phase==='league','gestion en saison régulière hors match');check(s.staffCareer?.version===1,'active les carrières du staff');validate(s);
  if(type==='enable'){
   check(!enabled(s),'club déjà activé');if(!s.staffEmployment)s.staffEmployment={version:1,policy:policy(s),clubs:[],contracts:[],payments:[],lastPayroll:null};s.staffEmployment.clubs.push({clubId:s.club,season:s.season,week:week(s)});
  }else{
   check(enabled(s),'activation du club requise');const st=s.staffEmployment,staffId=p.staffId??p.candidateId;check(id(staffId),'identifiant invalide');const person=people(s).find(q=>q.id===staffId);check(person,'profil indisponible');
   const current=st.contracts.find(c=>c.staffId===staffId&&c.clubId===s.club&&validContract(s,c));
   if(type==='release'||type==='retire'){
    check(person.clubId===s.club&&current,'contrat rémunéré absent');const cost=Math.min(2,remaining(s,current))*contractWage(s,current,person);check(p.severance===cost,'indemnité du devis modifiée');
    withCareer(type==='retire'?'staff_retire':'staff_release',{context:p.context,confirmed:true,staffId});if(cost)ledgerEntry('Rupture staff : '+person.name,-cost);actionCost=cost;st.contracts=st.contracts.filter(c=>c.staffId!==staffId);
   }else{
    let role=person.role;
    const forfaits=type==='adopt'||type==='renew'?globalThis.CDStaffServices?.forfaitsActifs(s):null;
    let basis=basisForOffer(s,person,current,forfaits),salary=basis?weeklyWage(basis):RATES[role];
    // Au rejeu du journal, un devis signé avant le réalignement garde le barème de son rôle historique.
    if(p.salary!==salary&&typeof nativeJournalReplay!=='undefined'&&nativeJournalReplay===true){
     const historique=CDStaffCareer.previousReferenceRole?.(s,person);
     if(historique&&historique!==role){
      role=historique;basis=basisForOffer(s,{...person,role},current,forfaits);salary=basis?weeklyWage(basis):RATES[role];
     }
    }
    check(salary!==undefined&&p.salary===salary,'salaire du devis modifié');
    check(type==='hire'?person.clubId===null:person.clubId===s.club,'appartenance incompatible');check(type!=='adopt'||!current,'contrat déjà adopté');
    const end=type==='adopt'?person.contractEnd:s.season+p.years-1;check(int(end,s.season,s.season+2),'échéance invalide');
    const c={staffId,clubId:s.club,role,salary,startSeason:s.season,startWeek:week(s),endSeason:end,...(basis?{wageBasis:basis}:{})};
    const commitments=st.contracts.filter(c=>validContract(s,c)&&c.clubId===s.club&&c.staffId!==staffId).concat(c);
    const provision=commitments.reduce((sum,contract)=>sum+contractWage(s,contract)*Math.min(8,remaining(s,contract)),0);check(s.clubs[s.club].cash>=RESERVE+provision,'réserve de 50 000 € et provision de huit paies requises');
    check(st.contracts.filter(c=>validContract(s,c)&&c.staffId!==staffId).length<MAX_CONTRACTS,'capacité contractuelle atteinte');
    if(type==='hire')withCareer('staff_hire',{context:p.context,confirmed:true,candidateId:staffId,years:p.years});
    else if(type==='renew')withCareer('staff_renew',{context:p.context,confirmed:true,staffId,years:p.years});
    st.contracts=st.contracts.filter(q=>q.staffId!==staffId&&validContract(s,q));st.contracts.push(c);if(basis)st.policy=POLICY;
   }
  }
  validate(s);return {staffEmploymentAction:{command,cost:actionCost,policy:policy(s)}};
 }
 // Barème d'une offre du club joué pour ce membre (montant par paie), tel que le devis l'écrit.
 function bareme(s,p){
  const current=s.staffEmployment?.contracts.find(c=>c.staffId===p.id&&c.clubId===s.club&&validContract(s,c));
  const forfaits=current?globalThis.CDStaffServices?.forfaitsActifs(s,p.id):null;
  const basis=basisForOffer(s,p,current,forfaits),salary=basis?weeklyWage(basis):RATES[p.role];
  return {bareme:salary,actuel:current?contractWage(s,current,p):salary,sousContrat:!!current};
 }
 // Trésorerie demandée pour une signature : réserve et huit paies de tous les contrats du club, celui-ci compris.
 function provision(s,staffId,salary,endSeason){
  const autres=contractsFor(s,s.club).filter(c=>c.staffId!==staffId).reduce((sum,c)=>sum+c.salary*Math.min(8,remaining(s,c)),0);
  const paies=salary===undefined?0:remaining(s,{staffId,endSeason});
  return {reserve:RESERVE,autres,total:RESERVE+autres+(salary||0)*Math.min(8,paies),paies};
 }
 // Ce membre passe-t-il par un contrat rémunéré : club activé, ou contrat déjà signé.
 const remunere=(s,staffId)=>enabled(s)||contractsFor(s,s.club).some(c=>c.staffId===staffId);
 // Signature d'une négociation (staff-negociation.cjs) : active la rémunération du club au besoin, engage ou prolonge dans
 // la carrière du staff puis écrit le contrat au montant signé. La trésorerie a été vérifiée par l'appelant.
 function signer(s,{staffId,renew,years,salary,nego}){
  const person=people(s).find(q=>q.id===staffId);check(person,'profil indisponible');
  check(int(years,1,3)&&int(salary,25,1000000),'durée ou salaire invalide');
  if(!enabled(s)){if(!s.staffEmployment)s.staffEmployment={version:1,policy:policy(s),clubs:[],contracts:[],payments:[],lastPayroll:null};s.staffEmployment.clubs.push({clubId:s.club,season:s.season,week:week(s)});}
  const st=s.staffEmployment,role=person.role,end=s.season+years-1,context_=context(s);
  check(st.contracts.filter(c=>validContract(s,c)&&c.staffId!==staffId).length<MAX_CONTRACTS,'capacité contractuelle atteinte');
  if(renew)withCareer('staff_renew',{context:context_,confirmed:true,staffId,years});
  else withCareer('staff_hire',{context:context_,confirmed:true,candidateId:staffId,years});
  st.contracts=st.contracts.filter(q=>q.staffId!==staffId&&validContract(s,q));
  st.contracts.push({staffId,clubId:s.club,role,salary,startSeason:s.season,startWeek:week(s),endSeason:end,nego});st.policy=POLICY;
  validate(s);
 }
 function contractsFor(s,clubId){
  const contracts=[];
  for(const c of s.staffEmployment?.contracts||[]){
   if(c.clubId!==clubId)continue;
   const person=contractPerson(s,c);
   if(person)contracts.push({...c,salary:contractWage(s,c,person)});
  }
  return contracts;
 }
 function forfaitCouvre(s,c){
  if(!s.worldMode||globalThis.nativeAnciennePaieStaffMonde)return false;
  const recu=globalThis.CDStaffServices?.recuSemaine(s,c.clubId);
  if(!recu)return false;
  // Reçu de séance sans identifiants (sauvegarde ou journal d'avant les forfaits) : on ne sait pas qui la séance a payé ;
  // aucune déduction, le contrat est payé à la clôture comme sur main (au plus une double paie, cette semaine-là).
  return Array.isArray(recu.ids)&&recu.ids.includes(c.staffId);
 }
 function payrollForecast(s,clubId){
  let hebdo=0,dejaAuForfait=0,forfaitAPayer=0;
  for(const c of contractsFor(s,clubId)){
   hebdo+=c.salary;
   if(paid(s))continue;
   if(forfaitCouvre(s,c))dejaAuForfait+=c.salary;
   else if(c.wageBasis?.forfait&&!globalThis.nativeAncienForfaitStaff)forfaitAPayer+=c.salary;
  }
  return {hebdo,dejaAuForfait,forfaitAPayer};
 }
 function postPayroll(s,clubId,amount,title){
  if(clubId===s.club)ledgerEntry(title,-amount);else s.clubs[clubId].cash-=amount;
 }
 function payroll(s,post=postPayroll){
  if(!s?.staffEmployment)return false;const st=s.staffEmployment,w=week(s),last=st.lastPayroll;
  if(last&&(last.season>s.season||last.season===s.season&&last.week>=w))return false;
  const totals=new Map();
  for(const c of st.contracts){
   const person=contractPerson(s,c);if(!person)continue;
   const basis=!c.wageBasis&&!c.nego?wageBasis(s,person,c.clubId):null;
   if(basis){c.wageBasis=basis;c.salary=weeklyWage(basis);st.policy=POLICY;}
   if(forfaitCouvre(s,c))continue;
   const total=totals.get(c.clubId)??{amount:0,forfait:0};
   total.amount+=c.salary;
   if(c.wageBasis?.forfait&&!globalThis.nativeAncienForfaitStaff)total.forfait+=c.salary;
   totals.set(c.clubId,total);
  }
  const title='Salaires du staff · semaine '+(w+1);
  for(const [clubId,{amount,forfait}]of totals){post(s,clubId,amount,title,forfait);st.payments.push({season:s.season,week:w,clubId,amount});}
  st.payments=st.payments.slice(-256);st.lastPayroll={season:s.season,week:w};return true;
 }
 function project(){
  const s=state();if(!s)return {available:false};
  // Salaire courant de chaque membre : contrat signé, sinon paie ordinaire du club au même barème.
  const forfaits=globalThis.CDStaffServices?.forfaitsActifs(s);
  const own=people(s).filter(p=>p.clubId===s.club).map(p=>quote(s,p,forfaits));
  const active=enabled(s),contracts=contractsFor(s,s.club),weeklyWages=contracts.reduce((n,c)=>n+c.salary,0),knownCommitment=contracts.reduce((n,c)=>n+c.salary*remainingCommitment(s,c),0),currentWeeklyTotal=own.reduce((n,p)=>n+(p.employed?p.paidSalary:p.salary),0);
  return {available:s.staffCareer?.version===1,enabled:active,canEnable:!active&&!s.live&&s.phase==='league',locked:!!s.live||s.phase!=='league',context:context(s),policy:policy(s),reserve:RESERVE,weeklyWages,knownCommitment,remainingPayments:contracts.reduce((n,c)=>n+remainingCommitment(s,c),0),weeksPerSeason:seasonWeeks(s),remainingCurrentSeason:Math.max(0,seasonWeeks(s)-week(s)-(paid(s)?1:0)),cash:s.clubs[s.club].cash,forecastAfterKnownStaff:s.clubs[s.club].cash-knownCommitment,
   own,currentWeeklyTotal,displayWeeklyTotal:displayWage(s,currentWeeklyTotal),displayWeeklyWages:displayWage(s,weeklyWages),candidates:people(s).filter(p=>p.clubId===null).map(p=>quote(s,p)),notice:'Activation sans coût. Chaque contrat signé est payé par son club, y compris après ton départ. Rupture plafonnée à deux paies, possible même en trésorerie négative pour arrêter la charge. Cette prévision soustrait uniquement le staff connu, hors autres recettes et dépenses.'};
 }
 function installHooks(){
  const domain=typeof nativeSystems==='undefined'?null:nativeSystems.domain('staffCareer');
  if(domain&&!domain.execute.__employment){const prior=domain.execute;domain.execute=function(command,p){const s=state();if(!delegating&&s&&enabled(s)&&(['staff_hire','staff_renew'].includes(command)||['staff_release','staff_retire'].includes(command)&&s.staffEmployment.contracts.some(c=>c.staffId===p?.staffId&&c.clubId===s.club&&validContract(s,c))))check(false,'utilise le contrat rémunéré et son devis');return prior.apply(this,arguments);};domain.execute.__employment=true;}
  installPayrollHook();return true;
 }
 // Le budget actif remplace financeWeek. Rétablir son crochet en France, où le staff n'a pas de paie ordinaire.
 function installPayrollHook(franceOnly=false){
  if(typeof financeWeek!=='function'||financeWeek.__employment)return;
  const prior=financeWeek,wrapped=function(){
   const result=prior.apply(this,arguments),s=state();
   if(!franceOnly||s?.franceMode&&!legacyReplay())payroll(s);
   return result;
  };
  Object.assign(wrapped,prior);wrapped.__employment=true;financeWeek=wrapped;
 }
 return {execute,project,validate,installHooks,installPayrollHook,payroll,contractsFor,payrollForecast,bareme,provision,signer,remunere};
}
module.exports={files,commands,factory};
