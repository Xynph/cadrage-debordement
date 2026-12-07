'use strict';
// Vraies conversations avec les joueurs (lot 1, demande de Léo du 05/12/2026) : le joueur répond, le manager re-répond.
// Banque de répliques valide ; aucune clé `conversations` tant qu'on n'en ouvre pas ; une seule discussion par joueur et
// par semaine, toutes commandes confondues (« Discuter » puis conversation, ou l'inverse) ; promesse enregistrée par le
// suivi existant ; rupture quand la patience est épuisée ; plafond de 4 phrases ; rien de chiffré à l'écran ; journal
// mêlé (anciennes commandes, puis conversation interrompue) repris à l'identique, et la même phrase redite après
// reprise donne la même réaction (aucun nouveau tirage).
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const Conv=require('../native/engine/conversations.cjs');
const C=Conv.factory(Conv.DATA);

// --- Banque -------------------------------------------------------------------------------------------------------
assert.deepEqual(Conv.verifierBanque(),[],'banque de répliques valide');
const D=Conv.DATA;
assert.deepEqual(Object.keys(D.sujets).sort(),['banc','blesse','en_forme','mecontent','normal','temps_jeu']);
for(const [id,ph] of Object.entries(D.phrases)){
 assert.ok(!/\d/.test(ph.texte),id+' : aucun chiffre dans une phrase du manager');
 assert.ok(!/\b(fictif|IA)\b/.test(ph.texte),id);
}
// Chaque moment est atteignable depuis l'ouverture de son sujet, chaque phrase est proposée quelque part.
for(const [sid,su] of Object.entries(D.sujets)){
 const vus=new Set([su.ouverture]),file=[su.ouverture];
 while(file.length){const m=D.moments[file.shift()];for(const p of m.choix||[])for(const b of ['bien','neutre','mal']){const n=D.phrases[p].suite?.[b];if(n&&!vus.has(n)){vus.add(n);file.push(n);}}}
 for(const id of Object.keys(D.moments).filter(k=>k.startsWith(su.ouverture.split('.')[0]+'.')))assert.ok(vus.has(id),sid+' : '+id+' atteignable');
}
const proposees=new Set(Object.values(D.moments).flatMap(m=>m.choix||[]));
for(const id of Object.keys(D.phrases))assert.ok(proposees.has(id),id+' proposée');

// --- Règles pures -------------------------------------------------------------------------------------------------
assert.deepEqual([5,3,2,1,0,-1,-2,-3,-5].map(C.degreDe),['tres_bien','tres_bien','bien','bien','neutre','mal','mal','tres_mal','tres_mal']);
assert.equal(C.total([5,5,5,5]),6);assert.equal(C.total([-5,-5,-5]),-6);assert.equal(C.total([2,-3,1]),1);
assert.equal(C.hache('a'),C.hache('a'));assert.notEqual(C.hache('a'),C.hache('b'));

// --- Carrière Monde -----------------------------------------------------------------------------------------------
const dossiers=[];
function carriere(options={}){
 const root=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conversations-test-'));dossiers.push(root);
 let seq=0;const b=createBridge({testVm:true,dataDir:root,seed:371,now:1700000000000,...options});
 const brut=(c,p={})=>b.handle({id:++seq,command:c,payload:p});
 const go=(c,p={})=>{const r=brut(c,p);assert.equal(r.ok,true,c+' : '+r.error);return r.model;};
 // État forcé hors commande : comme pour une carrière remplacée (worker.cjs), toutes les sections sont relues ensuite, sans
 // quoi la vérification de la projection (CD_VERIFIER_PROJECTION=1) prendrait la retouche pour un effet de la lecture.
 const forcer=js=>{const v=b.vm.run(js);b.vm.run('nativeSectionsFresh=false;if(typeof nativeStateVersions!=="undefined")nativeStateVersions.reset();');return v;};
 return {b,root,brut,go,forcer};
}
const j={...carriere({journal:true,deferredCommits:true,savePolicy:'mois'})};
let m=settleClubMeetings(j.go('new_career',{mode:'world-champ',club:29}),j.go);
assert.equal(j.b.vm.run('S.conversations===undefined'),true,'aucune conversation tant qu’on n’en ouvre pas');
assert.equal(m.clubLife.conversations.courante,null);
// Trois joueurs mécontents (satisfaction 38), choisis en bonne santé : A (conversation), B (Discuter puis conversation),
// C (ancienne commande seule). Forcés puis sauvegardés : le journal part de là.
const ids=JSON.parse(j.forcer(`JSON.stringify((()=>{const l=S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction).slice(0,3);
 for(const p of l)p.satisfaction.score=38;return l.map(p=>p.id);})())`));
