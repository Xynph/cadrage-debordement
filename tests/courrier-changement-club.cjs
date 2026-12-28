'use strict';
// Changement de club (mobilité du manager) : le courrier « à répondre » de l'ancien club ne suit pas le manager.
// Chasse du 12/12/2026 : à la prise de poste, les demandes des joueurs de l'ancien club restaient « À répondre »
// dans la Réception du nouveau club et bloquaient « Continuer ». Elles sont désormais classées sans réponse (aucun
// effet de réponse sur l'ancien club ; l'amende d'une convocation de discipline restée sans suite reste à la charge
// de l'ancien club, comme à l'échéance), le courrier reste consultable, les suites prévues pour l'ancien club tombent.
// Journal d'avant la marque `courrierMutation` (worker.cjs) : la boîte passe telle quelle, comme avant.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {context}=require('./monde-harness.cjs');
const M=require('./helpers/carriere-monde.cjs');
const h=context(827381,{club:102});
after(()=>h.close());
const r=h.run;
r('managerMobilityEnable()');
r('S.phase="ended"');
const cible=r('S.clubs.filter(c=>c.id!==S.club&&CDWorldCareer.leagueId(S,c.id)===CDWorldCareer.leagueId(S,S.club)).map(c=>managerMobilityDecision(c.id)).filter(Boolean).find(c=>c.accepted)?.clubId');
assert.ok(Number.isInteger(cible),'un club accepte la candidature');
r(`managerMobilityApply(${cible});managerMobilityAccept("job-"+S.season+"-${cible}")`);
// Boîte de fin de saison de l'ancien club : deux demandes d'un joueur, une convocation de discipline, un courrier lu,
// une relance prévue plus tard.
r(`(()=>{const st=S.clubMail||(S.clubMail={version:1,seq:0,last:null,mails:[],sent:{},suites:[],memo:{lastF:{},lastType:{}}});
 const p=S.clubs[S.club].players[0].id,d=S.worldMode?.date||'2027-06-30';
 globalThis.essaiIds=[];const ajoute=(type,status,player)=>globalThis.essaiIds.push('mail-'+(st.seq+1))&&st.mails.push({id:'mail-'+(++st.seq),type,date:d,f:0,vars:{},player,status,choice:null});
 ajoute('temps_de_jeu','nouveau',p);ajoute('cadre_rdv','nouveau',p);ajoute('discipline','nouveau',null);ajoute('anniversaire','info',p);
 st.suites.push({type:'relance_temps_de_jeu',date:'2099-01-01',key:'relance:'+p,player:p,vars:{}});
 globalThis.essaiAncienJoueur=p;})()`);
const base=h.checkpoint();

function prendrePoste(ancien){
 h.restore(base);
 if(ancien)r('globalThis.nativeAncienCourrierMutation=true');
 const caisse=r('S.clubs[S.club].cash'),ancienClub=r('S.club');
 try{r('advanceSeason()');}finally{r('delete globalThis.nativeAncienCourrierMutation');}
 assert.equal(r('S.club'),cible,'prise de poste faite');
 return {ancienClub,caisse};
}

test('prise de poste : rien de l’ancien club ne reste à répondre, le courrier reste consultable',()=>{
 const {ancienClub}=prendrePoste(false);
 const mails=r('JSON.parse(JSON.stringify(S.clubMail.mails))'),ids=r('globalThis.essaiIds.slice()');
 const anciens=mails.filter(m=>['temps_de_jeu','cadre_rdv','discipline','anniversaire'].includes(m.type)&&ids.includes(m.id));
 assert.equal(anciens.length,4,'les quatre courriers restent dans les archives');
 assert.deepEqual(anciens.filter(m=>m.status==='nouveau').map(m=>m.type),[],'plus rien à répondre');
 assert.ok(anciens.every(m=>m.choice===null),'aucune réponse donnée à la place du manager');
 assert.equal(anciens.find(m=>m.type==='anniversaire').status,'info');
 assert.equal(r('S.clubMail.suites.filter(su=>su.type!=="verdict_appel").length'),0,'les relances de l’ancien club tombent');
 // Amende de discipline restée sans suite : à l'ancien club, pas au nouveau.
 assert.ok(r(`S.managerMobility.archives.find(a=>a.clubId===${ancienClub}).ledger.some(x=>/discipline/.test(x.title))`),'ligne d’amende dans le journal archivé');
 assert.doesNotThrow(()=>r("nativeSystems.domain('clubMail').validate(S)"),'boîte valide');
 // Le courrier du nouveau club arrive normalement ensuite.
 assert.equal(r("nativeSystems.domain('clubMail').stops(S).filter(x=>x.joueur===globalThis.essaiAncienJoueur).length"),0);
});

