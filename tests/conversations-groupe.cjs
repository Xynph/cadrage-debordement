'use strict';
// Réunion du groupe dans le panneau de conversation (lot 6, 07/12/2026) : le capitaine répond au nom du groupe, une voix
// discordante parle si un joueur est mécontent, au plus 2 échanges. Banque valide (aucun chiffre, tutoiement, trois décisions
// par série), décision = l'ancien choix au bit près (même état que scene_invitation_open/reply/close), la voix discordante ne
// fait jamais perdre, repli sur l'ancien écran (pas de capitaine, réunion de la semaine déjà tenue, ancien écran ouvert,
// ancienne partie), refus sans rien écrire, journal repris deux fois à l'identique, partie sans réunion identique.
// Reste B : « Discuter » avec un joueur dont un courrier attend : une commande SANS champ `courrier` (anciens journaux)
// garde l'ancien comportement (courrier en attente) ; avec le champ (envoyé par la nouvelle interface), le courrier est répondu.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const G=require('../native/engine/conversations-groupe.cjs'),D=G.DATA;

// --- Banque -------------------------------------------------------------------------------------------------------------
assert.deepEqual(G.verifierBanque(),[],'banque du groupe valide');
const repliques=Object.values(D.moments).reduce((n,m)=>n+m.dit.length,0);
assert.ok(repliques>=45&&repliques<=80,'environ cinquante répliques ('+repliques+')');
const tout=JSON.stringify(D);
assert.ok(!/[0-9]/.test(tout.replace(/"version":\s*1/,'')),'aucun chiffre');
assert.ok(!/\b(vous|votre|vos)\b/i.test(tout),'tutoiement');
assert.ok(!/\b(fictif|IA|pack)\b/i.test(tout),'aucune mention hors jeu');
assert.ok(!/\bGabi\b/.test(tout),'Gabi absent (rien à accorder)');
const proposees=new Set(Object.values(D.moments).flatMap(m=>m.choix||[]));
for(const id of Object.keys(D.phrases))assert.ok(proposees.has(id),id+' proposée');
for(const [id,su] of Object.entries(D.sujets))
 assert.deepEqual(D.moments[su.ouverture].choix.map(p=>D.phrases[p].decision).sort(),['apaiser','exiger','rassembler'],id+' : les trois décisions');
// Des voix de caractère dans chaque série (tics : « concrètement », « … », « les gars »).
assert.ok(Object.values(D.moments).some(m=>m.dit.some(x=>x.car==='Exigeant'&&/oncrètement/.test(x.t))));
assert.ok(Object.values(D.moments).some(m=>m.dit.some(x=>x.car==='Discret'&&/…/.test(x.t))));

// La réponse « exigeante » au mécontent suit sa situation : jamais « ta place se gagne » à un titulaire ou à un blessé.
assert.ok(D.moments['grp.voix'].choix.includes('grp.v.exigence'));
assert.ok(D.moments['grp.voix.titulaire'].choix.includes('grp.v.exigence_titulaire'));
assert.ok(D.moments['grp.voix.blesse'].choix.includes('grp.v.exigence_blesse'));