assert.equal(ids.length,3);const [A,B,Cj]=ids;
j.go('save');
m=j.go('snapshot');
const ctx=()=>m.clubLife.relationships.context,cv=()=>m.clubLife.conversations;
for(const id of ids)assert.ok(cv().sujets.some(x=>x.playerId===id&&x.sujet==='mecontent'),id+' : sujet « mécontent » proposé');
assert.equal(j.b.vm.run('S.conversations===undefined'),true,'la projection ne crée rien');
// Refus sans rien écrire : mauvais sujet, joueur inconnu, contexte périmé.
assert.equal(j.brut('conversation_ouvrir',{context:ctx(),playerId:A,sujet:'temps_jeu'}).ok,false);
assert.equal(j.brut('conversation_ouvrir',{context:ctx(),playerId:'personne',sujet:'mecontent'}).ok,false);
assert.equal(j.brut('conversation_ouvrir',{context:{...ctx(),week:ctx().week+1},playerId:A,sujet:'mecontent'}).ok,false);
assert.equal(j.b.vm.run('S.conversations===undefined'),true,'une ouverture refusée ne crée rien');

// Anciennes commandes d'abord : « Discuter » avec C (un tour) et avec B (un tour).
const discuter=id=>{const p=m.clubLife.relationships.players.find(x=>x.id===id),ph=p.discussion.phrases[0];
 m=j.go('relationship_conversation',{context:ctx(),playerId:id,choice:ph.choice,phrase:ph.id});};
discuter(Cj);discuter(B);
// B a déjà eu sa discussion cette semaine : pas de conversation en plus.
const refusB=j.brut('conversation_ouvrir',{context:ctx(),playerId:B,sujet:'mecontent'});
assert.equal(refusB.ok,false,'« Discuter » puis conversation : refusée');assert.match(refusB.error,/déjà tenue/);

// Conversation avec A : ouverture, puis un échange, puis on « quitte ».
m=j.go('conversation_ouvrir',{context:ctx(),playerId:A,sujet:'mecontent'});
let c=cv().courante;
assert.equal(c.playerId,A);assert.equal(c.fil.length,1);assert.equal(c.fil[0].qui,'lui');assert.equal(c.fini,false);
assert.equal(c.caractere,'','caractère inconnu à la première conversation');
assert.ok(c.phrases.length>=2&&c.phrases.length<=3);
assert.ok(!cv().sujets.some(x=>x.playerId===A),'plus proposé cette semaine');
// L'ancienne commande refuse A pour la semaine (pas de double effet par l'autre porte).
const refusA=j.brut('relationship_conversation',{context:ctx(),playerId:A,choice:'ecouter'});
assert.equal(refusA.ok,false,'conversation puis « Discuter » : refusé');
assert.equal(j.brut('conversation_ouvrir',{context:ctx(),playerId:A,sujet:'mecontent'}).ok,false,'pas deux conversations');
// Rien de chiffré dans la vue.
const texteVue=JSON.stringify({fil:c.fil,phrases:c.phrases.map(p=>p.texte)});
assert.ok(!/[+\-−]\s?\d/.test(texteVue),'aucun effet chiffré');
m=j.go('conversation_dire',{context:ctx(),id:c.id,phrase:c.phrases[0].id});
c=cv().courante;assert.equal(c.echange,1);assert.equal(c.fil.length,3);
assert.ok(c.phrases.some(p=>D.phrases[p.id].fin),'une conclusion est proposée dès le 2e échange');
const suivante=c.phrases[0].id;

