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

// Renvoi par le conseil (renvoi-manager.cjs, marque `renvoiManager`, 22/12/2026) : avertissement, ultimatum, renvoi, autre club tout de
// suite. La confiance et le bilan de direction sont posés dans S, puis le conseil se réunit comme après une semaine close.
const D="nativeSystems.domain('renvoiManager')",REGLES=require('../native/engine/renvoi-manager.json');
const conseil=(options={})=>{
 const c=context(4242,{club:29,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,...options}});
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
let c14=null,base14=null;
const saison=()=>{if(!c14){c14=conseil();for(let i=0;i<14;i++){c14.week(1,{validate:false});c14.run("S.renvoi.semaine=null");}c14.run("S.renvoi={...S.renvoi,etape:'serein',lettre:null,ultimatum:null,ultimatumSaison:false,depart:null,fin:null}");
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
 assert.equal(c.run('S.renvoi.depart'),null);
 // Ultimatum réussi, puis rechute : un seul ultimatum par saison.
 assert.equal(reunion(c,Q.retour),'serein');
 reunion(c,Q.avertissement-1);
 assert.equal(reunion(c,Q.ultimatum-1),'averti','un seul ultimatum par saison');
 assert.equal(lettres(c).length,2,'pas de lettre en double');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});

test('conseil : l’ultimatum manqué et la confiance sous 15 mènent au renvoi, et à d’autres postes',{timeout:900000},()=>{
 for(const cas of ['echeance','sous15']){
  const c=saison(),Q=REGLES.seuils;
  reunion(c,Q.ultimatum-1);reunion(c,Q.ultimatum-1);
  if(cas==='echeance'){c.run('S.renvoi.ultimatum.echeance=S.worldMode.week');reunion(c,Q.retour-1);}else reunion(c,Q.renvoi-1);
  const d=lire(c,'S.renvoi.depart');
  assert.equal(d?.motif,cas==='echeance'?'ultimatum':'confiance');
  assert.ok(d.postes.length>0&&d.postes.length<=REGLES.postes.offres);
  for(const id of d.postes)assert.ok(c.run(`worldClub(${id}).reputation`)<c.run('worldClub(S.club).reputation')&&c.run(`S.worldMode.fixtures.filter(f=>f.phase==='league'&&f.week>=S.worldMode.week&&[f.homeId,f.awayId].includes(${id})).length`)>=REGLES.matchsRestantsMin,'club plus modeste, avec des matchs à jouer');
  assert.deepEqual(lettres(c).slice(-1-d.postes.length).map(m=>m.type),['renvoi_conseil',...d.postes.map(()=>'renvoi_poste')]);
  // Plus rien n'attend au club quitté : seuls les postes proposés sont à trancher.
  assert.deepEqual([...new Set(lire(c,"S.clubMail.mails.filter(m=>m.status==='nouveau').map(m=>m.type)"))],['renvoi_poste']);
  assert.equal(c.run("(S.sceneInvitations?.invitations||[]).filter(e=>e.status==='pending').length"),0,'entretiens fermés');
  assert.throws(()=>c.command('advance_day',{fromDate:c.run('CDWorldCareer.calendarToday(S)')}),/choisis ton prochain club/);
  assert.throws(()=>c.command('set_collective_focus',{focus:'aucune'}),/choisis ton prochain club/);
 }
});