// --- Carrière Monde (une base, reprise par copie du journal) ---------------------------------------------------------------
const dossiers=[];
const OPTIONS={testVm:true,seed:371,now:1700000000000,journal:true,deferredCommits:true,savePolicy:'mois'};
function brancher(root){
 let seq=0;const b=createBridge({...OPTIONS,dataDir:root});
 const brut=(c,p={})=>b.handle({id:++seq,command:c,payload:p});
 const go=(c,p={})=>{const r=brut(c,p);assert.equal(r.ok,true,c+' : '+r.error);return r.model;};
 const forcer=js=>{const v=b.vm.run(js);b.vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');return v;};
 return {b,root,brut,go,forcer};
}
const nouveau=()=>{const root=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conv6-groupe-test-'));dossiers.push(root);return root;};
function copie(x){
 const root=nouveau();
 fs.cpSync(path.join(x.root,'PrototypeGodot'),path.join(root,'PrototypeGodot'),{recursive:true,filter:f=>path.basename(f)!=='profil.lock'});
 const y=brancher(root);y.m=y.go('snapshot');return y;
}
const fermer=x=>{x.go('shutdown');x.b.close?.();};
const etat=b=>JSON.parse(b.vm.run('JSON.stringify(S)'));
const sans=x=>{const y={...x};delete y.conversationsGroupe;return y;};
// Réunion du groupe forcée comme scene-invitations.cjs la crée après une série (même forme, même identifiant, même échéance).
const REUNION=topic=>`(()=>{const st=S.sceneInvitations,w=S.economy.week,id='scene:'+S.season+':'+w+':'+S.club+':'+(++st.serial);
 st.invitations.push({id,kind:'team_meeting',group:'squad',topic:${JSON.stringify(topic)},title:'Réunion du groupe',reason:'Série.',clubId:S.club,
  created:{season:S.season,week:w,club:S.club},expires:{season:S.season,week:w+2,beforeKickoff:true},status:'pending',sourceKey:'test:'+id});
 st.seen.push('test:'+id);return id;})()`;
// Personne de mécontent : pas de voix discordante, et aucune autre invitation ne se déclenche (satisfaction > 40).
const CONTENTS='for(const p of S.clubs[S.club].players)if(p.satisfaction)p.satisfaction.score=Math.max(p.satisfaction.score,62)';
const VOIX=`(()=>{const p=S.clubs[S.club].players.filter(p=>p.satisfaction&&!(p.injury>0)).sort((a,b)=>a.id<b.id?-1:1)[5];p.satisfaction.score=42;return p.id;})()`;

// Deux carrières vivantes seulement (A, O : mémoire), remises au même point par import de la même sauvegarde.
const A=brancher(nouveau());
settleClubMeetings(A.go('new_career',{mode:'world-champ',club:29}),A.go);
A.forcer(CONTENTS);
const REP=A.forcer(REUNION('repartir'));
A.go('save');
let m=settleClubMeetings(A.go('snapshot'),A.go);
assert.equal(A.b.vm.run('S.conversationsGroupe===undefined'),true,'aucune clé tant qu’on n’ouvre rien');
const grp=x=>x.m.clubLife.conversationsGroupe;
assert.deepEqual(m.clubLife.conversationsGroupe.reunions,[{invitation:REP,sujet:'repartir'}],'la réunion se tient dans le panneau');
const T0=A.go('export').meta.exportText;
const O=copie(A);
// Copies de sécurité de l’import : retirées avant chaque import (quota de huit copies).
const remettre=(...xs)=>{for(const x of xs){for(const e of x.go('snapshot').meta.profileSafety?.entries||[])if(e.available&&!e.legacy)x.go('remove_checkpoint',{id:e.id,confirmed:true});x.m=settleClubMeetings(x.go('import',{text:T0}),x.go);x.m=x.go('snapshot');}};

// Ancien écran : la même décision, par les commandes des invitations.
function ancien(x,id,decision){
 x.go('scene_invitation_open',{id});
 const choix=JSON.parse(x.b.vm.run(`JSON.stringify(nativeSystems.domain('sceneInvitations').project().active.options.find(o=>nativeSystems.domain('sceneInvitations').teamChoice(o)===${JSON.stringify(decision)}).id)`));
 x.go('scene_invitation_reply',{id,choiceId:choix});x.go('scene_invitation_close',{id});
}
// Réunion dans le panneau : la décision, puis (s'il y a lieu) la phrase `suite` du 2e échange.
function panneau(x,id,decision,suite=0){
 const ctx=grp(x).context;x.m=x.go('conversation_groupe_ouvrir',{context:ctx,invitation:id});let c=grp(x).courante;
 assert.equal(c.echange,0);assert.equal(c.fini,false);assert.ok(c.nom,'le capitaine parle');assert.equal(c.fil.length,1);
 assert.ok(!/[0-9]/.test([...c.fil,...c.phrases].map(x=>x.texte+(x.geste||'')).join(' ')),'aucun chiffre');
 assert.deepEqual(c.phrases.map(p=>p.decision).sort(),['Apaiser','Exiger','Rassembler'],'la pilule nomme la décision');
 x.m=x.go('conversation_groupe_dire',{context:ctx,id:c.id,phrase:c.phrases.find(p=>p.decision.toLowerCase()===decision).id});c=grp(x).courante;
 assert.equal(c.echange,1);
 if(!c.fini){assert.equal(c.phrases.length,3);x.m=x.go('conversation_groupe_dire',{context:ctx,id:c.id,phrase:c.phrases[suite].id});c=grp(x).courante;}
 assert.equal(c.fini,true,'au plus deux échanges');assert.ok(c.echange<=2);
 assert.equal(c.phrases.length,0);
 return c;
}

// --- La décision = l'ancien choix, au bit près (sans voix discordante) ------------------------------------------------------
for(const decision of ['rassembler','exiger','apaiser']){
 remettre(A,O);
 assert.deepEqual(etat(A.b),etat(O.b),'même point de départ');
 const c=panneau(A,REP,decision,1);ancien(O,REP,decision);
 assert.equal(c.voixId,'','personne de mécontent : pas de voix');
 assert.deepEqual(sans(etat(A.b)),sans(etat(O.b)),decision+' : même état que l’ancien choix');
 const inv=etat(A.b).sceneInvitations.invitations.find(e=>e.id===REP);
 assert.equal(inv.status,'completed');assert.equal(inv.decision.effect,'team_talk','reçu habituel');
 assert.ok(etat(A.b).sceneInvitations.lastTeamDecision,'réunion comptée');
 assert.match(c.bilan.moral,/^(▲▲|▲|=|▼|▼▼)$/);assert.match(c.bilan.cohesion,/^▲/);
 assert.equal(c.bilan.moral[0],decision==='exiger'?'▼':'▲','tendance du moral = effet réel');
 if(decision==='exiger')assert.ok(c.attitude<=c.attitudeAvant&&c.attitude<5,'exiger : le capitaine ne monte pas et n’est pas enthousiaste');
 assert.equal(c.decision,decision[0].toUpperCase()+decision.slice(1));
 // Plus de réunion à tenir ; une seconde fois refusée.
 assert.deepEqual(grp(A).reunions,[]);
 assert.equal(A.brut('conversation_groupe_ouvrir',{context:grp(A).context,invitation:REP}).ok,false);
}

// --- Voix discordante : elle parle, au plus deux échanges, jamais de perte ---------------------------------------------------
{
 remettre(A,O);const V=A.forcer(VOIX);O.forcer(VOIX);A.m=A.go('snapshot');O.m=O.go('snapshot');
 const satisfaction=id=>A.b.vm.run(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)}).satisfaction.score`);
 const avant=satisfaction(V);
 const c=panneau(A,REP,'apaiser',0);ancien(O,REP,'apaiser');
 assert.equal(c.voixId,V,'le mécontent prend la parole');assert.ok(c.voixNom);
 const lui=c.fil.filter(f=>f.qui==='lui');
 assert.ok(lui.some(f=>f.playerId===V)&&lui.some(f=>f.playerId===c.playerId),'capitaine et voix discordante dans le fil');
 assert.equal(c.fil.filter(f=>f.qui==='toi').length,2,'deux échanges');
 assert.ok(satisfaction(V)>=avant,'jamais de perte pour la voix');
 assert.ok(['▲▲','▲','='].includes(c.bilan.voix));
 const ex=etat(A.b),eo=etat(O.b);ex.clubs[ex.club].players.find(p=>p.id===V).satisfaction.score=avant;
 assert.deepEqual(sans(ex),sans(eo),'hors la voix discordante, même état que l’ancien choix');
 // Mécontent blessé : il parle de sa blessure, et la réponse exigeante aussi.
 remettre(A);const B=A.forcer(VOIX);A.forcer(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(B)}).injury=4`);A.m=settleClubMeetings(A.go('snapshot'),A.go);A.m=A.go('snapshot');
 const ctx=grp(A).context;A.m=settleClubMeetings(A.go('conversation_groupe_ouvrir',{context:ctx,invitation:REP}),A.go);A.m=A.go('snapshot');
 A.m=A.go('conversation_groupe_dire',{context:ctx,id:grp(A).courante.id,phrase:grp(A).courante.phrases[0].id});
 assert.ok(grp(A).courante.phrases.some(p=>p.id==='grp.v.exigence_blesse'),'blessé : réponse adaptée');
 assert.ok(!grp(A).courante.phrases.some(p=>p.id==='grp.v.exigence'));
}