// Reprise du journal (arrêt brutal) : copie du profil avant fermeture, puis nouveau pont sur la copie.
const etat=b=>JSON.parse(b.vm.run('JSON.stringify(S)'));
const copie=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conversations-test-'));dossiers.push(copie);
fs.cpSync(path.join(j.root,'PrototypeGodot'),path.join(copie,'PrototypeGodot'),{recursive:true,filter:f=>path.basename(f)!=='profil.lock'});
const lignes=fs.readFileSync(path.join(copie,'PrototypeGodot',require('../native/engine/action-journal.cjs').FILE),'utf8').trim().split('\n').map(l=>JSON.parse(l)).filter(l=>l.c);
assert.deepEqual(lignes.map(l=>l.c),['relationship_conversation','relationship_conversation','conversation_ouvrir','conversation_dire'],'journal mêlé');
let r2seq=0;const b2=createBridge({testVm:true,dataDir:copie,seed:371,now:1700000000000,journal:true,deferredCommits:true,savePolicy:'mois'});
const go2=(cmd,p={})=>{const r=b2.handle({id:++r2seq,command:cmd,payload:p});assert.equal(r.ok,true,cmd+' : '+r.error);return r.model;};
let m2=go2('snapshot');
assert.equal(m2.meta.autosave.notice?.replayed,4,'4 actions reprises');
assert.deepEqual(etat(b2),etat(j.b),'carrière reprise identique (anciennes commandes et conversation)');
assert.equal(b2.vm.seed(),j.b.vm.seed(),'même graine');
assert.deepEqual(m2.clubLife.conversations.courante,cv().courante,'conversation reprise au même échange');
// Même phrase après reprise : même réaction (aucun nouveau tirage), même suite.
m=j.go('conversation_dire',{context:ctx(),id:c.id,phrase:suivante});
m2=go2('conversation_dire',{context:m2.clubLife.relationships.context,id:c.id,phrase:suivante});
assert.deepEqual(m2.clubLife.conversations.courante,cv().courante,'même réaction après reprise');
assert.deepEqual(etat(b2),etat(j.b));
go2('shutdown');

// Fin de la conversation avec A : jusqu'au bout (plafond de 4 phrases du manager).
c=cv().courante;
while(!c.fini){const ph=c.phrases.find(p=>!D.phrases[p.id].fin)||c.phrases[0];m=j.go('conversation_dire',{context:ctx(),id:c.id,phrase:ph.id});c=cv().courante;}
assert.ok(c.echange<=4);assert.ok(['conclue','close','rupture','limite'].includes(c.issue));
assert.match(c.bilan.satisfaction,/^(▲▲|▲|=|▼|▼▼)$/);assert.deepEqual(c.phrases,[]);
assert.equal(j.brut('conversation_dire',{context:ctx(),id:c.id,phrase:suivante}).ok,false,'conversation finie');
const hist=JSON.parse(j.b.vm.run('JSON.stringify(S.conversations.historique)'));
assert.equal(hist.length,1);assert.equal(hist[0].playerId,A);assert.equal(hist[0].chemin.length,c.echange);
// Export puis import : la sauvegarde garde la conversation et reste valide.
const texte=j.go('export').meta.exportText;assert.match(texte,/"conversations"/);
j.go('shutdown');

// --- Rupture, promesse, caractère découvert (carrière sans journal) ------------------------------------------------
const k=carriere();
m=settleClubMeetings(k.go('new_career',{mode:'world-champ',club:29}),k.go);
const [E]=JSON.parse(k.forcer(`JSON.stringify((()=>{const p=S.clubs[S.club].players.find(p=>!(p.injury>0)&&p.satisfaction);
 const base=globalThis.roleContratTempsJeu;globalThis.roleContratTempsJeu=x=>x.id===p.id?{juges:4,moyenne:12,humeur:'mecontent'}:base(x);
 return [p.id];})())`));
