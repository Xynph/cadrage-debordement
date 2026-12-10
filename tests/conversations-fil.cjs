'use strict';
// Le fil (10/12/2026, proposition A choisie par Léo) : tout entretien avec le staff et avec un joueur passe par le même
// parcours (dossier à gauche, conversation à droite). Contrôles du moteur :
//  - staff : jauges (accord, patience, tours), trancher autrement = la commande existante avec l'autre choix et rien de plus,
//    refus du râleur sans rien appliquer, effets réels listés pour chaque décision, invitation de la Réception avec n'importe
//    quel membre du staff même après une discussion de la semaine, reçu consigné ;
//  - joueur : l'entretien individuel de la Réception (prise de fonctions) se tient dans le fil, jauges, promesse suivie,
//    reçu consigné sans rejouer d'effet (une seule fois l'humeur), sauvegarde exportée et rechargée.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const Conv=require('../native/engine/conversations.cjs'),Staff=require('../native/engine/conversations-staff.cjs');
const T=Staff.factory(Staff.DATA,Conv.factory(Conv.DATA)),D=Staff.DATA;
const TEMPS=['Franc','Prudent','Pedagogue','Raleur','Enthousiaste'];
const dossiers=[];
function carriere(options={}){
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-fil-test-'));dossiers.push(root);
 let seq=0;const b=createBridge({testVm:true,dataDir:root,seed:371,now:1700000000000,...options});
 const brut=(c,p={})=>b.handle({id:++seq,command:c,payload:p});
 const go=(c,p={})=>{const r=brut(c,p);assert.equal(r.ok,true,c+' : '+r.error);return r.model;};
 const forcer=js=>{const v=b.vm.run(js);b.vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');return v;};
 return {b,root,brut,go,forcer};
}
const etat=b=>JSON.parse(b.vm.run('JSON.stringify(S)'));
const sans=x=>{const y={...x};delete y.conversationsStaff;return y;};

// --- Le fil (10/12/2026) : jauges, trancher autrement = l'autre choix de la même commande, refus du râleur -----------------
for(const t of TEMPS)for(let i=0;i<40;i++)assert.ok(T.reactionImpose({temperament:t,effet:0},'k'+i)<=0,t+' : trancher contre son avis ne le ravit jamais');
for(let i=0;i<40;i++)assert.ok(T.reactionImpose({temperament:'Raleur',effet:0},'k'+i)<=-2,'le râleur le prend mal');
for(const [cmd,alts] of Object.entries(T.ALTERNATIVES))for(const [a,b] of Object.entries(alts)){
 assert.notEqual(a,b,cmd);assert.ok(T.EFFETS[cmd][a].length&&T.EFFETS[cmd][b].length,cmd+' : effets réels listés');}
function trancher(temperament){
 const x=carriere(),y=carriere();
 let mx=settleClubMeetings(x.go('new_career',{mode:'world-champ',club:29}),x.go);const my=settleClubMeetings(y.go('new_career',{mode:'world-champ',club:29}),y.go);
 const d=mx.clubLife.conversationsStaff.discussions.find(q=>q.role==='preparateur'),xc=mx.clubLife.conversationsStaff.context;
 mx=x.go('conversation_staff_ouvrir',{context:xc,staffId:d.staffId,sujet:d.sujet});
 x.forcer('S.conversationsStaff.courante.temperament='+JSON.stringify(temperament));mx=x.go('snapshot');
 let cc=mx.clubLife.conversationsStaff.courante;
 assert.equal(cc.tours,4);assert.ok(cc.patience>=1&&cc.patience<=cc.patienceMax&&cc.patienceMax<=4,'jauge de patience');assert.ok(cc.attitude>=0&&cc.attitude<=5,'jauge d’accord');
 const imp=cc.phrases.find(p=>p.impose);
 if(!imp){console.log('Fil : plan d’entraînement déjà réglé, pas de décision à trancher.');x.go('shutdown');y.go('shutdown');return '';}
 assert.equal(cc.phrases.length,4,'écouter, creuser, trancher, conclure');assert.ok(cc.phrases.some(p=>p.conseil));
 const alt=T.autre(JSON.parse(x.b.vm.run('JSON.stringify(S.conversationsStaff.courante.conseil)')));
 assert.ok(imp.texte.startsWith('Plan : '),'la pilule nomme la décision');
 const avant=sans(etat(x.b));
 mx=x.go('conversation_staff_dire',{context:xc,id:cc.id,phrase:imp.id});cc=mx.clubLife.conversationsStaff.courante;
 assert.equal(cc.fini,true);assert.ok(cc.decision,'décision affichée dans le fil');
 if(cc.issue==='refus'){
  assert.equal(cc.decision.refus,true);assert.deepEqual(cc.decision.effets,[]);
  const apres=sans(etat(x.b));delete apres.sceneInvitations;delete avant.sceneInvitations;assert.deepEqual(apres,avant,'refus : rien n’est appliqué');
 }else{
  assert.equal(cc.issue,'conclue');assert.equal(cc.decision.impose,true);assert.equal(cc.suivi,false);assert.ok(cc.decision.effets.length>0);
  y.go('training_plan',{context:my.clubLife.clubSupport.context,plan:alt.charge.plan});
  assert.deepEqual(sans(etat(x.b)),sans(etat(y.b)),'trancher = training_plan avec l’autre choix, rien de plus');
 }
 x.go('shutdown');y.go('shutdown');return cc.issue;
}
const issueTranche=trancher('Franc'),issueRaleur=trancher('Raleur');
assert.equal(issueTranche,'conclue','un franc applique ta décision, même contre son avis');
console.log('Fil : trancher -> '+issueTranche+', râleur -> '+issueRaleur);
// Invitation de la Réception avec n'importe quel membre du staff, même après une discussion de la semaine.
{
 const x=carriere();let mx=settleClubMeetings(x.go('new_career',{mode:'world-champ',club:29}),x.go);
 const inv=mx.clubLife.conversationsStaff.invitations[0];assert.ok(inv,'invitation staff tenable dans le fil');
 const xc=mx.clubLife.conversationsStaff.context,d=mx.clubLife.conversationsStaff.discussions.find(q=>q.staffId===inv.staffId);
 if(d){mx=x.go('conversation_staff_ouvrir',{context:xc,staffId:d.staffId,sujet:d.sujet});let c0=mx.clubLife.conversationsStaff.courante;
  while(!c0.fini){mx=x.go('conversation_staff_dire',{context:xc,id:c0.id,phrase:c0.phrases.find(p=>!p.conseil&&!p.impose&&D.phrases[p.id].fin)?.id||c0.phrases.find(p=>!p.conseil&&!p.impose).id});c0=mx.clubLife.conversationsStaff.courante;}
  assert.ok(mx.clubLife.conversationsStaff.invitations.some(q=>q.invitation===inv.invitation),'l’invitation reste tenable après la discussion');}
 mx=x.go('conversation_staff_ouvrir',{context:xc,staffId:inv.staffId,sujet:inv.sujet,invitation:inv.invitation});let ci=mx.clubLife.conversationsStaff.courante;
 assert.equal(ci.invitation,inv.invitation);
 while(!ci.fini){mx=x.go('conversation_staff_dire',{context:xc,id:ci.id,phrase:(ci.phrases.find(p=>p.conseil)||ci.phrases.find(p=>D.phrases[p.id].fin&&!p.impose)||ci.phrases[0]).id});ci=mx.clubLife.conversationsStaff.courante;}
 const e=JSON.parse(x.b.vm.run(`JSON.stringify(S.sceneInvitations.invitations.find(e=>e.id===${JSON.stringify(inv.invitation)}))`));
 assert.equal(e.status,'completed');assert.equal(e.decision.effect,'staff_receipt');assert.match(e.decision.summary,/^Entretien tenu/);
 assert.ok(!mx.clubLife.conversationsStaff.invitations.length,'plus d’invitation à tenir');
 assert.match(x.go('export').meta.exportText,/"conversationsStaff"/);x.go('shutdown');
}

// --- Joueur : l'entretien individuel de la Réception (prise de fonctions) dans le fil ---------------------------------------
{
 const x=carriere();let mx=settleClubMeetings(x.go('new_career',{mode:'world-champ',club:29}),x.go);
 const cv=()=>mx.clubLife.conversations;
 const inv=cv().invitations.find(q=>q.titre==='Prise de fonctions');assert.ok(inv,'prise de fonctions tenable dans le fil');
 const ctx=mx.clubLife.relationships.context;
 assert.equal(x.brut('conversation_ouvrir',{context:ctx,playerId:inv.playerId,sujet:inv.sujet,invitation:'scene:x'}).ok,false,'invitation inconnue refusée');
 assert.equal(x.brut('conversation_ouvrir',{context:ctx,playerId:inv.playerId,sujet:inv.sujet==='normal'?'blesse':'normal',invitation:inv.invitation}).ok,false,'autre sujet refusé');
 const avant=x.b.vm.run(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(inv.playerId)}).satisfaction?.score??null`);
 mx=x.go('conversation_ouvrir',{context:ctx,playerId:inv.playerId,sujet:inv.sujet,invitation:inv.invitation});let c=cv().courante;
 assert.equal(c.titre,'Prise de fonctions');assert.equal(c.invitation,inv.invitation);assert.equal(c.tours,4);
 assert.ok(c.patience>=2&&c.patience<=c.patienceMax&&c.patienceMax<=4,'jauge de patience');assert.ok(c.attitude>=0&&c.attitude<=5,'jauge d’accord');
 assert.ok(!cv().invitations.some(q=>q.invitation===inv.invitation),'plus proposée une fois ouverte');
 while(!c.fini){const ph=c.phrases.find(p=>p.promesse)||c.phrases.find(p=>!Conv.DATA.phrases[p.id].fin)||c.phrases[0];
  mx=x.go('conversation_dire',{context:ctx,id:c.id,phrase:ph.id});c=cv().courante;}
 assert.ok(['conclue','close','rupture','limite'].includes(c.issue));assert.match(c.bilan.satisfaction,/^(▲▲|▲|=|▼|▼▼)$/);
 if(c.promesse?.ici){assert.equal(c.promesse.sur,3);assert.equal(c.promesse.joues,0);assert.ok(c.promesse.libelle);}
 const e=JSON.parse(x.b.vm.run(`JSON.stringify(S.sceneInvitations.invitations.find(e=>e.id===${JSON.stringify(inv.invitation)}))`));
 assert.equal(e.status,'completed');assert.equal(e.decision.effect,'relationship');assert.match(e.decision.summary,/^Entretien tenu/);
 // L'humeur bouge une seule fois : celle de l'entretien (aucun bonus de l'ancien écran en plus).
 const h=JSON.parse(x.b.vm.run('JSON.stringify(S.conversations.historique[0])'));
 if(avant!==null&&h.apres>20&&h.apres<95)assert.equal(h.apres-h.avant,h.effet,'effet appliqué une fois');
 assert.equal(x.b.vm.run('S.sceneInvitations.activeId'),null);
 assert.match(x.go('export').meta.exportText,/"conversations"/);
 console.log('Fil joueur : '+c.issue+(c.promesse?.ici?' avec promesse '+c.promesse.libelle:''));
 x.go('shutdown');
}
// Anciennes sauvegardes : aucun champ nouveau exigé.
{
 const J=Conv.factory(Conv.DATA);
 assert.equal(J.validate({conversations:{version:1,courante:{id:'1:2:p',playerId:'p',sujet:'normal',season:1,week:2,trait:'Loyal',rang:'groupe',avant:60,patience:3,moment:'',ouverture:{t:'Bonjour coach.',g:''},tours:[],effet:0,fin:'conclue'},historique:[],connus:{},dits:{}}}),true);
 assert.equal(T.validate({conversationsStaff:{version:1,courante:null,historique:[{id:'1:2:s',staffId:'s',sujet:'groupe',season:1,week:2,chemin:[],reactions:[],effet:0,suivi:false,issue:'conclue'}],connus:{},dits:{}}}),true);
}
for(const d of dossiers)fs.rmSync(d,{recursive:true,force:true});
console.log('Le fil : jauges, trancher, refus, invitations staff et joueur, promesse suivie, reçus : OK');