test('conseil : protégé les premières semaines, après la dernière journée et avec le réglage détente',{timeout:900000},()=>{
 const c=saison(),essai=code=>{c.restore(base14);c.run(code);for(let i=0;i<4;i++)reunion(c,5);return lire(c,'({etape:S.renvoi.etape,depart:S.renvoi.depart})');};
 const calme={etape:'serein',depart:null};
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

test('conseil : poste pris le lundi, carrière valide, objectif à la portée du club, ancien club intact',{timeout:900000},()=>{
 const c=saison();
 c.run("S.careerManagement.sponsor={key:'prudent',season:S.season};S.cashHistory=[{date:'2026-10-01',saison:1,cash:1}]");
 reunion(c,29);reunion(c,29);reunion(c,5);
 const ancien=c.run('S.club'),caisse=c.run('S.clubs[S.club].cash'),effectif=c.run('S.clubs[S.club].players.length'),semaine=c.run('S.worldMode.week'),poste=lettres(c).find(m=>m.type==='renvoi_poste');
 assert.equal(c.run(`nativeSystems.domain('clubMail').adjoint(S,'${poste.id}')`),null,'Gabi ne choisit pas à sa place');
 c.command('club_mail_reply',{id:poste.id,choice:'prendre_poste'});
 assert.equal(c.run('S.club'),poste.club);
 assert.equal(c.run('S.worldMode.week'),semaine,'même semaine : la prochaine journée est la sienne');
 assert.equal(c.run('S.trust'),60);
 assert.equal(c.run(`S.clubs[${ancien}].cash`),caisse);assert.equal(c.run(`S.clubs[${ancien}].players.length`),effectif);
 assert.equal(c.run('S.careerManagement.sponsor'),null);assert.equal(c.run('S.cashHistory'),undefined);
 const but=lire(c,"S.nativeBoardCalendar.objectives.find(o=>o.type==='rank')"),table=lire(c,'CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).map(r=>r.clubId)'),place=table.indexOf(poste.club)+1;
 assert.ok(but.target>=Math.min(place,table.length-1),'jamais mieux demandé que la place trouvée');
 assert.deepEqual(lire(c,'S.managerMobility.history.at(-1)'),{fromClub:ancien,toClub:poste.club,departureSeason:1,arrivalSeason:1,offerId:'job-1-'+poste.club,renvoi:true});
 assert.deepEqual(lettres(c).filter(m=>m.status==='nouveau'),[],'les autres offres sont classées');
 assert.deepEqual(lire(c,'S.clubMail.memo.arrivals'),{},'l’effectif trouvé à l’arrivée n’est pas pris pour des recrues');
 assert.equal(lire(c,'S.renvoi').renvois.length,1);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
 // Protégé dans son nouveau poste ; la semaine suivante se joue avec lui.
 c.run('delete S.clubMeetings;S.trust=5');c.week(1);
 assert.equal(c.run('S.renvoi.etape'),'serein');
});

test('conseil : ce qui ne suit pas le manager, et ce que le conseil ne fait plus',{timeout:900000},()=>{
 const c=saison();
 // Détente avec l’ultimatum sans réponse : sa lettre n’attend plus rien.
 reunion(c,29);reunion(c,29);c.command('renvoi_detente',{oui:true});
 assert.deepEqual(lettres(c).filter(m=>m.status==='nouveau'),[],'ultimatum coupé : lettre classée');
 // Double poste sans aucun club à proposer : pas de renvoi, la carrière continue.
 c.restore(base14);reunion(c,29);reunion(c,29);
 c.run("S.national={...S.national,role:{...S.national?.role,club:true,nation:'FRA'}};S.worldMode.fixtures=S.worldMode.fixtures.filter(f=>f.phase!=='league'||[f.homeId,f.awayId].includes(S.club))");
 reunion(c,5);
 assert.deepEqual(lire(c,'({depart:S.renvoi.depart,fin:S.renvoi.fin})'),{depart:null,fin:null},'double poste');
 // Renvoyé : le conseil quitté ne propose plus de cap.
 c.restore(base14);reunion(c,29);reunion(c,29);reunion(c,5);
 c.run("nativeSystems.domain('defisConseil').activer(S)");
 assert.equal(c.run("nativeSystems.domain('defisConseil').observe()"),0,'aucun cap après le renvoi');
 // Nouveau poste : ni les promotions de jeunes ni les recherches en cours de l’ancien club.
 c.run("Object.assign(S.careerManagement,{promotions:3,academySpent:1000,academyWeeks:2,lastAcademyWeek:4});S.rechercheFM={version:1,compteur:1,recherches:[{id:'r1',status:'active',fm:{resultats:[]}}],vus:[]}");
 c.run(`${D}.prendre(S.renvoi.depart.postes[0])`);
 assert.deepEqual(lire(c,'[S.careerManagement.promotions,S.careerManagement.academySpent,S.careerManagement.academyWeeks,S.careerManagement.lastAcademyWeek]'),[0,0,0,null],'centre de formation');
 assert.deepEqual(lire(c,'S.rechercheFM.recherches'),[],'recherches');
});

test('conseil : objectif tenu, un avertissement possible mais ni ultimatum ni renvoi',{timeout:900000},()=>{
 const c=saison(),Q=REGLES.seuils,viser=cible=>c.run(`S.nativeBoardCalendar.objectives.find(o=>o.type==='rank').target=${cible}`);
 const etat=()=>lire(c,'({etape:S.renvoi.etape,depart:S.renvoi.depart,fin:S.renvoi.fin})'),averti={etape:'averti',depart:null,fin:null};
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
 const c=saison(),Q=REGLES.seuils,suite=(...l)=>l.map(t=>reunion(c,t,{bilan:false})),etat=()=>lire(c,'({etape:S.renvoi.etape,depart:S.renvoi.depart,fin:S.renvoi.fin})');
 reunion(c,Q.avertissement+5);
 assert.deepEqual(suite(35,25,Q.renvoi-1),['serein','serein','serein'],'dernier bilan à 45');
 c.restore(base14);reunion(c,Q.avertissement-1);reunion(c,Q.ultimatum+2);
 assert.deepEqual(suite(27,20,Q.renvoi-1),['averti','averti','averti'],'dernier bilan à 32');
 assert.deepEqual(etat(),{etape:'averti',depart:null,fin:null});
 // Le bilan suivant, lui, compte.
 assert.equal(reunion(c,Q.ultimatum-1),'ultimatum');
 suite(Q.renvoi-1);assert.deepEqual(etat(),{etape:'ultimatum',depart:null,fin:null},'ultimatum en cours, avant l’échéance');
 reunion(c,Q.renvoi-1);assert.equal(etat().depart?.motif,'confiance');
});

test('conseil : le prix du sursis est écrit en euros, la page Carrière ne montre que les postes proposés',{timeout:900000},()=>{
 const c=saison(),carriere=()=>c.command('snapshot').clubLife.managerCareer;
 assert.equal(carriere().renvoi,undefined,'en poste : page inchangée');
 assert.ok(carriere().outlook.clubs.length>3);
 reunion(c,29);reunion(c,29);
 const lettre=c.command('snapshot').clubLife.clubMail.mails.find(m=>m.type==='renvoi_ultimatum'),avant=c.run('budgetTransfertsEtat(false).enveloppe');
 assert.ok(avant>0,'une enveloppe à réduire');
 const effets=lettre.reponses.find(r=>r.id==='temps').effets,prix=Number(effets.match(/−([\d\s]+)€/)[1].replace(/\s/g,''));
 assert.match(effets,/^\+3 semaines, budget de transferts −/);
 c.command('club_mail_reply',{id:lettre.id,choice:'temps'});
 assert.equal(avant-c.run('budgetTransfertsEtat(false).enveloppe'),prix,'le prix annoncé est le prix payé');
 c.restore(base14);reunion(c,29);reunion(c,29);reunion(c,5);
 const p=carriere();
 assert.deepEqual([p.renvoi,p.available],['renvoye',false]);
 assert.deepEqual(p.outlook.clubs.map(x=>x.clubId).sort(),lire(c,'S.renvoi.depart.postes').sort());
 assert.ok(p.outlook.clubs.every(x=>x.reason==='offer'));
});

test('conseil : plus aucun club, la carrière s’arrête mais se lit et se sauvegarde',{timeout:900000},()=>{
 const c=saison();
 c.run(`S.renvoi.renvois=Array.from({length:${REGLES.postes.dernierRenvoi-1}},(_,i)=>({saison:1,semaine:1,club:40+i,vers:50+i,motif:'confiance'}))`);
 reunion(c,29);reunion(c,29);reunion(c,5);
 assert.deepEqual(lire(c,'({depart:S.renvoi.depart,fin:!!S.renvoi.fin})'),{depart:null,fin:true});
 assert.equal(lettres(c).at(-1).type,'renvoi_fin');
 assert.throws(()=>c.command('advance_day',{fromDate:c.run('CDWorldCareer.calendarToday(S)')}),/carrière de manager est terminée/);
 const vue=c.command('snapshot').clubLife;
 assert.equal(vue.renvoiManager.etape,'fin');
 // La page Carrière dit la même chose que la lettre : aucun club à l’écoute, rien à activer.
 assert.deepEqual([vue.managerCareer.renvoi,vue.managerCareer.available,vue.managerCareer.outlook.clubs],['fin',false,[]],'page Carrière');
 assert.doesNotThrow(()=>c.command('save'));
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
  assert.ok(vm('!!S.renvoi.depart'));
  jeu.call('save');
  const depart=vm('JSON.stringify(S.renvoi)');
  rejeu=rouvrir();assert.equal(rejeu.bridge.vm.run('JSON.stringify(S.renvoi)'),depart,'renvoi rouvert avant le choix');rejeu.bridge.close();rejeu=null;
  m=jeu.regler(jeu.call('club_mail_reply',{id:JSON.parse(vm("JSON.stringify(S.clubMail.mails.find(x=>x.type==='renvoi_poste'&&x.status==='nouveau').id)")),choice:'prendre_poste'}));
  jeu.regler(jeu.call('advance_day',{fromDate:m.meta.calendarToday}));
  const lignes=fs.readFileSync(path.join(dir,'PrototypeGodot','journal-actions.jsonl'),'utf8').split('\n').filter(Boolean).slice(1).map(l=>JSON.parse(l));
  assert.ok(lignes.some(l=>l.c==='club_mail_reply')&&lignes.every(l=>l.renvoiManager===true),'marque renvoiManager sur chaque ligne');
  rejeu=rouvrir();assert.equal(etat(rejeu),etat(jeu),'prise de poste rejouée à l’identique');
 }finally{jeu.fermer();rejeu?.fermer();for(const d of [dir,copie])fs.rmSync(d,{recursive:true,force:true});}
});