test('journal d’avant le correctif : la boîte passe telle quelle',()=>{
 prendrePoste(true);
 assert.equal(r('S.clubMail.mails.filter(m=>m.status==="nouveau"&&globalThis.essaiIds.includes(m.id)).length'),3);
 assert.equal(r('S.clubMail.suites.length'),1);
});

// Renvoi par le conseil (renvoi-manager.cjs, marque `renvoiManager`, 22/12/2026) : avertissement, ultimatum, renvoi ; puis sans club
// comme dans FM (23/12/2026) : le temps avance, il postule ou un club lui écrit. La confiance et le bilan de direction sont posés dans S, puis le conseil se réunit comme après une semaine close.
const D="nativeSystems.domain('renvoiManager')",REGLES=require('../native/engine/renvoi-manager.json');
const conseil=(options={})=>{
 const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,...options}});
 // Première réception du courrier : mémoire seule. Quatorze semaines closes : protection passée, bilans de la saison faits.
 c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
 return c;
};
const lire=(c,code)=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
const lettres=c=>lire(c,"S.clubMail.mails.filter(m=>m.type.startsWith('renvoi_'))");
// Réunion du lundi à cette confiance ; `bilan` : un bilan de direction rendu depuis la dernière lettre (écrite avant lui).
const reunion=(c,trust,{bilan=true}={})=>c.run(`(()=>{S.trust=${trust};S.renvoi.semaine=null;
 ${bilan?`if(S.renvoi.lettre!==null)S.renvoi.lettre=S.worldMode.week-1;
 S.careerManagement.boardHistory.unshift({season:S.season,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});`:''}
 ${D}.observe();return S.renvoi.etape;})()`);
const libre=c=>c.run('S.national.role.club===false');
const renvoyer=c=>{reunion(c,29);reunion(c,29);reunion(c,5);assert.ok(libre(c),'renvoyé');};
// Lundi d'un manager sans club, un club écrit à coup sûr : ses lettres ouvertes.
const lundi=c=>{c.run(`nativeRenvoiReglages.postes.chance=100;S.renvoi.semaine=null;${D}.observe()`);return lettres(c).filter(m=>m.type==='renvoi_poste'&&m.status==='nouveau');};
let c14=null,base14=null;
const saison=()=>{if(!c14){c14=conseil();for(let i=0;i<14;i++){c14.week(1,{validate:false});c14.run("S.renvoi.semaine=null");}c14.run("S.renvoi={...S.renvoi,etape:'serein',lettre:null,ultimatum:null,ultimatumSaison:false}");
 // Le conseil ne va plus loin que l’avertissement que si l’objectif est raté : place demandée juste devant celle du club.
 const rang=c14.run('CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).findIndex(r=>r.clubId===S.club)')+1;assert.ok(rang>1,'club derrière un autre');
 c14.run(`S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=${rang-1}`);base14=c14.checkpoint();}c14.restore(base14);return c14;};
after(()=>c14?.close());

test('conseil : trois temps, une lettre à chaque étape, jamais sans nouveau bilan',{timeout:900000},()=>{
 const c=saison(),Q=REGLES.seuils;
 assert.equal(reunion(c,Q.avertissement),'serein','à 40, rien');
 assert.equal(reunion(c,Q.avertissement-1),'averti');
 assert.equal(reunion(c,Q.ultimatum-1,{bilan:false}),'averti','sans nouveau bilan, le conseil attend');
 assert.equal(reunion(c,Q.ultimatum),'averti','à 30, pas d’ultimatum');
 assert.equal(reunion(c,Q.ultimatum-1),'ultimatum');
 assert.deepEqual(lettres(c).map(m=>[m.type,m.status]),[['renvoi_avertissement','info'],['renvoi_ultimatum','nouveau']]);
 // Le constat suit la vraie place : jamais « on attendait la 12e place » quand le club est devant.
 const but=lire(c,"S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target"),derriere=lire(c,'CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).findIndex(r=>r.clubId===S.club)')+1>but;
 for(const m of lettres(c))assert.match(m.vars.constat,derriere?/on attendait|L’objectif/:/pourtant|ne suffit pas/);
 const u=lire(c,'S.renvoi.ultimatum'),w=c.run('S.worldMode.week');
 assert.equal(u.echeance-w,REGLES.delais.ultimatum);
 assert.equal(reunion(c,Q.ultimatum-1),'ultimatum','avant l’échéance, au-dessus de 15 : le délai court');
 assert.ok(!libre(c));
 // Ultimatum réussi, puis rechute : un seul ultimatum par saison.
 assert.equal(reunion(c,Q.retour),'serein');
 reunion(c,Q.avertissement-1);
 assert.equal(reunion(c,Q.ultimatum-1),'averti','un seul ultimatum par saison');
 assert.equal(lettres(c).length,2,'pas de lettre en double');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});