m=k.go('snapshot');
const kctx=()=>m.clubLife.relationships.context,kcv=()=>m.clubLife.conversations;
assert.ok(kcv().sujets.some(x=>x.playerId===E&&x.sujet==='temps_jeu'),'sujet « temps de jeu »');
m=k.go('conversation_ouvrir',{context:kctx(),playerId:E,sujet:'temps_jeu'});
c=kcv().courante;
// Rupture : patience épuisée, le joueur se lève à la phrase suivante (hors conclusion).
k.forcer('S.conversations.courante.patience=0');m=k.go('snapshot');c=kcv().courante;
const pasFin=c.phrases.find(p=>!D.phrases[p.id].fin);assert.ok(pasFin);
m=k.go('conversation_dire',{context:kctx(),id:c.id,phrase:pasFin.id});c=kcv().courante;
assert.equal(c.issue,'rupture');assert.equal(c.fini,true);
const ruptures=D.sujets.temps_jeu.rupture.map(x=>x.t);assert.ok(ruptures.some(t=>c.fil.at(-1).texte===t||t.includes('{')),'réplique de rupture');
// Promesse : semaine suivante, chemin qui propose une promesse de temps de jeu ; elle passe par le suivi existant.
k.forcer('S.economy.week+=1');m=k.go('snapshot');
m=k.go('conversation_ouvrir',{context:kctx(),playerId:E,sujet:'temps_jeu'});c=kcv().courante;
let promise=null,promesseDite='';
for(let i=0;i<4&&!c.fini;i++){
 const pr=c.phrases.find(p=>p.promesse),ph=pr||c.phrases.find(p=>!D.phrases[p.id].fin)||c.phrases[0];
 m=k.go('conversation_dire',{context:kctx(),id:c.id,phrase:ph.id});c=kcv().courante;
 if(pr){promesseDite=pr.id;promise=JSON.parse(k.b.vm.run(`JSON.stringify(S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(E)}).satisfaction.promise||null)`));break;}
}
assert.ok(promise,'promesse enregistrée');assert.equal(promise.target,D.phrases[promesseDite].promesse,'promesse au niveau dit');
// Promesse en cours : plus aucune phrase « promesse » proposée.
while(!c.fini){assert.ok(!c.phrases.some(p=>p.promesse));const ph=c.phrases.find(p=>D.phrases[p.id].fin)||c.phrases[0];m=k.go('conversation_dire',{context:kctx(),id:c.id,phrase:ph.id});c=kcv().courante;}
assert.equal(c.caractere.length>0,true,'caractère découvert après deux conversations');
k.go('shutdown');

// --- Lot 3 : « Discuter » sur le même écran (sujets voulus par le manager : blessé, banc, en forme, normal) -------------
const q=carriere();
m=settleClubMeetings(q.go('new_career',{mode:'world-champ',club:29}),q.go);
const [N1,N2,N3,N4,N5,NA]=JSON.parse(q.forcer(`JSON.stringify((()=>{const l=S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction).slice(0,6);
 for(const p of l)p.satisfaction.score=70;l[1].injury=6;l[1].injuryType='ischios';l[4].satisfaction.score=38;
 const force={[l[2].id]:'peu_utilise',[l[3].id]:'en_forme',[l[5].id]:'peu_utilise'},base=CDDiscussionJoueur.situation;
 CDDiscussionJoueur.situation=(p,s,tj)=>Object.hasOwn(force,p.id)?force[p.id]:base(p,s,tj);
 return l.map(p=>p.id);})())`));