// --- Refus sans rien écrire, journal repris deux fois à l'identique -----------------------------------------------------------
{
 remettre(A);const x=A,ctx=grp(x).context,avant=x.b.vm.run('JSON.stringify(S)');
 const staffInv=etat(x.b).sceneInvitations.invitations.find(e=>e.kind==='private_staff'&&e.status==='pending');
 for(const [quoi,cmd,p] of [['invitation absente','conversation_groupe_ouvrir',{context:ctx,invitation:'scene:x'}],
  ['invitation d’un entretien','conversation_groupe_ouvrir',{context:ctx,invitation:staffInv?.id||'scene:y'}],
  ['contexte périmé','conversation_groupe_ouvrir',{context:{...ctx,week:ctx.week+1},invitation:REP}],
  ['champ inconnu','conversation_groupe_ouvrir',{context:ctx,invitation:REP,sujet:'repartir'}],
  ['rien en cours','conversation_groupe_dire',{context:ctx,id:'x',phrase:'grp.d.repartir.exiger'}]])
  assert.equal(x.brut(cmd,p).ok,false,quoi);
 assert.equal(x.b.vm.run('JSON.stringify(S)'),avant,'un refus n’écrit rien');
 assert.equal(x.b.vm.run('S.conversationsGroupe===undefined'),true);
 x.m=x.go('conversation_groupe_ouvrir',{context:ctx,invitation:REP});const c=grp(x).courante;
 assert.equal(x.brut('conversation_groupe_dire',{context:ctx,id:c.id,phrase:'grp.v.ecoute'}).ok,false,'phrase non proposée');
 assert.equal(x.brut('conversation_groupe_ouvrir',{context:ctx,invitation:REP}).ok,false,'déjà ouverte');
 x.go('save');
 const r1=copie(x),r2=copie(x);
 assert.deepEqual(etat(r1.b),etat(x.b),'reprise identique');assert.deepEqual(etat(r2.b),etat(r1.b),'deux reprises identiques');
 assert.deepEqual(grp(r1).courante,c,'réunion reprise au même point');
 fermer(r2);
 const ph=c.phrases.find(p=>p.decision==='Exiger').id;
 x.m=x.go('conversation_groupe_dire',{context:ctx,id:c.id,phrase:ph});r1.m=r1.go('conversation_groupe_dire',{context:ctx,id:c.id,phrase:ph});
 assert.deepEqual(grp(r1).courante,grp(x).courante,'même suite après reprise');assert.deepEqual(etat(r1.b),etat(x.b));
 fermer(r1);
 const lu=x.b.vm.run('JSON.stringify(S)');x.go('snapshot');x.go('snapshot');assert.equal(x.b.vm.run('JSON.stringify(S)'),lu,'les lectures n’écrivent rien');
}