// Seuil de l’ultimatum passé de 30 à 35 (décision de Léo, 27/12/2026, marque `seuilUltimatum`) : une ligne sans la marque garde 30.
test('conseil : ultimatum sous 35 ; une ligne de journal d’avant garde 30',{timeout:900000},()=>{
 const c=saison();
 const a=trust=>{c.restore(base14);reunion(c,39);return reunion(c,trust);};
 assert.deepEqual([a(35),a(34),a(32),a(30)],['averti','ultimatum','ultimatum','ultimatum']);
 c.run('globalThis.nativeAncienSeuilUltimatum=true');
 try{assert.deepEqual([a(34),a(32),a(30),a(29)],['averti','averti','averti','ultimatum']);}finally{c.run('delete globalThis.nativeAncienSeuilUltimatum');}
});

test('conseil : l’ultimatum manqué et la confiance sous 15 mènent au renvoi ; sans club, le temps avance',{timeout:900000},()=>{
 for(const cas of ['echeance','sous15']){
  const c=saison(),Q=REGLES.seuils,ancien=c.run('S.club'),semaine=c.run('S.worldMode.week');
  reunion(c,Q.ultimatum-1);reunion(c,Q.ultimatum-1);
  if(cas==='echeance'){c.run('S.renvoi.ultimatum.echeance=S.worldMode.week');reunion(c,Q.retour-1);}else reunion(c,Q.renvoi-1);
  assert.deepEqual(lire(c,'S.renvoi.renvois'),[{saison:1,semaine,club:ancien,motif:cas==='echeance'?'ultimatum':'confiance'}]);
  assert.deepEqual(lire(c,'[S.national.role.club,S.national.role.nation,S.club,S.renvoi.etape,S.managerMobility.pending]'),[false,null,ancien,'serein',null],'sans club, aucun poste pris d’office');
  assert.ok(Number.isInteger(c.run('S.national.reputationGardee')),'réputation gardée');
  assert.equal(lettres(c).at(-1).type,'renvoi_conseil');
  // Plus rien n'attend au club quitté.
  assert.deepEqual(lire(c,"S.clubMail.mails.filter(m=>m.status==='nouveau')"),[]);
  assert.equal(c.run("(S.sceneInvitations?.invitations||[]).filter(e=>e.status==='pending').length"),0,'entretiens fermés');
  assert.deepEqual(c.command('snapshot').clubLife.renvoiManager,{etape:'sans_club',echeance:null,detente:false,postes:[],renvois:1,immediat:true});
  assert.throws(()=>c.command('set_collective_focus',{focus:'aucune'}),/réservée au manager d’un club/);
  assert.doesNotThrow(()=>c.run('validateCareer(S)'));
 }
 // Ni prise de poste forcée ni fin de carrière, même après plusieurs renvois : des clubs restent à sa portée.
 const c=saison();
 c.run("S.renvoi.renvois=[1,2,3].map(i=>({saison:1,semaine:i,club:40+i,motif:'confiance'}))");
 renvoyer(c);
 assert.ok(libre(c)&&lire(c,D+'.candidats(S)').length>0);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});

