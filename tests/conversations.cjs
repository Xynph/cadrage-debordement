'use strict';
// Vraies conversations avec les joueurs (lot 1, demande de Léo du 05/12/2026) : le joueur répond, le manager re-répond.
// Banque de répliques valide ; aucune clé `conversations` tant qu'on n'en ouvre pas ; une seule discussion par joueur et
// par semaine, toutes commandes confondues (« Discuter » puis conversation, ou l'inverse) ; promesse enregistrée par le
// suivi existant ; rupture quand la patience est épuisée ; plafond de 4 phrases ; rien de chiffré à l'écran ; journal
// mêlé (anciennes commandes, puis conversation interrompue) repris à l'identique, et la même phrase redite après
// reprise donne la même réaction (aucun nouveau tirage).
// Neuf moteurs Monde de suite : 3,4 Go encore vivants en fin de suite (24/12/2026), le tas par défaut (4 Go) débordait en CI.
if(!process.execArgv.some(a=>a.startsWith('--max-old-space-size'))){
 const r=require('node:child_process').spawnSync(process.execPath,['--max-old-space-size=6144',...process.execArgv,__filename,...process.argv.slice(2)],{stdio:'inherit'});
 process.exit(r.status??1);
}
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const {createBridge}=require('../native/engine/worker.cjs');
const Conv=require('../native/engine/conversations.cjs');
const C=Conv.factory(Conv.DATA);

// --- Banque -------------------------------------------------------------------------------------------------------
assert.deepEqual(Conv.verifierBanque(),[],'banque de répliques valide');
const D=Conv.DATA;
assert.deepEqual(Object.keys(D.sujets).sort(),['banc','blesse','cadre','en_forme','mecontent','normal','temps_jeu']);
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
// Patience épuisée sur un bilan positif : le joueur s'arrête sans claquer la porte.
const ruptures=(c.bilan.satisfaction.startsWith('▲')?D.rupture_calme:D.sujets.temps_jeu.rupture).map(x=>x.t);assert.ok(ruptures.some(t=>c.fil.at(-1).texte===t||t.includes('{')),'réplique de rupture');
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
for(const su of ['blesse','banc','en_forme','normal'])for(const mo of Object.entries(D.moments).filter(([k])=>k.startsWith(D.sujets[su].ouverture.split('.')[0]+'.')))assert.ok(!/{(matchs|minutes)}|[0-9]/.test(JSON.stringify([mo[1].dit||[],(mo[1].choix||[]).map(p=>D.phrases[p].reponses||{})])),mo[0]+' : aucun chiffre dans ses mots');
assert.ok(vuesNatures.has('eloge'),'une phrase d’éloge est proposée au moins une fois');
// L'ancienne commande reste utilisable sur un autre joueur (anciennes parties et journaux rejouables).
const [N6]=JSON.parse(q.forcer(`JSON.stringify(S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction&&p.satisfaction.coachMeeting===undefined).slice(6,7).map(p=>p.id))`));
if(N6){m=q.go('snapshot');const p6=m.clubLife.relationships.players.find(x=>x.id===N6);if(p6?.discussion?.phrases?.length){const ph=p6.discussion.phrases[0];q.go('relationship_conversation',{context:qctx(),playerId:N6,choice:ph.choice,phrase:ph.id});}}
q.go('shutdown');