// --- Repli sur l'ancien écran ----------------------------------------------------------------------------------------------
{
 const cas=[['pas de capitaine disponible','for(const p of S.clubs[S.club].players)if(p.satisfaction)p.satisfaction.score=50'],
  ['réunion de la semaine déjà tenue','S.v39.lastTalk=v39Week()']];
 for(const [quoi,js] of cas){
  remettre(A);A.forcer(js);A.m=A.go('snapshot');
  assert.deepEqual(grp(A).reunions,[],quoi+' : ancien écran');
  assert.equal(A.brut('conversation_groupe_ouvrir',{context:grp(A).context,invitation:REP}).ok,false,quoi+' : refusé');
 }
 remettre(A);A.go('scene_invitation_open',{id:REP});A.m=A.go('snapshot');
 assert.deepEqual(grp(A).reunions,[],'ouverte à l’ancien écran : elle y reste');
 A.go('scene_invitation_close',{id:REP});A.m=A.go('snapshot');assert.equal(grp(A).reunions.length,1,'refermée sans réponse : de nouveau proposée');
 A.forcer('delete S.satisfactionVersion');A.m=A.go('snapshot');assert.equal(A.m.clubLife.conversationsGroupe,null,'ancienne partie : pas de panneau');
 A.forcer('S.satisfactionVersion=1');
}