test('conseil : protégé les premières semaines, après la dernière journée et avec le réglage détente',{timeout:900000},()=>{
 const c=saison(),essai=code=>{c.restore(base14);c.run(code);for(let i=0;i<4;i++)reunion(c,5);return lire(c,'({etape:S.renvoi.etape,libre:S.national.role.club===false})');};
 const calme={etape:'serein',libre:false};
 assert.notDeepEqual(essai(''),calme,'sans protection, le renvoi tombe');
 assert.deepEqual(essai('S.renvoi.depuis.semaine=S.worldMode.week-'+(REGLES.delais.protection-1)),calme,'premières semaines');
 assert.deepEqual(essai("S.worldMode.fixtures=S.worldMode.fixtures.filter(f=>f.week<S.worldMode.week||f.phase!=='league')"),calme,'plus de match de championnat');
 assert.deepEqual(essai('S.careerManagement.boardHistory=[];S.renvoi.detente=true'),calme,'détente');
 c.restore(base14);reunion(c,29);reunion(c,29);
 c.command('renvoi_detente',{oui:true});
 assert.deepEqual(lire(c,'({etape:S.renvoi.etape,detente:S.renvoi.detente})'),{etape:'serein',detente:true},'l’ultimatum en cours tombe');
 // Carrière créée avant la règle : aucun état, jamais de renvoi.
 c.restore(base14);c.run('delete S.renvoi');c.run(`S.trust=2;${D}.observe()`);
 assert.equal(c.run('S.renvoi'),undefined);
 assert.throws(()=>c.command('renvoi_detente',{oui:true}),/indisponible/);
});

test('sans club : un club écrit le lundi, sa lettre se décline ou se prend, poste pris le lundi',{timeout:900000},()=>{
 const c=saison();
 c.run("S.careerManagement.sponsor={key:'prudent',season:S.season};S.cashHistory=[{date:'2026-10-01',saison:1,cash:1}]");
 // Décor : les 14 semaines ont avancé sans lever le courrier ; leurs cartons sont tenus pour déjà notifiés, sinon la convocation
 // de discipline tombe d'un coup après le renvoi (son amende à l'ancien club, règle voulue, est vérifiée par le premier test).
 c.run("S.clubMail.memo.cartons=99");
 const ancien=c.run('S.club'),caisse=c.run('S.clubs[S.club].cash'),effectif=c.run('S.clubs[S.club].players.length'),semaine=c.run('S.worldMode.week');
 renvoyer(c);
 const attendu=lire(c,D+'.candidats(S)')[0],[premiere,...trop]=lundi(c);
 assert.deepEqual([premiere?.club,trop.length],[attendu,0],'une lettre, du club le mieux placé');
 assert.ok(c.run(`worldClub(${attendu}).reputation`)<c.run('worldClub(S.club).reputation')&&c.run(`S.worldMode.fixtures.filter(f=>f.phase==='league'&&f.week>=S.worldMode.week&&[f.homeId,f.awayId].includes(${attendu})).length`)>=REGLES.matchsRestantsMin);
 assert.equal(c.run(`nativeSystems.domain('clubMail').adjoint(S,'${premiere.id}')`),null,'Gabi ne choisit pas à sa place');
 const vue=c.command('snapshot').clubLife;
 assert.deepEqual(vue.renvoiManager.postes,[attendu]);
 assert.deepEqual(vue.clubMail.mails.find(m=>m.id===premiere.id).reponses.map(r=>[r.id,r.disponible]),[['prendre_poste',true],['decliner',true]]);
 c.command('club_mail_reply',{id:premiere.id,choice:'decliner'});
 assert.deepEqual([libre(c),c.command('snapshot').clubLife.renvoiManager.postes],[true,[]],'décliné : toujours sans club');
 const [poste,...autres]=lundi(c);
 assert.ok(poste&&!autres.length&&poste.club!==premiere.club,'un club n’écrit qu’une fois par saison');
 c.command('club_mail_reply',{id:poste.id,choice:'prendre_poste'});
 assert.equal(c.run('S.club'),poste.club);
 assert.equal(c.run('S.worldMode.week'),semaine,'même semaine : la prochaine journée est la sienne');
 assert.deepEqual(lire(c,'[S.national.role.club,S.national.reputationGardee??null,S.trust]'),[true,null,60]);
 assert.equal(c.run(`S.clubs[${ancien}].cash`),caisse);assert.equal(c.run(`S.clubs[${ancien}].players.length`),effectif);
 assert.equal(c.run('S.careerManagement.sponsor'),null);assert.equal(c.run('S.cashHistory'),undefined);
 const but=lire(c,"S.nativeBoardCalendar.objectives.find(o=>o.type==='rank')"),table=lire(c,'CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).map(r=>r.clubId)'),place=table.indexOf(poste.club)+1;
 assert.ok(but.target>=Math.min(place,table.length-1),'jamais mieux demandé que la place trouvée');
 assert.deepEqual(lire(c,'S.managerMobility.history.at(-1)'),{fromClub:ancien,toClub:poste.club,departureSeason:1,arrivalSeason:1,offerId:'job-1-'+poste.club,renvoi:true});
 assert.deepEqual(lettres(c).filter(m=>m.status==='nouveau'),[]);
 assert.deepEqual(lire(c,'S.clubMail.memo.arrivals'),{},'l’effectif trouvé à l’arrivée n’est pas pris pour des recrues');
 assert.deepEqual(lire(c,'[S.renvoi.renvois.length,S.renvoi.offres,S.renvoi.club]'),[1,[],poste.club]);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
 // Protégé dans son nouveau poste ; la semaine suivante se joue avec lui.
 c.run('delete S.clubMeetings;S.trust=5');c.week(1);
 assert.equal(c.run('S.renvoi.etape'),'serein');
});

