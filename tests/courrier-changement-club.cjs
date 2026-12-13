'use strict';
// Changement de club (mobilité du manager) : le courrier « à répondre » de l'ancien club ne suit pas le manager.
// Chasse du 12/12/2026 : à la prise de poste, les demandes des joueurs de l'ancien club restaient « À répondre »
// dans la Réception du nouveau club et bloquaient « Continuer ». Elles sont désormais classées sans réponse (aucun
// effet de réponse sur l'ancien club ; l'amende d'une convocation de discipline restée sans suite reste à la charge
// de l'ancien club, comme à l'échéance), le courrier reste consultable, les suites prévues pour l'ancien club tombent.
// Journal d'avant la marque `courrierMutation` (worker.cjs) : la boîte passe telle quelle, comme avant.
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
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