// --- Lot 5 : courriers qui demandent à te voir -> « Le recevoir » (même panneau) ------------------------------------------
// Banque : sujet « cadre » et ouvertures « il a écrit » ; aucun chiffre ni variable chiffrée, tutoiement.
assert.equal(D.sujets.cadre.ouverture,'cad.debut');
for(const [type,mo] of Object.entries(D.sujets.temps_jeu.courrier))assert.ok(['temps_de_jeu','relance_temps_de_jeu','promesse_rompue','role_avertissement','role_ultimatum','role_depart'].includes(type)&&D.moments[mo]&&!D.moments[mo].final,type);
const cadreTexte=JSON.stringify([D.sujets.cadre,Object.entries(D.moments).filter(([k])=>/^(cad|tjc)\./.test(k)),Object.entries(D.phrases).filter(([k])=>k.startsWith('cad.'))]);
assert.ok(!/[0-9]|\{(matchs|minutes)\}/.test(cadreTexte),'aucun chiffre dans la banque « cadre » ni dans les ouvertures du courrier');
assert.ok(!/\bvous\b/i.test(cadreTexte),'tutoiement');
const w=carriere({journal:true,deferredCommits:true,savePolicy:'mois'});
m=settleClubMeetings(w.go('new_career',{mode:'world-champ',club:29}),w.go);
// Cinq joueurs en bonne santé, satisfaits (aucun sujet demandé par leur situation) ; quatre courriers forcés dans la boîte
// (un par type) et un courrier d'un autre type, comme la Réception les recevrait.
const lot5=JSON.parse(w.forcer(`JSON.stringify((()=>{const l=S.clubs[S.club].players.filter(p=>!(p.injury>0)&&p.satisfaction).slice(0,6);
 for(const p of l)p.satisfaction.score=70;
 if(!S.clubMail)nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));
 const st=S.clubMail,d=st.last,mail=(type,p,vars)=>{const id='mail-'+(++st.seq);st.mails.push({id,type,date:d,f:0,vars:{joueur:p.name,poste:p.pos,age:p.age,note:p.rating,minutes:0,minutes_s:'s',defaites:3,...vars},player:p.id,status:'nouveau',choice:null});return id;};
 return {ids:l.map(p=>p.id),mails:[mail('temps_de_jeu',l[0]),mail('relance_temps_de_jeu',l[1]),mail('promesse_rompue',l[2]),mail('cadre_rdv',l[3]),mail('promesse_tenue',l[0])]};})())`));