test('sans club : candidatures ouvertes pendant la saison, un club à sa portée accepte ; carrière d’avant inchangée',{timeout:900000},()=>{
 const c=saison(),carriere=()=>c.command('snapshot').clubLife.managerCareer;
 assert.equal(carriere().window,false,'en poste : candidatures à l’intersaison seulement');
 renvoyer(c);
 const p=carriere(),cible=p.opportunities.find(o=>o.accepted),refus=p.opportunities.find(o=>o.reason==='reputation');
 assert.ok(p.window&&cible,'candidatures ouvertes, un club accepte');
 assert.ok(cible.clubReputation<=REGLES.postes.plancher&&refus.clubReputation>REGLES.postes.plancher,'à sa portée, pas au-dessus');
 c.command('manager_career_apply',{context:p.context,clubId:refus.clubId});
 assert.equal(lire(c,'S.managerMobility.applications.at(-1).status'),'rejected');
 c.command('manager_career_apply',{context:p.context,clubId:cible.clubId});
 c.command('manager_career_accept',{context:p.context,offerId:'job-1-'+cible.clubId,confirmed:true});
 // Un lundi : poste pris le jour même (en milieu de semaine : le lundi qui suit, vérifié sur la carrière rejouée plus bas).
 assert.deepEqual(lire(c,'[S.club,S.national.role.club,S.managerMobility.pending]'),[cible.clubId,true,null]);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
 // Carrière d'avant la règle : candidatures à l'intersaison seulement, même sans club.
 c.restore(base14);renvoyer(c);c.run('globalThis.nativeAncienRenvoi=true');
 try{assert.equal(c.run('managerMobilityWindow()'),false);}finally{c.run('delete globalThis.nativeAncienRenvoi');}
});

test('conseil : ce qui ne suit pas le manager, la sélection qu’il garde',{timeout:900000},()=>{
 const c=saison();
 // Détente avec l’ultimatum sans réponse : sa lettre n’attend plus rien.
 reunion(c,29);reunion(c,29);c.command('renvoi_detente',{oui:true});
 assert.deepEqual(lettres(c).filter(m=>m.status==='nouveau'),[],'ultimatum coupé : lettre classée');
 // Double poste : renvoyé de son club, il garde sa sélection.
 c.restore(base14);c.run("S.national.role={...S.national.role,nation:'FRA'}");renvoyer(c);
 assert.deepEqual(lire(c,'[S.national.role.club,S.national.role.nation]'),[false,'FRA']);
 // Carrière sans sélections : pas d'état « sans club », le conseil attend.
 c.restore(base14);c.run('delete S.national');reunion(c,29);reunion(c,29);reunion(c,5);
 assert.deepEqual(lire(c,'[S.renvoi.renvois.length,S.renvoi.etape]'),[0,'ultimatum']);
 // Nouveau poste : ni les promotions de jeunes ni les recherches en cours de l’ancien club.
 c.restore(base14);renvoyer(c);
 c.run("Object.assign(S.careerManagement,{promotions:3,academySpent:1000,academyWeeks:2,lastAcademyWeek:4});S.rechercheFM={version:1,compteur:1,recherches:[{id:'r1',status:'active',fm:{resultats:[]}}],vus:[]}");
 const [poste]=lundi(c);
 c.command('club_mail_reply',{id:poste.id,choice:'prendre_poste'});
 assert.equal(c.run('S.club'),poste.club);
 assert.deepEqual(lire(c,'[S.careerManagement.promotions,S.careerManagement.academySpent,S.careerManagement.academyWeeks,S.careerManagement.lastAcademyWeek]'),[0,0,0,null],'centre de formation');
 assert.deepEqual(lire(c,'S.rechercheFM.recherches'),[],'recherches');
});

