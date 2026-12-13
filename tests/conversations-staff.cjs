'use strict';
// Conversations avec le staff (lot 4, 07/12/2026) : l'adjoint, le médecin et le préparateur répondent dans le même panneau.
// Banque valide (aucun chiffre, chaque phrase proposée, chaque tempérament dans chaque moment), tempérament pur tiré de
// l'identifiant, estimation plus large à bas niveau, une discussion par membre et par semaine, refus sans rien écrire,
// « suivre son conseil » = la commande existante (même état que la commande seule), partie sans domaine inchangée,
// journal repris deux fois à l'identique, reprise en pleine conversation.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const Conv=require('../native/engine/conversations.cjs'),Staff=require('../native/engine/conversations-staff.cjs');
const T=Staff.factory(Staff.DATA,Conv.factory(Conv.DATA)),D=Staff.DATA;
const TEMPS=['Franc','Prudent','Pedagogue','Raleur','Enthousiaste'];

// --- Banque -------------------------------------------------------------------------------------------------------
assert.deepEqual(Staff.verifierBanque(),[],'banque du staff valide');
assert.ok(!/[0-9]/.test(JSON.stringify(D).replace(/"version":\s*1/,'')),'aucun chiffre dans la banque');
assert.ok(!/\b(fictif|IA|pack)\b/i.test(JSON.stringify(D)),'aucune mention hors jeu');
assert.deepEqual(Object.values(D.sujets).map(s=>s.role).sort(),['adjoint','autre','medical','medical','preparateur']);
const proposees=new Set(Object.values(D.moments).flatMap(m=>m.choix||[]));
for(const id of Object.keys(D.phrases))assert.ok(proposees.has(id),id+' proposée');
// Faire connaissance (recrutement, vidéo…) : formulations communes, ni voix de tempérament ni conseil.
const METIER=Object.entries(D.moments).filter(([id])=>!id.startsWith('acc.')),SUJETS=Object.entries(D.sujets).filter(([,s])=>s.role!=='autre');
for(const [id,m] of METIER)for(const t of TEMPS)assert.ok(m.dit.some(x=>x.car===t),id+' : voix '+t);
for(const [,su] of SUJETS)assert.ok(D.moments[su.ouverture].choix.some(id=>D.phrases[id].conseil),su.titre+' : conseil proposé');

// --- Règles pures : tempérament, estimation -------------------------------------------------------------------------
const vus=new Set();for(let i=0;i<200;i++)vus.add(T.temperament('staff-'+i));
assert.deepEqual([...vus].sort(),[...TEMPS].sort(),'les cinq tempéraments sont atteints');
assert.equal(T.temperament('x'),T.temperament('x'),'tempérament pur');
assert.ok(T.ecart(30)>T.ecart(60)&&T.ecart(60)>T.ecart(90),'fourchette plus large à bas niveau');
for(const [vrai,niv] of [[3,30],[3,55],[3,70],[3,90],[0,30],[1,40]])for(let k=0;k<20;k++){
 const [b,h]=T.fourchette(vrai,niv,vrai===0?0:1,'cle'+k);assert.ok(b<=vrai&&vrai<=h&&h-b===T.ecart(niv),'la fourchette contient la vraie valeur');}
assert.equal(T.enMots([3,3],'semaine',true),'trois semaines');assert.equal(T.enMots([1,1],'semaine',true),'une semaine');
assert.equal(T.enMots([2,5],'semaine',true),'deux à cinq semaines');assert.equal(T.enMots([0,2],'gars',false),'deux gars au plus');
// Trois rôles x cinq tempéraments : l'ouverture prend la voix du tempérament.
const J=Conv.factory(Conv.DATA);
for(const [sid,su] of SUJETS)for(const t of TEMPS){
 const vars={estimation:'trois semaines',joueur:'Untel',conseil:'la cohésion'};
 const dit=J.choisir(D.moments[su.ouverture].dit,su.ouverture,t,'neutre',vars,[],'k');
 assert.equal(D.moments[su.ouverture].dit[dit.i].car,t,sid+' : voix '+t);assert.ok(!/[0-9{}]/.test(dit.t),sid+' : texte rempli sans chiffre');
}