const [P1,P2,P3,P4,P5,P6]=lot5.ids,[M1,M2,M3,M4,MT]=lot5.mails;
w.go('save');
m=w.go('snapshot');
const wctx=()=>m.clubLife.relationships.context,wcv=()=>m.clubLife.conversations;
const mailDe=id=>m.clubLife.clubMail.mails.find(x=>x.id===id);
const statut=id=>JSON.parse(w.b.vm.run(`JSON.stringify(S.clubMail.mails.find(x=>x.id===${JSON.stringify(id)}))`));
assert.deepEqual(wcv().courriers.map(x=>[x.mailId,x.playerId,x.sujet]),[[M1,P1,'temps_jeu'],[M2,P2,'temps_jeu'],[M3,P3,'temps_jeu'],[M4,P4,'cadre']],'courriers qu’on peut recevoir');
for(const id of [P1,P4])assert.ok(!wcv().sujets.some(x=>x.playerId===id),id+' : sa situation ne demande rien');
// Anciens boutons intacts, « Le recevoir » hors des tuiles de réponse et hors délégation.
assert.deepEqual(mailDe(M1).reponses.map(r=>r.id),['promettre','montrer','plus_tard']);
assert.deepEqual(mailDe(M4).reponses.map(r=>r.id),['recevoir','groupe','plus_tard']);
assert.ok(mailDe(M4).adjoint!=='entretien'&&mailDe(M1).adjoint!=='entretien');
// Refus, sans rien écrire : courrier absent, d'un autre joueur, d'un autre type, mauvais sujet, mauvais format ; réponse
// « Le recevoir » envoyée directement au courrier avant toute conversation.
const avant5=w.b.vm.run('JSON.stringify(S)');
for(const [pl,mail,su,quoi] of [[P1,'mail-999999','temps_jeu','absent'],[P2,M1,'temps_jeu','autre joueur'],[P1,MT,'temps_jeu','autre type'],[P1,M1,'cadre','mauvais sujet'],[P4,M4,'temps_jeu','mauvais sujet'],[P1,7,'temps_jeu','format']]){
 const r=w.brut('conversation_ouvrir',{context:wctx(),playerId:pl,sujet:su,courrier:mail});assert.equal(r.ok,false,quoi);
}
assert.equal(w.brut('club_mail_reply',{id:M1,choice:'entretien'}).ok,false,'« Le recevoir » ne se répond pas sans conversation');
assert.equal(w.b.vm.run('JSON.stringify(S)'),avant5,'un refus n’écrit rien');
assert.equal(w.b.vm.run('S.conversations===undefined'),true);
// Une discussion par semaine : « Discuter » avec P2, puis son courrier est refusé et n'est plus proposé.
{const p=m.clubLife.relationships.players.find(x=>x.id===P2),ph=p.discussion.phrases[0];m=w.go('relationship_conversation',{context:wctx(),playerId:P2,choice:ph.choice,phrase:ph.id});}
assert.ok(!wcv().courriers.some(x=>x.mailId===M2),'courrier de P2 : discussion de la semaine déjà tenue');
assert.match(w.brut('conversation_ouvrir',{context:wctx(),playerId:P2,sujet:'temps_jeu',courrier:M2}).error,/déjà tenue/);
// P1 (temps_de_jeu) : sa situation ne correspond pas, le courrier suffit ; l'ouverture reconnaît qu'il a écrit.
m=w.go('conversation_ouvrir',{context:wctx(),playerId:P1,sujet:'temps_jeu',courrier:M1});
c=wcv().courante;
assert.equal(c.sujet,'temps_jeu');assert.equal(c.courrier,M1);assert.equal(c.fini,false);
assert.ok(D.moments['tjc.ecrit'].dit.some(x=>x.t===c.fil[0].texte),'ouverture « il a écrit »');
assert.ok(!wcv().courriers.some(x=>x.mailId===M1));
assert.equal(statut(M1).status,'nouveau','répondu seulement à la fin');
m=w.go('conversation_dire',{context:wctx(),id:c.id,phrase:c.phrases.find(p=>!D.phrases[p.id].fin).id});
c=wcv().courante;assert.equal(c.echange,1);
// Reprise du journal en pleine conversation, deux fois : même carrière, même conversation.
const copie5=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conversations-test-'));dossiers.push(copie5);
fs.cpSync(path.join(w.root,'PrototypeGodot'),path.join(copie5,'PrototypeGodot'),{recursive:true,filter:f=>path.basename(f)!=='profil.lock'});
const reprendre=()=>{const dir=fs.mkdtempSync(path.join(os.tmpdir(),'rl27-conversations-test-'));dossiers.push(dir);fs.cpSync(copie5,dir,{recursive:true});
 let n=0;const b=createBridge({testVm:true,dataDir:dir,seed:371,now:1700000000000,journal:true,deferredCommits:true,savePolicy:'mois'});
 const go=(cmd,p={})=>{const r=b.handle({id:++n,command:cmd,payload:p});assert.equal(r.ok,true,cmd+' : '+r.error);return r.model;};return {b,go};};