test('conseil : objectif tenu, un avertissement possible mais ni ultimatum ni renvoi',{timeout:900000},()=>{
 const c=saison(),Q=REGLES.seuils,viser=cible=>c.run(`S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=${cible}`);
 const etat=()=>lire(c,'({etape:S.renvoi.etape,libre:S.national.role.club===false})'),averti={etape:'averti',libre:false};
 viser(16);
 for(const t of [Q.ultimatum-1,Q.ultimatum-1,Q.renvoi-1])reunion(c,t);
 assert.deepEqual(etat(),averti,'objectif tenu depuis le début');
 assert.deepEqual(lettres(c).map(m=>m.type),['renvoi_avertissement']);
 // Ultimatum parti en retard, puis l’objectif est rattrapé : il tombe, même à l’échéance.
 c.restore(base14);reunion(c,Q.ultimatum-1);assert.equal(reunion(c,Q.ultimatum-1),'ultimatum');
 viser(16);c.run('S.renvoi.ultimatum.echeance=S.worldMode.week');reunion(c,Q.renvoi-1);
 assert.deepEqual(etat(),averti,'objectif rattrapé');
 assert.deepEqual(lettres(c).filter(m=>m.status==='nouveau'),[],'sa lettre n’attend plus');
 // Rechute : l’ultimatum tombé ne compte pas pour celui de la saison, ni par l’objectif rattrapé ni par le réglage.
 viser(1);assert.equal(reunion(c,Q.ultimatum-1),'ultimatum','rechute après l’objectif rattrapé');
 c.command('renvoi_detente',{oui:true});c.command('renvoi_detente',{oui:false});
 reunion(c,Q.ultimatum-1);assert.equal(reunion(c,Q.ultimatum-1),'ultimatum','rechute après la détente');
 // Un objectif que le manager se fixe lui-même ne protège de rien.
 c.restore(base14);c.run("S.nativeBoardCalendar.objectives.unshift({...S.nativeBoardCalendar.objectives.find(o=>o.type==='rank'),id:'rank:1:perso',target:16})");
 reunion(c,Q.ultimatum-1);assert.equal(reunion(c,Q.ultimatum-1),'ultimatum','objectif personnel');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});

test('conseil : une baisse sans nouveau bilan (caisse dans le rouge, semaine sans match) ne déclenche rien',{timeout:900000},()=>{
 const c=saison(),Q=REGLES.seuils,suite=(...l)=>l.map(t=>reunion(c,t,{bilan:false})),etat=()=>lire(c,'({etape:S.renvoi.etape,libre:S.national.role.club===false})');
 reunion(c,Q.avertissement+5);
 assert.deepEqual(suite(35,25,Q.renvoi-1),['serein','serein','serein'],'dernier bilan à 45');
 c.restore(base14);reunion(c,Q.avertissement-1);reunion(c,Q.ultimatum+2);
 assert.deepEqual(suite(27,20,Q.renvoi-1),['averti','averti','averti'],'dernier bilan à 32');
 assert.deepEqual(etat(),{etape:'averti',libre:false});
 // Le bilan suivant, lui, compte.
 assert.equal(reunion(c,Q.ultimatum-1),'ultimatum');
 suite(Q.renvoi-1);assert.deepEqual(etat(),{etape:'ultimatum',libre:false},'ultimatum en cours, avant l’échéance');
 reunion(c,Q.renvoi-1);assert.equal(lire(c,'S.renvoi.renvois.at(-1)?.motif'),'confiance');
});

test('conseil : le prix du sursis est écrit en euros',{timeout:900000},()=>{
 const c=saison();
 reunion(c,29);reunion(c,29);
 const lettre=c.command('snapshot').clubLife.clubMail.mails.find(m=>m.type==='renvoi_ultimatum'),avant=c.run('budgetTransfertsEtat(false).enveloppe');
 assert.ok(avant>0,'une enveloppe à réduire');
 const effets=lettre.reponses.find(r=>r.id==='temps').effets,prix=Number(effets.match(/−([\d\s]+)€/)[1].replace(/\s/g,''));
 assert.match(effets,/^\+3 semaines, budget de transferts −/);
 c.command('club_mail_reply',{id:lettre.id,choice:'temps'});
 assert.equal(avant-c.run('budgetTransfertsEtat(false).enveloppe'),prix,'le prix annoncé est le prix payé');
});