assert.equal(T.enMots([0,0],'gars',false),'un ou deux gars au plus');assert.equal(T.enMots([1,1],'gars',false),'un ou deux gars au plus');
assert.equal(T.enMots([1,3],'gars',false),'un à trois gars');

// --- Conseil nommé avant la pilule : trois rôles x cinq tempéraments (état minimal, leviers existants simulés) ------------
{
 const leviers={CDStaffMeetingV65:{available:()=>true},CDStaffAdvisorV66:{diagnostic:()=>({tired:2,recommended:'cohesion'})},
  CDTrainingPlansV67:{allowed:()=>true},CDMedicalV68:{canManage:()=>true}};
 Object.assign(globalThis,leviers);
 const staff=[];
 for(const role of ['assistant','medical','fitness'])for(const t of TEMPS){let i=0;while(T.temperament(role+'-'+i)!==t)i++;staff.push({id:role+'-'+i,role,roleLabel:role,level:60,clubId:0,name:'Membre '+role,sourceStaffId:null});}
 globalThis.S={season:1,club:0,round:3,economy:{week:3},careerVariation:{seed:7},lineup:[],
  clubs:[{players:[{id:'p1',name:'Untel',injury:5,condition:70,age:25},{id:'p2',name:'Autre',injury:0,condition:60,age:21}]}],staffCareer:{version:1,people:[staff]}};
 const ctxPur={season:1,week:3,club:0},LABELS={staff_meeting:'Réunion : la cohésion'};
 for(const p of staff){
  delete globalThis.S.conversationsStaff;
  const su=T.sujetDe(p,globalThis.S);assert.ok(['groupe','medical','forme'].includes(su),p.id+' : sujet');
  T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:p.id,sujet:su});
  const c=T.project().courante,pill=c.phrases.find(x=>x.conseil);
  assert.ok(pill,p.id+' ('+T.temperament(p.id)+') : pilule conseil proposée');
  const [genre,mots]=pill.texte.split('.')[0].split(' : ');
  assert.ok(['Réunion','Plan','Protocole'].includes(genre)&&mots,p.id+' : la pilule nomme la décision ('+pill.texte+')');
  assert.ok(c.fil.filter(m=>m.qui==='lui').some(m=>m.texte.includes(mots)),p.id+' ('+T.temperament(p.id)+') : conseil dit dans le fil avant la pilule');
  assert.ok(!/[0-9]/.test(JSON.stringify(c.fil)+pill.texte),p.id+' : aucun chiffre');
 }
 // Sans conseil possible (réunion faite, séance réglée, pas de blessé à soigner) : jamais de pilule.
 Object.assign(globalThis,{CDStaffMeetingV65:{available:()=>false},CDTrainingPlansV67:{allowed:()=>false},CDMedicalV68:{canManage:()=>false}});
 for(const p of staff){delete globalThis.S.conversationsStaff;T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:p.id,sujet:T.sujetDe(p,globalThis.S)});
  assert.ok(!T.project().courante.phrases.some(x=>x.conseil),p.id+' : pas de pilule sans conseil dit');}
 // Commotion seule : le médecin en parle (pas d'« infirmerie vide »), sans conseil.
 globalThis.S.clubs[0].players[0].commotion={protocole:{date:'x'}};Object.assign(globalThis,leviers);
 assert.equal(T.sujetDe(staff.find(p=>p.role==='medical'),globalThis.S),'medical');
 const m0=staff.find(p=>p.role==='medical');delete globalThis.S.conversationsStaff;T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:m0.id,sujet:'medical'});
 assert.ok(!T.project().courante.phrases.some(x=>x.conseil),'commotion : décision médicale, aucun conseil');
 assert.match(T.project().courante.fil[0].texte,/commotion/i,'commotion : il la nomme');
 // Sans conseil : jamais la pilule « trancher » (elle n'aurait rien à appliquer), et jamais deux fois la même chose.
 for(const p of staff){delete globalThis.S.conversationsStaff;const su=T.sujetDe(p,globalThis.S);
  if(p.role!=='medical')Object.assign(globalThis,{CDStaffMeetingV65:{available:()=>false},CDTrainingPlansV67:{allowed:()=>false}});
  T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:p.id,sujet:su});let c=T.project().courante;const dites=[];
  while(!c.fini){assert.ok(!c.phrases.some(x=>x.impose),p.id+' : rien à trancher sans conseil');
   const ph=c.phrases[0];assert.ok(!dites.includes(ph.id),p.id+' : phrase déjà dite reproposée');dites.push(ph.id);
   T.execute('conversation_staff_dire',{context:ctxPur,id:c.id,phrase:ph.id});c=T.project().courante;}
  const lui=c.fil.filter(m=>m.qui==='lui').map(m=>m.texte);assert.equal(new Set(lui).size,lui.length,p.id+' : réplique répétée '+lui.join(' / '));}
 // Réception : un membre sans sujet propre (entraîneur, recruteur) ouvre bien son entretien.
 for(const [role,su,attendu] of [['coach','groupe',/groupe|dirigeants|moral|cram|tir|jambes|fatigu/i],['scout','accueil',/recrutement|terrains/],['analyst','accueil',/vidéo|image/]]){delete globalThis.S.conversationsStaff;
  const p={id:'sans-'+role,role,roleLabel:role,level:60,clubId:0,name:'Membre'};staff.push(p);
  globalThis.S.sceneInvitations={invitations:[{id:'inv',kind:'private_staff',status:'pending',participantId:p.id,topic:'staff_alignment'}]};
  assert.equal(T.sujetInvitation(p,globalThis.S),su);
  T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:p.id,sujet:su,invitation:'inv'});
  assert.match(T.project().courante.fil[0].texte,attendu,role+' : son domaine');
  if(su==='accueil')assert.ok(!T.project().courante.phrases.some(x=>x.conseil||x.impose),role+' : aucune décision');
  assert.match(T.project().courante.fil[0].texte,/^Bienvenue/,role+' : accueil');
  assert.ok((T.project().courante.fil[0].texte.match(/boss/g)||[]).length<=1,role+' : un seul « boss » à l’ouverture');
  delete globalThis.S.conversationsStaff;assert.throws(()=>T.execute('conversation_staff_ouvrir',{context:ctxPur,staffId:p.id,sujet:su}),/staff/,role+' : pas hors invitation');}
 assert.equal(T.enMots([21,23],'gars',false),'plus de vingt gars');assert.equal(T.enMots([18,21],'gars',false),'une bonne vingtaine de gars');
 for(const k of [...Object.keys(leviers),'S'])delete globalThis[k];
}