// Une reprise à la fois (mémoire : une carrière Monde par pont).
const etatReprise=etat(w.b);
{const r2=reprendre(),m2b=r2.go('snapshot');assert.equal(m2b.meta.autosave.notice?.replayed,3);assert.deepEqual(etat(r2.b),etatReprise,'reprise 1 identique');r2.go('shutdown');}
const r1=reprendre(),m1=r1.go('snapshot');
assert.equal(m1.meta.autosave.notice?.replayed,3,'3 actions reprises (Discuter, ouverture, phrase)');
assert.deepEqual(etat(r1.b),etatReprise,'reprise 2 identique');
assert.deepEqual(m1.clubLife.conversations.courante,c,'conversation reprise au même échange');
// Fin sur la reprise et sur l'original : même état, courrier répondu « Le recevoir ».
const finir=(go,cv,ctxf)=>{let cc=cv();while(!cc.fini){const ph=cc.phrases.find(p=>D.phrases[p.id].fin)||cc.phrases[0];const mm=go('conversation_dire',{context:ctxf(),id:cc.id,phrase:ph.id});cc=mm.clubLife.conversations.courante;if(go===w.go)m=mm;else r1.m=mm;}return cc;};
r1.m=m1;
c=finir(w.go,()=>wcv().courante,wctx);finir(r1.go,()=>r1.m.clubLife.conversations.courante,()=>r1.m.clubLife.relationships.context);
assert.ok(['conclue','close','rupture','limite'].includes(c.issue));
assert.deepEqual(etat(r1.b),etat(w.b),'fin rejouée identique');
r1.go('shutdown');
assert.equal(statut(M1).status,'repondu');assert.equal(statut(M1).choice,'entretien');
assert.equal(mailDe(M1).reponse.libelle,'Le recevoir');
assert.equal(w.brut('conversation_ouvrir',{context:wctx(),playerId:P1,sujet:'temps_jeu',courrier:M1}).ok,false,'pas deux conversations la même semaine');
assert.equal(w.brut('relationship_conversation',{context:wctx(),playerId:P1,choice:'ecouter'}).ok,false,'ni « Discuter »');
// P4 (cadre_rdv) : sujet « cadre », aucun chiffre dans ses mots ni dans nos phrases ; une bonne fin relève le moral du groupe
// au moins autant que l'ancienne réponse « Le recevoir tout de suite » (sa réponse, par club_mail_reply), une mauvaise non.
// Référence : l'ancienne réponse sur un autre courrier du cadre (P5), moral du groupe ramené au même point de départ.
const courrierCadre=pl=>w.forcer(`(()=>{const st=S.clubMail,p=S.clubs[S.club].players.find(x=>x.id===${JSON.stringify(pl)}),id='mail-'+(++st.seq);
 st.mails.push({id,type:'cadre_rdv',date:st.last,f:0,vars:{joueur:p.name,poste:p.pos,age:p.age,note:p.rating,minutes:0,minutes_s:'s',defaites:3},player:p.id,status:'nouveau',choice:null});return id;})()`);
const moral=()=>w.b.vm.run('S.morale'),satis=pl=>w.b.vm.run(`S.clubs[S.club].players.find(x=>x.id===${JSON.stringify(pl)}).satisfaction.score`);
const MR=courrierCadre(P5);w.forcer('S.morale=60');
const satR=satis(P5);m=w.go('club_mail_reply',{id:MR,choice:'recevoir'});
const ancien={moral:moral()-60,satisfaction:satis(P5)-satR};
assert.ok(ancien.moral>0,'l’ancienne réponse relève le moral du groupe');
// Fin forcée (bilan imposé sur la première réaction, puis une phrase de conclusion) : seul le bilan décide de la réponse.
const cadreJusquAuBout=(pl,mail,r)=>{
 m=settleClubMeetings(w.go('conversation_ouvrir',{context:wctx(),playerId:pl,sujet:'cadre',courrier:mail}),w.go);
 c=wcv().courante;assert.equal(c.sujet,'cadre');assert.equal(c.titre,'Mot des cadres');
 assert.ok(D.moments['cad.debut'].dit.some(x=>x.t===c.fil[0].texte));
 w.forcer('S.conversations.courante.patience=4');
 m=w.go('conversation_dire',{context:wctx(),id:c.id,phrase:c.phrases.find(p=>!D.phrases[p.id].fin).id});c=wcv().courante;assert.equal(c.fini,false);
 w.forcer(`(x=>{x.tours[0].r=${r};x.effet=${r};})(S.conversations.courante)`);m=w.go('snapshot');c=wcv().courante;
 assert.ok(!/[0-9]/.test(JSON.stringify(c.fil)+c.phrases.map(p=>p.texte).join(' ')),'aucun chiffre');
 m=w.go('conversation_dire',{context:wctx(),id:c.id,phrase:c.phrases.find(p=>D.phrases[p.id].fin).id});c=wcv().courante;
 assert.equal(c.issue,'conclue');assert.match(c.bilan.satisfaction,/^(▲▲|▲|=|▼|▼▼)$/);return c;};