// Sursis de remontée (28/12/2026, marque `sursisRemontee`) : vu en carrière longue, renvoi à Noël alors que le club passait de la 13e à la 5e place.
test('conseil : à l’échéance, confiance et classement en nette hausse valent un court sursis, une seule fois',{timeout:900000},()=>{
 const c=saison(),Q=REGLES.seuils,P=REGLES.remontee,DEPART=Q.ultimatum-6;
 const rang=c.run('CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).findIndex(r=>r.clubId===S.club)')+1;
 // Ultimatum posé, puis échéance avec `gain` de confiance et `places` gagnées depuis.
 const echeance=(gain,places,avant='')=>{c.restore(base14);reunion(c,DEPART);assert.equal(reunion(c,DEPART),'ultimatum');
  c.run(`S.renvoi.ultimatum.rang+=${places};S.renvoi.ultimatum.echeance=S.worldMode.week;${avant}`);reunion(c,DEPART+gain);};
 echeance(P.confiance,P.places);
 assert.ok(!libre(c),'sursis accordé');
 const u=lire(c,'S.renvoi.ultimatum');
 assert.deepEqual([u.confiance,u.rang,u.remontee,u.echeance-c.run('S.worldMode.week')],[DEPART,rang+P.places,true,P.sursis]);
 const lettre=lettres(c).at(-1);
 assert.equal(lettre.type,'renvoi_remontee');
 assert.deepEqual([lettre.vars.avant,lettre.vars.semaines],[(rang+P.places)+'e',P.sursis+' semaines']);
 assert.match(lettre.vars.echeance,/^le \d/);
 assert.equal(c.command('snapshot').clubLife.renvoiManager.echeance,u.date,'l’échéance affichée suit');
 // La lettre donne une échéance : le manager en prend acte, sans effet sur la confiance.
 const avis=c.command('snapshot').clubLife.clubMail.mails.find(m=>m.type==='renvoi_remontee'),jugee=c.run('S.trust');
 assert.deepEqual(avis.reponses.map(r=>r.id),['compris']);
 c.command('club_mail_reply',{id:avis.id,choice:'compris'});
 assert.equal(c.run('S.trust'),jugee,'sans effet');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
 // Une seule fois : à la nouvelle échéance, toujours sous le seuil de retour, c’est fini.
 c.run('S.renvoi.ultimatum.echeance=S.worldMode.week');reunion(c,DEPART+P.confiance);
 assert.ok(libre(c),'pas de second sursis');
 for(const [gain,places,cas] of [[P.confiance-1,P.places,'confiance trop peu remontée'],[P.confiance,P.places-1,'classement trop peu remonté']]){
  echeance(gain,places);assert.ok(libre(c),cas);
 }
 // La confiance effondrée passe avant tout sursis.
 echeance(Q.renvoi-1-DEPART,P.places);assert.ok(libre(c),'sous 15');
 // Ligne de journal d’avant la règle : rien de noté à l’ultimatum, renvoi à l’échéance comme avant.
 c.run('globalThis.nativeAncienSursisRemontee=true');
 try{c.restore(base14);reunion(c,DEPART);reunion(c,DEPART);
  assert.deepEqual(Object.keys(lire(c,'S.renvoi.ultimatum')),['semaine','echeance','date']);
  c.run('S.renvoi.ultimatum.echeance=S.worldMode.week');reunion(c,Q.retour-1);assert.ok(libre(c),'renvoyé comme avant');
 }finally{c.run('delete globalThis.nativeAncienSursisRemontee');}
});