// --- Partie sans réunion jouée : identique (projections lues ou non) ------------------------------------------------------------
{
 remettre(A,O);
 for(let i=0;i<3;i++)A.go('snapshot');
 assert.deepEqual(etat(A.b),etat(O.b));assert.equal(A.b.vm.run('S.conversationsGroupe===undefined'),true);
}

// --- Reste B : « Discuter » avec un joueur dont un courrier attend -----------------------------------------------------------
{
 remettre(A,O);
 const COURRIER=`JSON.stringify((()=>{const p=S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction).sort((a,b)=>a.id<b.id?-1:1)[2];p.satisfaction.score=70;
  if(!S.clubMail)nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));const st=S.clubMail,id='mail-'+(++st.seq);
  st.mails.push({id,type:'temps_de_jeu',date:st.last,f:0,vars:{joueur:p.name,poste:p.pos,age:p.age,note:p.rating,minutes:0,minutes_s:'s'},player:p.id,status:'nouveau',choice:null});return [p.id,id];})())`;
 const [P,M]=JSON.parse(A.forcer(COURRIER));assert.deepEqual(JSON.parse(O.forcer(COURRIER)),[P,M]);
 const jouer=(y,courrier)=>{y.m=y.go('snapshot');const ctx=y.m.clubLife.relationships.context,cv=()=>y.m.clubLife.conversations;
  assert.ok(cv().courriers.some(k=>k.mailId===M),'courrier recevable');
  const su=courrier?cv().courriers.find(k=>k.mailId===M).sujet:cv().discussions.find(k=>k.playerId===P).sujet;
  y.m=y.go('conversation_ouvrir',{context:ctx,playerId:P,sujet:su,...(courrier?{courrier:M}:{})});let c=cv().courante;
  while(!c.fini){y.m=y.go('conversation_dire',{context:ctx,id:c.id,phrase:(c.phrases.find(p=>p.nature==='conclure')||c.phrases[0]).id});c=cv().courante;}
  return JSON.parse(y.b.vm.run(`JSON.stringify(S.clubMail.mails.find(x=>x.id===${JSON.stringify(M)}))`));};
 // Ancien journal : conversation_ouvrir SANS courrier (« Discuter ») -> le courrier reste en attente, comme avant le lot 6.
 const sansChamp=jouer(A,false);
 assert.equal(sansChamp.status,'nouveau','sans le champ : ancien comportement, le courrier attend');assert.equal(sansChamp.choice,null);
 // Nouvelle interface (« Discuter » envoie le courrier qui attend) : il est répondu à la fin, une seule fois.
 const avecChamp=jouer(O,true);
 assert.notEqual(avecChamp.status,'nouveau','avec le champ : courrier répondu');assert.ok(avecChamp.choice);
 assert.equal(O.brut('club_mail_reply',{id:M,choice:'entretien'}).ok,false,'pas de double réponse');
}

fermer(A);fermer(O);
for(const d of dossiers)fs.rmSync(d,{recursive:true,force:true});
console.log('Réunion du groupe : banque, capitaine et voix discordante, décision = ancien choix, repli, refus, journal repris ; Discuter et courrier : OK');