w.forcer('S.morale=60');const sat4=satis(P4);
c=cadreJusquAuBout(P4,M4,5);
assert.ok(c.bilan.satisfaction.startsWith('▲'),'bonne fin');
assert.equal(statut(M4).status,'repondu');assert.equal(statut(M4).choice,'recevoir','bonne fin : l’ancienne réponse, avec ses effets');
assert.equal(mailDe(M4).reponse.libelle,'Le recevoir tout de suite');
assert.ok(moral()-60>=ancien.moral,'moral du groupe : au moins l’ancienne réponse ('+(moral()-60)+' / '+ancien.moral+')');
assert.ok(satis(P4)-sat4>=ancien.satisfaction,'satisfaction du cadre : au moins l’ancienne réponse');
// Mauvaise fin (P6) : « Le recevoir », sans le bonus de l'ancienne réponse.
const M6=courrierCadre(P6);m=w.go('snapshot');w.forcer('S.morale=60');
c=cadreJusquAuBout(P6,M6,-5);
assert.ok(c.bilan.satisfaction.startsWith('▼'),'mauvaise fin');
assert.equal(statut(M6).status,'repondu');assert.equal(statut(M6).choice,'entretien','mauvaise fin : sans l’effet de l’ancienne réponse');
assert.ok(moral()<=60,'mauvaise fin : aucun bonus de moral');
// Règle de réponse (temps de jeu : toujours « Le recevoir », la promesse se fait dans l'entretien) ; rupture : jamais de bonus.
{
 for(const t of ['temps_de_jeu','relance_temps_de_jeu'])assert.equal(C.reponseCourrier(t,'conclue',6),'entretien',t);
 assert.equal(C.reponseCourrier('promesse_rompue','conclue',1),'expliquer');assert.equal(C.reponseCourrier('promesse_rompue','close',0),'entretien');
 assert.equal(C.reponseCourrier('cadre_rdv','rupture',3),'entretien');assert.equal(C.reponseCourrier('cadre_rdv','limite',1),'recevoir');}
// P3 (promesse_rompue) : conversation interrompue par une autre -> courrier sans réponse ; la semaine suivante, de nouveau
// proposé, reçu jusqu'au bout et répondu.
m=w.go('conversation_ouvrir',{context:wctx(),playerId:P3,sujet:'temps_jeu',courrier:M3});
assert.ok(D.moments['tjc.rompue'].dit.some(x=>x.t===wcv().courante.fil[0].texte));
m=w.go('conversation_ouvrir',{context:wctx(),playerId:P5,sujet:'normal'});
assert.equal(statut(M3).status,'nouveau','interrompue : pas de réponse');
assert.equal(w.brut('club_mail_reply',{id:M3,choice:'entretien'}).ok,false);
w.forcer('S.economy.week+=1');m=w.go('snapshot');
assert.ok(wcv().courriers.some(x=>x.mailId===M3),'de nouveau proposé la semaine suivante');
assert.equal(w.brut('conversation_ouvrir',{context:wctx(),playerId:P1,sujet:'temps_jeu',courrier:M1}).ok,false,'courrier déjà répondu');
m=w.go('conversation_ouvrir',{context:wctx(),playerId:P3,sujet:'temps_jeu',courrier:M3});c=wcv().courante;
while(!c.fini){const ph=c.phrases.find(p=>D.phrases[p.id].fin)||c.phrases[0];m=w.go('conversation_dire',{context:wctx(),id:c.id,phrase:ph.id});c=wcv().courante;}
assert.equal(statut(M3).status,'repondu');
assert.equal(statut(M3).choice,c.issue!=='rupture'&&c.bilan.satisfaction.startsWith('▲')?'expliquer':'entretien','promesse rompue : bonne fin = « S’expliquer en tête à tête »');
// Les anciens boutons répondent toujours (P2, discussion de la semaine déjà tenue : « Lui promettre » ou la franchise).
assert.equal(w.brut('club_mail_reply',{id:M2,choice:'franchise'}).ok,true,'ancienne réponse intacte');
assert.match(w.go('export').meta.exportText,/"courrier"|"conversations"/,'sauvegarde exportée valide');
w.go('shutdown');

for(const d of dossiers)fs.rmSync(d,{recursive:true,force:true});
console.log('Conversations : banque, une discussion par semaine, journal mêlé repris, rupture, promesse, courriers « Le recevoir » : OK');