// --- Carrière Monde -----------------------------------------------------------------------------------------------
const dossiers=[];
function carriere(options={}){
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conv4-staff-test-'));dossiers.push(root);
 let seq=0;const b=createBridge({testVm:true,dataDir:root,seed:371,now:1700000000000,...options});
 const brut=(c,p={})=>b.handle({id:++seq,command:c,payload:p});
 const go=(c,p={})=>{const r=brut(c,p);assert.equal(r.ok,true,c+' : '+r.error);return r.model;};
 const forcer=js=>{const v=b.vm.run(js);b.vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');return v;};
 return {b,root,brut,go,forcer};
}
const etat=b=>JSON.parse(b.vm.run('JSON.stringify(S)'));
const sans=x=>{const y={...x};delete y.conversationsStaff;return y;};
// Un blessé (hors commotion) pour le médecin : forcé puis sauvegardé.
const BLESSE=`(()=>{const p=S.clubs[S.club].players.find(p=>!(p.injury>0)&&!p.commotion);p.injury=5;p.injuryType='ischios';return p.id;})()`;

const j=carriere({journal:true,deferredCommits:true,savePolicy:'mois'});
let m=settleClubMeetings(j.go('new_career',{mode:'world-champ',club:29}),j.go);
const blesse=j.forcer(BLESSE);
m=settleClubMeetings(j.go('save'),j.go);m=settleClubMeetings(j.go('snapshot'),j.go);
assert.equal(j.b.vm.run('S.conversationsStaff===undefined'),true,'aucune clé tant qu’on n’ouvre rien');
const cs=()=>m.clubLife.conversationsStaff,ctx=()=>cs().context;
const roles=new Set(cs().discussions.map(x=>x.role));
assert.deepEqual([...roles].sort(),['adjoint','medical','preparateur'],'adjoint, médecin et préparateur proposés');
const par=r=>cs().discussions.find(x=>x.role===r);
assert.equal(par('medical').sujet,'medical');assert.equal(par('adjoint').sujet,'groupe');assert.equal(par('preparateur').sujet,'forme');
// Refus sans rien écrire.
const autre=j.b.vm.run('S.staffCareer.people.flat().find(p=>p.clubId!==null&&p.clubId!==S.club&&p.role==="medical").id');
for(const charge of [{staffId:'personne',sujet:'medical'},{staffId:autre,sujet:'medical'},{staffId:par('adjoint').staffId,sujet:'medical'},
 {staffId:par('medical').staffId,sujet:'medical_calme'},{staffId:par('adjoint').staffId,sujet:'groupe',invitation:'scene:x'}])
 assert.equal(j.brut('conversation_staff_ouvrir',{context:ctx(),...charge}).ok,false,JSON.stringify(charge)+' refusé');
assert.equal(j.brut('conversation_staff_ouvrir',{context:{...ctx(),week:ctx().week+1},staffId:par('adjoint').staffId,sujet:'groupe'}).ok,false,'contexte périmé');
assert.equal(j.b.vm.run('S.conversationsStaff===undefined'),true,'un refus ne crée rien');

// Médecin : ouverture, estimation en mots, conseil suivi = medical_protocol.
const med=par('medical');
m=settleClubMeetings(j.go('conversation_staff_ouvrir',{context:ctx(),staffId:med.staffId,sujet:'medical'}),j.go);// le point médical du blessé forcé se règle d'abord
let c=cs().courante;
assert.equal(c.staffId,med.staffId);assert.equal(c.role,'medical');assert.equal(c.titre,'Point médical');assert.equal(c.temperament,'','tempérament inconnu');
assert.ok(!/[0-9]/.test(JSON.stringify({fil:c.fil,phrases:c.phrases})),'aucun chiffre dans le panneau');
assert.ok(c.phrases.length>=2&&c.phrases.length<=4);
const conseil=c.phrases.find(p=>p.conseil);assert.ok(conseil,'conseil proposé dès l’ouverture');
assert.ok(!cs().discussions.some(x=>x.staffId===med.staffId),'plus proposé cette semaine');
// Une relance d'abord (le fil avance), puis on suit le conseil.
m=j.go('conversation_staff_dire',{context:ctx(),id:c.id,phrase:c.phrases.find(p=>!D.phrases[p.id].fin).id});c=cs().courante;
assert.equal(c.echange,1);assert.equal(c.fil.length,3);
const suivre=c.phrases.find(p=>p.conseil);assert.ok(suivre,'conseil encore proposé');
// Reprise du journal en pleine conversation (deux fois), avant de suivre le conseil.
function reprendre(){
 const copie=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conv4-staff-test-'));dossiers.push(copie);
 fs.cpSync(path.join(j.root,'PrototypeGodot'),path.join(copie,'PrototypeGodot'),{recursive:true,filter:f=>path.basename(f)!=='profil.lock'});
 let n=0;const b2=createBridge({testVm:true,dataDir:copie,seed:371,now:1700000000000,journal:true,deferredCommits:true,savePolicy:'mois'});
 const go2=(cmd,p={})=>{const r=b2.handle({id:++n,command:cmd,payload:p});assert.equal(r.ok,true,cmd+' : '+r.error);return r.model;};
 return {b2,go2,m2:go2('snapshot')};
}
const r1=reprendre(),r2=reprendre();
assert.deepEqual(etat(r1.b2),etat(j.b),'reprise identique');assert.deepEqual(etat(r2.b2),etat(r1.b2),'deux reprises identiques');
assert.deepEqual(r1.m2.clubLife.conversationsStaff.courante,c,'conversation reprise au même échange');
// Même phrase après reprise : même réponse, même effet.
const avantSuivi=etat(j.b);
m=j.go('conversation_staff_dire',{context:ctx(),id:c.id,phrase:suivre.id});
const m2=r1.go2('conversation_staff_dire',{context:ctx(),id:c.id,phrase:suivre.id});
assert.deepEqual(m2.clubLife.conversationsStaff.courante,cs().courante,'même suite après reprise');
assert.deepEqual(etat(r1.b2),etat(j.b));
r1.go2('shutdown');
c=cs().courante;assert.equal(c.fini,true);assert.equal(c.suivi,true);assert.match(c.bilan.attitude,/^(▲▲|▲|=|▼|▼▼)$/);
const proto=JSON.parse(j.b.vm.run(`JSON.stringify(S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(blesse)}).medicalV68)`));
assert.equal(proto.protocol,'prudent','absence longue : rééducation prudente appliquée');
// « Suivre son conseil » = la commande existante seule (r2, resté avant le conseil) : même état hors S.conversationsStaff.
assert.deepEqual(sans(etat(r2.b2)),sans(avantSuivi));
r2.go2('medical_protocol',{context:m.clubLife.clubSupport.context,id:blesse,protocol:'prudent'});
assert.deepEqual(sans(etat(r2.b2)),sans(etat(j.b)),'conseil suivi = medical_protocol');
r2.go2('shutdown');
assert.equal(j.brut('conversation_staff_ouvrir',{context:ctx(),staffId:med.staffId,sujet:'medical'}).ok,false,'une discussion par semaine');
assert.equal(j.brut('conversation_staff_dire',{context:ctx(),id:c.id,phrase:suivre.id}).ok,false,'conversation finie');

// Adjoint et préparateur : jusqu'au bout sans suivre le conseil, puis l'adjoint suit le sien (staff_meeting).
function jouer(role,suivreConseil){
 const d=par(role);m=j.go('conversation_staff_ouvrir',{context:ctx(),staffId:d.staffId,sujet:d.sujet});let cc=cs().courante;
 assert.ok(/\S/.test(cc.fil[0].texte)&&!/[0-9{}]/.test(cc.fil[0].texte),role+' : estimation en mots');
 while(!cc.fini){
  assert.ok(!/[0-9]/.test(cc.phrases.map(p=>p.texte).join(' ')),role+' : aucun chiffre');
  const ph=suivreConseil?cc.phrases.find(p=>p.conseil)||cc.phrases[0]:cc.phrases.find(p=>!D.phrases[p.id].fin)||cc.phrases.find(p=>!p.conseil&&!p.impose)||cc.phrases[0];
  m=j.go('conversation_staff_dire',{context:ctx(),id:cc.id,phrase:ph.id});cc=cs().courante;}
 assert.ok(['conclue','close','rupture','limite'].includes(cc.issue),role+' : '+cc.issue);assert.ok(cc.echange>=1&&cc.echange<=4);
 return cc;
}
const avantReunion=j.b.vm.run('JSON.stringify(S.nativeSupport||null)');
const adj=jouer('adjoint',true);
assert.equal(adj.suivi,true);assert.notEqual(j.b.vm.run('JSON.stringify(S.nativeSupport||null)'),avantReunion,'réunion de staff tenue');
assert.ok(JSON.parse(j.b.vm.run('JSON.stringify(S.nativeSupport.meeting.plan)')),'plan de réunion enregistré');
const prep=jouer('preparateur',false);assert.equal(prep.suivi,false);
// Semaine suivante : de nouveau possible ; le tempérament est découvert après deux discussions.
j.forcer('S.economy.week+=1');m=settleClubMeetings(j.go('snapshot'),j.go);
const med2=cs().discussions.find(x=>x.staffId===med.staffId);assert.ok(med2,'semaine suivante : de nouveau possible');
m=j.go('conversation_staff_ouvrir',{context:ctx(),staffId:med.staffId,sujet:med2.sujet});c=cs().courante;
while(!c.fini){m=j.go('conversation_staff_dire',{context:ctx(),id:c.id,phrase:c.phrases.find(p=>!p.conseil&&!p.impose&&D.phrases[p.id].fin)?.id||c.phrases.find(p=>!p.conseil&&!p.impose).id});c=cs().courante;}
assert.ok(['Franc','Prudent','Pédagogue','Râleur','Enthousiaste'].includes(c.temperament),'tempérament découvert');
assert.equal(c.temperament.normalize('NFD').replace(/[̀-ͯ]/g,''),T.temperament(med.staffId),'tempérament tiré de l’identifiant');
const texte=j.go('export').meta.exportText;assert.match(texte,/"conversationsStaff"/);
j.go('shutdown');

// --- Partie sans le domaine : identique (mêmes commandes, projections lues ou non) -----------------------------------------
const x1=carriere(),x2=carriere();
const m1=settleClubMeetings(x1.go('new_career',{mode:'world-champ',club:29}),x1.go);settleClubMeetings(x2.go('new_career',{mode:'world-champ',club:29}),x2.go);
assert.ok(m1.clubLife.conversationsStaff.discussions.length>0);
for(const x of [x1,x2])x.go('snapshot');
assert.deepEqual(etat(x1.b),etat(x2.b));assert.equal(x1.b.vm.run('S.conversationsStaff===undefined'),true);
// Ancien état sans carrière du staff : pas de projection, aucune erreur.
x1.forcer('S.__staff=S.staffCareer;delete S.staffCareer');assert.equal(x1.go('snapshot').clubLife.conversationsStaff,null);
x1.go('shutdown');x2.go('shutdown');

// --- Réception : l'entretien staff ouvert par le panneau garde son reçu habituel ------------------------------------------
const r=carriere();
m=settleClubMeetings(r.go('new_career',{mode:'world-champ',club:29}),r.go);
const inv=m.clubLife.sceneInvitations.invitations.find(e=>e.kind==='private_staff'&&e.status==='pending');
const cible=inv&&m.clubLife.conversationsStaff.discussions.find(x=>x.staffId===inv.participantId||x.sourceId===inv.participantId);
if(cible){
 const rctx=m.clubLife.conversationsStaff.context;
 m=r.go('conversation_staff_ouvrir',{context:rctx,staffId:cible.staffId,sujet:cible.sujet,invitation:inv.id});c=m.clubLife.conversationsStaff.courante;
 assert.equal(c.invitation,inv.id);
 while(!c.fini){m=r.go('conversation_staff_dire',{context:rctx,id:c.id,phrase:c.phrases.find(p=>!p.conseil&&!p.impose&&D.phrases[p.id].fin)?.id||c.phrases.find(p=>!p.conseil&&!p.impose).id});c=m.clubLife.conversationsStaff.courante;}
 const e=JSON.parse(r.b.vm.run(`JSON.stringify(S.sceneInvitations.invitations.find(e=>e.id===${JSON.stringify(inv.id)}))`));
 assert.equal(e.status,'completed');assert.equal(e.decision.effect,'staff_receipt','reçu habituel écrit');
 assert.equal(r.b.vm.run('S.sceneInvitations.activeId'),null);
}else console.log('Réception : invitation staff sans membre adjoint/médecin/préparateur dans cette carrière (repli ancien écran).');
r.go('shutdown');

for(const d of dossiers)fs.rmSync(d,{recursive:true,force:true});
console.log('Conversations du staff : banque, tempéraments, estimation, une par semaine, conseil = commande existante, journal repris : OK');