test('conseil : sauvegarde rouverte au même point, journal rejoué à l’identique',{timeout:1200000},()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-renvoi-')),copie=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-renvoi-rejeu-'));
 const ouvrir=d=>M.ouvrir({dataDir:d,deferredCommits:true,testVm:true,mandatoryPress:false,journal:true,savePolicy:'mois',renvoiManager:true});
 // calendarMail suit le calendrier du club à la projection qui suit une commande : absente d'un rejeu, refaite à la commande suivante.
 const etat=j=>j.bridge.vm.run('JSON.stringify({...S,calendarMail:null})');
 c14?.close();c14=null; // une carrière de moins en mémoire
 const jeu=ouvrir(dir);let rejeu=null;
 // Arrêt brutal : copie du profil et de son journal, rouverte par un autre moteur.
 const rouvrir=()=>{fs.rmSync(copie,{recursive:true,force:true});fs.cpSync(dir,copie,{recursive:true});fs.rmSync(path.join(copie,'PrototypeGodot','profil.lock'),{force:true});return ouvrir(copie);};
 try{
  const vm=code=>jeu.bridge.vm.run(code);
  let m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:29,start:'veille',detailedLeagues:[]}));
  // Bilan rendu, conseil réuni (début de semaine et protection écartés le temps de la réunion).
  const reunir=trust=>vm(`(()=>{const j=S.worldMode.day,p=nativeRenvoiReglages.delais.protection;S.worldMode.day=0;nativeRenvoiReglages.delais.protection=0;S.trust=${trust};S.renvoi.semaine=null;
   if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});
   ${D}.observe();S.worldMode.day=j;nativeRenvoiReglages.delais.protection=p;return S.renvoi.etape;})()`);
  assert.equal(reunir(29),'averti');assert.equal(reunir(29),'ultimatum');
  jeu.call('save');
  jeu.call('club_mail_reply',{id:JSON.parse(vm("JSON.stringify(S.clubMail.mails.find(x=>x.type==='renvoi_ultimatum').id)")),choice:'temps'});
  jeu.call('renvoi_detente',{oui:true});jeu.call('renvoi_detente',{oui:false});
  rejeu=rouvrir();assert.equal(etat(rejeu),etat(jeu),'ultimatum, réponse et réglage rejoués à l’identique');rejeu.bridge.close();rejeu=null;
  vm("S.renvoi.ultimatumSaison=false");assert.equal(reunir(29),'averti');reunir(5);
  assert.ok(vm('S.national.role.club===false'),'sans club');
  jeu.call('save');
  const depart=vm('JSON.stringify([S.renvoi,S.national.role])');
  rejeu=rouvrir();assert.equal(rejeu.bridge.vm.run('JSON.stringify([S.renvoi,S.national.role])'),depart,'renvoi rouvert sans club');rejeu.bridge.close();rejeu=null;
  // Candidature en cours de saison, poste pris le lundi qui suit.
  m=jeu.regler(jeu.call('advance_day',{fromDate:jeu.call('snapshot').meta.calendarToday}));
  const carriere=m.clubLife.managerCareer,cible=carriere.opportunities.find(o=>o.accepted);
  assert.ok(carriere.window&&cible,'candidatures ouvertes, un club accepte');
  jeu.call('manager_career_apply',{context:carriere.context,clubId:cible.clubId});
  m=jeu.call('manager_career_accept',{context:carriere.context,offerId:'job-1-'+cible.clubId,confirmed:true});
  assert.ok(vm('S.worldMode.day>0&&S.national.role.club===false'),'en milieu de semaine : pas avant lundi');
  assert.deepEqual([m.clubLife.renvoiManager.attendu,m.clubLife.renvoiManager.lundi],[cible.clubId,true]);
  const lignes=fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8').split('\n').filter(Boolean).slice(1).map(l=>JSON.parse(l));
  assert.ok(lignes.some(l=>l.c==='manager_career_accept')&&lignes.every(l=>l.renvoiManager===true),'marque renvoiManager sur chaque ligne');
  assert.ok(lignes.every(l=>l.seuilUltimatum===true),'marque seuilUltimatum sur chaque ligne');
  assert.ok(lignes.every(l=>l.sursisRemontee===true),'marque sursisRemontee sur chaque ligne');
  rejeu=rouvrir();assert.equal(etat(rejeu),etat(jeu),'candidature rejouée à l’identique');rejeu.bridge.close();rejeu=null;
  for(let j=0;j<9&&vm('S.national.role.club===false');j++)m=jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));
  assert.deepEqual(JSON.parse(vm('JSON.stringify([S.club,S.worldMode.day,S.managerMobility.pending])')),[cible.clubId,0,null],'poste pris à l’ouverture de la semaine');
  jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));
  rejeu=rouvrir();assert.equal(etat(rejeu),etat(jeu),'prise de poste rejouée à l’identique');
 }finally{jeu.fermer();rejeu?.fermer();for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