m=settleClubMeetings(q.go('snapshot'),q.go);// le point médical du blessé forcé est une scène du club : on le règle d'abord
const qctx=()=>m.clubLife.relationships.context,qcv=()=>m.clubLife.conversations;
const attendus={[N1]:'normal',[N2]:'blesse',[N3]:'banc',[N4]:'en_forme',[N5]:'mecontent'};
for(const [id,su] of Object.entries(attendus))assert.ok(qcv().discussions.some(x=>x.playerId===id&&x.sujet===su),id+' : sujet de « Discuter » '+su);
assert.ok(!qcv().sujets.some(x=>[N1,N2,N3,N4].includes(x.playerId)),'les sujets voulus par le manager ne sont pas des demandes du joueur');
assert.equal(q.b.vm.run('S.conversations===undefined'),true,'la projection ne crée rien');
// Chaque situation : la conversation s'ouvre, se joue jusqu'au bout, et le joueur ne reparle plus cette semaine.
const vuesNatures=new Set();
function jouerSujet(id,su){
 m=settleClubMeetings(q.go('conversation_ouvrir',{context:qctx(),playerId:id,sujet:su}),q.go);
 let cc=qcv().courante;assert.equal(cc.sujet,su);assert.equal(cc.titre,D.sujets[su].titre);assert.equal(cc.fil.length,1);
 assert.ok(cc.phrases.length>=2&&cc.phrases.length<=3,su+' : 2 ou 3 phrases');
 assert.ok(!/[0-9]/.test(JSON.stringify(cc.fil)),su+' : aucun chiffre dans ses mots');
 while(!cc.fini){for(const p of cc.phrases)vuesNatures.add(p.nature);
  assert.ok(!/[0-9]/.test(cc.phrases.map(p=>p.texte).join(' ')),su+' : aucun chiffre dans nos phrases');
  const ph=cc.phrases.find(p=>!D.phrases[p.id].fin)||cc.phrases[0];m=settleClubMeetings(q.go('conversation_dire',{context:qctx(),id:cc.id,phrase:ph.id}),q.go);cc=qcv().courante;}
 assert.ok(['conclue','close','rupture','limite'].includes(cc.issue),su+' : fin '+cc.issue);assert.ok(cc.echange>=1&&cc.echange<=4);
 assert.match(cc.bilan.satisfaction,/^(▲▲|▲|=|▼|▼▼)$/);
 assert.ok(!qcv().discussions.some(x=>x.playerId===id),id+' : plus de « Discuter » cette semaine');
 assert.equal(q.brut('conversation_ouvrir',{context:qctx(),playerId:id,sujet:su}).ok,false,id+' : déjà tenue');
 assert.equal(q.brut('relationship_conversation',{context:qctx(),playerId:id,choice:'ecouter'}).ok,false,id+' : l’ancienne commande refuse aussi');
}
// Une première conversation réussie fixe l'état forcé (un refus de commande restaure le dernier état enregistré).
jouerSujet(N1,'normal');
// Refus : le sujet doit être celui de la situation du joueur (ou son sujet demandé), rien d'écrit.
const avantRefus=q.b.vm.run('JSON.stringify(S.conversations)');
for(const [id,mauvais] of [[N2,'normal'],[N2,'temps_jeu'],[N3,'blesse'],[N3,'normal'],[N4,'mecontent'],[N4,'normal']])
 assert.equal(q.brut('conversation_ouvrir',{context:qctx(),playerId:id,sujet:mauvais}).ok,false,id+' : '+mauvais+' refusé');
assert.equal(q.b.vm.run('JSON.stringify(S.conversations)'),avantRefus,'un refus n’écrit rien');
for(const [id,su] of Object.entries(attendus))if(id!==N1)jouerSujet(id,su);
// Anciennes sauvegardes : un joueur peu utilisé pouvait demander à te voir (sujet temps_jeu) ; une reprise en pleine conversation doit rester possible.
jouerSujet(NA,'temps_jeu');
// Aucun chiffre ni nombre de matchs dans les répliques des sujets voulus par le manager.
for(const su of ['blesse','banc','en_forme','normal'])for(const mo of Object.entries(D.moments).filter(([k])=>k.startsWith(D.sujets[su].ouverture.split('.')[0]+'.')))assert.ok(!/{(matchs|minutes)}|[0-9]/.test(JSON.stringify(mo[1].dit)),mo[0]+' : aucun chiffre dans ses mots');
assert.ok(vuesNatures.has('eloge'),'une phrase d’éloge est proposée au moins une fois');
// L'ancienne commande reste utilisable sur un autre joueur (anciennes parties et journaux rejouables).
const [N6]=JSON.parse(q.forcer(`JSON.stringify(S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction&&p.satisfaction.coachMeeting===undefined).slice(6,7).map(p=>p.id))`));
if(N6){m=q.go('snapshot');const p6=m.clubLife.relationships.players.find(x=>x.id===N6);if(p6?.discussion?.phrases?.length){const ph=p6.discussion.phrases[0];q.go('relationship_conversation',{context:qctx(),playerId:N6,choice:ph.choice,phrase:ph.id});}}
q.go('shutdown');

for(const d of dossiers)fs.rmSync(d,{recursive:true,force:true});
console.log('Conversations : banque, une discussion par semaine, journal mêlé repris, rupture, promesse : OK');
