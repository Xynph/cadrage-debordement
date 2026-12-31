'use strict';
// Finitions du manager renvoyé (24/12/2026, suite de #2035) :
//  1. poste accepté un lundi avant la séance : pris tout de suite, et les textes le disent ; en milieu de semaine : « lundi » ;
//  2. rythme Express : avertissement, ultimatum et renvoi arrêtent « Continuer » le jour où la lettre arrive (vraie avance) ;
//  3. pré-contrats du club quitté en cours de saison : honorés entre les deux clubs au 1er juillet, comme dans FM.
//  4. engagements pris par le NOUVEAU club avant l'arrivée du manager : honorés aussi, annoncés, jamais défaits par une prolongation.
// CD_FINITIONS_TEMOIN=1 : règle d'avant pour les points 3 et 4 (témoin).
const {test,after}=require('node:test'),assert=require('node:assert/strict');
const {context}=require('./monde-harness.cjs');
const M=require('./helpers/carriere-monde.cjs');
const D="nativeSystems.domain('renvoiManager')";
const c=context(4242,{club:29,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true}});
after(()=>c.close());
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
const depart=c.checkpoint();
// Renvoyé un lundi, sans attendre une vraie série noire (seuils et délais inchangés : on appelle l'étape finale).
const renvoyer=()=>assert.equal(c.run(D+".renvoyer('confiance')"),true);
const lettre=()=>{c.run(`nativeRenvoiReglages.postes.chance=100;S.renvoi.semaine=null;${D}.observe()`);return lire("S.clubMail.mails.find(m=>m.type==='renvoi_poste'&&m.status==='nouveau')");};
const reponse=id=>c.command('snapshot').clubLife.clubMail.mails.find(m=>m.id===id).reponses.find(r=>r.id==='prendre_poste');

test('poste accepté : « aujourd’hui » un lundi avant la séance, « lundi » en milieu de semaine',()=>{
 c.restore(depart);
 assert.deepEqual(lire('[S.worldMode.day,!!S.trained,S.phase]'),[0,false,'league'],'un lundi, séance pas faite');
 renvoyer();
 let m=lettre();
 assert.equal(reponse(m.id).effets,'Prise de poste aujourd’hui');
 assert.equal(c.command('snapshot').clubLife.renvoiManager.immediat,true);
 c.command('club_mail_reply',{id:m.id,choice:'prendre_poste'});
 assert.deepEqual(lire('[S.club,S.national.role.club]'),[m.club,true],'pris le jour même');
 const texte=c.command('snapshot').clubLife.clubMail.mails.find(x=>x.id===m.id);
 assert.doesNotMatch(JSON.stringify(texte),/lundi/i,'plus de « lundi » dans la confirmation');
 // Milieu de semaine : annoncé lundi, et pas pris avant.
 c.restore(depart);renvoyer();m=lettre();
 c.run('S.worldMode.day=2');
 assert.equal(reponse(m.id).effets,'Prise de poste lundi');
 assert.equal(c.command('snapshot').clubLife.renvoiManager.immediat,undefined);
 c.run(`${D}.repondre(S,S.clubMail.mails.find(x=>x.id==='${m.id}'),'poste');${D}.observe()`);
 assert.deepEqual(lire('[S.national.role.club,S.managerMobility.pending.toClub]'),[false,m.club],'pas avant lundi');
});

// Pré-contrat posé comme la commande le fait (caisse débitée de la prime), puis changement de club, puis 1er juillet.
function precontrat(sens){
 c.restore(depart);
 return lire(`(()=>{const own=S.clubs[S.club],moi=S.club,autre=S.clubs.find(x=>x.id!==moi&&CDWorldCareer.leagueId(S,x.id)===CDWorldCareer.leagueId(S,moi));
  const vendeur='${sens}'==='arrivee'?autre:own,p=vendeur.players[20];p.contractEnd=S.season;
  const st=calEtat(true);st.seq++;const prime=${sens==='arrivee'?20000:0};own.cash-=prime;
  st.preContrats.push({id:'pre-'+st.seq,sens:'${sens}',etat:'signe',clubId:moi,playerId:p.id,nom:p.name,pos:p.pos,autreId:autre.id,autre:autre.name,salaire:4000,annees:2,prime,date:calJour(),echeance:calJour(),arrivee:calArrivee(),saison:S.season});
  return {p:p.id,ancien:moi,autre:autre.id};})()`);
}
const ou=id=>lire(`S.clubs.filter(x=>x.players.some(p=>p.id==='${id}')).map(x=>x.id)`);
const rejoindre=id=>{renvoyer();c.run(`S.managerMobility.pending=null;${D}.repondre;S.renvoi.offres.push({club:${id},semaine:S.worldMode.week});nativeSystems.domain('clubMail').deposer(S,'renvoi_poste','essai',{club:'x',president:'x',classement:'x',championnat:'x',matchs:'x'},{varie:true,attente:true,club:${id}});${D}.repondre(S,S.clubMail.mails.at(-1),'poste');${D}.observe()`);assert.equal(c.run('S.club'),id,'nouveau club');};
const troisieme=x=>lire(`S.clubs.find(k=>![${x.ancien},${x.autre}].includes(k.id)&&CDWorldCareer.leagueId(S,k.id)!=='guest'&&managerMobilityOutlook(k.id)).id`);
const bascule=()=>c.run((process.env.CD_FINITIONS_TEMOIN?'globalThis.nativeAncienPreContratQuitte=true;':'')+'calExecuterPreContrats();delete globalThis.nativeAncienPreContratQuitte');
const fiche=(id,club)=>lire(`(()=>{const p=S.clubs[${club}].players.find(p=>p.id==='${id}');return [p.salary,p.contractEnd-S.season,S.calendrierMutations.preContrats.at(-1).etat];})()`);

test('pré-contrat du club quitté : le joueur le rejoint quand même, la prime n’est pas perdue',()=>{
 const x=precontrat('arrivee');rejoindre(troisieme(x));
 const caisse=c.run(`S.clubs[${x.ancien}].cash`);
 bascule();
 assert.deepEqual(ou(x.p),[x.ancien]);assert.deepEqual(fiche(x.p,x.ancien),[4000,2,'execute']);
 assert.equal(c.run(`S.clubs[${x.ancien}].cash`),caisse,'ni remboursée ni payée deux fois');
 bascule();assert.deepEqual(ou(x.p),[x.ancien],'une seule fois');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});
test('pré-contrat du club quitté : départ signé vers un autre club, honoré aussi',()=>{
 const x=precontrat('depart');rejoindre(troisieme(x));bascule();
 assert.deepEqual(ou(x.p),[x.autre]);assert.deepEqual(fiche(x.p,x.autre),[4000,2,'execute']);
});
test('nouveau club : son joueur signé par l’ancien club est annoncé partant, sans prolongation ni vente',()=>{
 const x=precontrat('arrivee');c.run(`S.lineup[0]='${x.p}'`);rejoindre(x.autre);
 const nom=c.run(`S.clubs[${x.ancien}].name`);
 assert.match(c.run(`preContratRefusProlongation('${x.p}')`),new RegExp('^A signé un pré-contrat avec '+nom.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')));
 assert.deepEqual(lire(`calJoueMouvements().filter(m=>m.playerId==='${x.p}').map(m=>[m.de,m.vers])`),[[x.autre,x.ancien]],'compté dans les départs de l’été');
 bascule();
 assert.deepEqual(ou(x.p),[x.ancien]);assert.equal(c.run(`S.lineup.includes('${x.p}')`),false);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});
test('pré-contrat du club quitté : joueur prolongé entre-temps, il tombe et la prime revient à la caisse du club',()=>{
 const x=precontrat('arrivee');rejoindre(troisieme(x));
 c.run(`S.clubs[${x.autre}].players.find(p=>p.id==='${x.p}').contractEnd=S.season+1`);
 const caisse=c.run(`S.clubs[${x.ancien}].cash`);bascule();
 assert.deepEqual(ou(x.p),[x.autre]);assert.equal(c.run(`S.clubs[${x.ancien}].cash`),caisse+20000);
});
test('même club : pré-contrat inchangé',()=>{
 const x=precontrat('arrivee');bascule();
 assert.deepEqual(ou(x.p),[x.ancien]);assert.equal(fiche(x.p,x.ancien)[2],'execute');
});

// Pré-contrat entre deux clubs gérés, écrit comme calIAPreContrats ; `role` : place du futur club du manager.
function geres(role,accord=false){
 c.restore(depart);
 return lire(`(()=>{const moi=S.club,l=k=>CDWorldCareer.leagueId(S,k.id),[a,b]=S.clubs.filter(k=>k.id!==moi&&l(k)===l(S.clubs[moi])&&managerMobilityOutlook(k.id));
  const nous='${role}'==='acheteur'?a:b,eux=nous===a?b:a,vend='${role}'==='acheteur'?eux:nous,ach=vend===a?b:a,p=vend.players[20],st=calIAEtat();st.seq++;p.contractEnd=S.season+${accord?1:0};
  const x={id:'essai-'+st.seq,playerId:p.id,nom:p.name,pos:p.pos,vendeurId:vend.id,vendeur:vend.name,acheteurId:ach.id,acheteur:ach.name,salaire:4000,annees:2,date:calJour(),saison:S.season};
  if(${accord})st.accordsIA.push({...x,montant:50000,paye:true});else st.ia.push({...x,etat:'signe'});
  return {p:p.id,nous:nous.id,eux:eux.id,ach:ach.id,nom:ach.name};})()`);
}
const basculeGeres=()=>c.run((process.env.CD_FINITIONS_TEMOIN?'globalThis.nativeAncienPreContratHerite=true;':'')+'calIAExecuter();delete globalThis.nativeAncienPreContratHerite');
const contrat=(id,club)=>lire(`(()=>{const p=S.clubs[${club}].players.find(p=>p.id==='${id}');return p?[p.salary,p.contractEnd-S.season]:null;})()`);

test('nouveau club : le pré-contrat qu’il avait signé avant l’arrivée du manager est annoncé et honoré',()=>{
 const x=geres('acheteur');rejoindre(x.nous);
 const vue=c.command('snapshot').mutations.preContracts.arrivals.find(v=>v.playerId===x.p);
 assert.ok(vue,'arrivée annoncée');assert.match(vue.label,/^Rejoindra .+ le 1er juillet/);assert.equal(vue.clubId,x.eux);
 const caisse=c.run('S.clubs[S.club].cash');basculeGeres();
 assert.deepEqual(ou(x.p),[x.nous]);assert.deepEqual(contrat(x.p,x.nous),[4000,2]);
 assert.equal(c.run('S.clubs[S.club].cash'),caisse,'sans indemnité');
 basculeGeres();assert.deepEqual(ou(x.p),[x.nous],'une seule fois');
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});
test('nouveau club : son joueur déjà engagé ailleurs part à la date prévue, sans prolongation, vente ni seconde approche',()=>{
 const x=geres('vendeur');rejoindre(x.nous);c.run(`S.lineup[0]='${x.p}'`);
 for(const f of [`preContratRefusProlongation('${x.p}')`,`venteRaisonListe(player('${x.p}'))`])assert.ok(String(c.run(f)).startsWith('A signé un pré-contrat avec '+x.nom+' : il part libre le '),f);
 const m=c.command('snapshot');
 assert.match(m.squad.find(p=>p.id===x.p).preContract.short,/^A signé à .+ : départ le 1er juillet$/);
 assert.ok(m.mutations.preContracts.departures.some(v=>v.playerId===x.p));
 basculeGeres();
 assert.deepEqual(ou(x.p),[x.ach]);assert.equal(c.run(`S.lineup.includes('${x.p}')`),false);
 assert.doesNotThrow(()=>c.run('validateCareer(S)'));
});
test('nouveau club : joueur déjà vendu avant l’arrivée du manager, annoncé partant et jamais prolongé',()=>{
 const x=geres('vendeur',true);rejoindre(x.nous);
 assert.ok(String(c.run(`preContratRefusProlongation('${x.p}')`)).startsWith('Transfert conclu avec '+x.nom),'raison');
 assert.match(c.command('snapshot').squad.find(p=>p.id===x.p).preContract.label,/^Transfert conclu avec /);
 basculeGeres();assert.deepEqual(ou(x.p),[x.ach]);
});
test('nouveau club : joueur déjà acheté avant l’arrivée du manager, annoncé',()=>{
 const x=geres('acheteur',true);rejoindre(x.nous);
 const a=c.command('snapshot').mutations.purchases.find(v=>v.playerId===x.p);
 assert.ok(a);assert.equal(a.fee,50000);basculeGeres();assert.deepEqual(ou(x.p),[x.nous]);
});

// Nuit du 27/12 : la carrière d'après un renvoi était refusée à l'import dès qu'aucune carrière ouverte ne connaissait le renvoi.
test('sauvegarde d’après un renvoi, sans club puis reparti : importée depuis l’écran titre',()=>{
 const importer=text=>{const jeu=M.ouvrir({testVm:true,mandatoryPress:false,renvoiManager:true});
  try{const r=jeu.brut('import',{text,confirmed:true});assert.equal(r.ok,true,r.error);return JSON.parse(jeu.bridge.vm.run('JSON.stringify([S.club,S.national.role.club])'));}finally{jeu.fermer();}};
 c.restore(depart);renvoyer();
 assert.deepEqual(importer(c.command('export').meta.exportText),[29,false],'sans club');
 const m=lettre();c.command('club_mail_reply',{id:m.id,choice:'prendre_poste'});
 assert.deepEqual(importer(c.command('export').meta.exportText),[m.club,true],'au nouveau club');
});

test('Express : « Continuer » s’arrête sur l’avertissement, l’ultimatum et le renvoi',{timeout:1200000},()=>{
 const jeu=M.ouvrir({testVm:true,mandatoryPress:false,renvoiManager:true});
 try{
  const vm=code=>jeu.bridge.vm.run(code);
  let m=jeu.regler(jeu.call('new_career',{mode:'world-champ',club:29,start:'veille',detailedLeagues:[]}));
  vm('nativeRenvoiReglages.delais.protection=0');
  // Le conseil décide quelle que soit la confiance du moment : seul le seuil de l'étape voulue est ouvert.
  const ouvert={avertissement:101,ultimatum:0,renvoi:0,retour:200},etapes=[['renvoi_avertissement',ouvert],['renvoi_ultimatum',{...ouvert,ultimatum:101}],['renvoi_conseil',{...ouvert,ultimatum:101,renvoi:101}]];
  for(const [type,seuils] of etapes){
   vm(`Object.assign(nativeRenvoiReglages.seuils,${JSON.stringify(seuils)})`);
   // Bilan de direction rendu cette semaine : l'étape suivante tombe dès le lundi (trois semaines jouées, pas dix).
   vm(`if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week,previous:50,after:S.trust,results:20,finances:50,youth:50,score:30})`);
   let mail=null;
   for(let i=0;i<60&&!mail;i++){
    vm("for(const o of S.nativeBoardCalendar?.objectives||[])if(o.type==='rank')o.target=0"); // place demandée jamais tenue
    m=jeu.regler(m);
    if(m.meta.calendarCadence?.matchReady&&m.next){m=M.jouerLeMatch(jeu,m);continue;}
    m=jeu.call('advance_until_event',{fromDate:m.meta.calendarToday,stops:{rythme:'express'}});
    mail=JSON.parse(vm(`JSON.stringify(S.clubMail.mails.find(x=>x.type==='${type}')??null)`));
   }
   assert.ok(mail,type+' : lettre reçue');
   let stop=m.meta.advanceUntilEvent.stop;
   assert.equal(m.meta.calendarToday,mail.date,type+' : arrêt le jour de la lettre');
   // Un rendez-vous du même jour passe devant : la lettre suit au prochain appui, sans avancer.
   for(let i=0;i<5&&stop.mail!==mail.id&&m.meta.calendarToday===mail.date;i++){m=jeu.regler(m);m=jeu.call('advance_until_event',{fromDate:m.meta.calendarToday,stops:{rythme:'express'}});stop=m.meta.advanceUntilEvent.stop;}
   assert.equal(m.meta.calendarToday,mail.date,type+' : vue avant d’avancer');
   assert.deepEqual([stop.kind,stop.ecran,stop.mail],['info','Réception',mail.id],type+' : '+JSON.stringify(stop));
   if(type==='renvoi_ultimatum')m=jeu.call('club_mail_reply',{id:mail.id,choice:'engager'});
  }
 }finally{jeu.fermer();}
});

// 5. (31/12) Arrivé dans un club dont les jours de décision de la préparation sont passés : la décision n'est plus demandée
// (le moteur la refuserait), le choix du staff s'applique. Avant : « Continuer », « La reprise » et la délégation refusés.
{
// Une seule carrière en mémoire à la fois : la précédente est fermée avant d'ouvrir celle-ci.
let c2;after(()=>c2?.close());
const lire=code=>JSON.parse(c2.run('JSON.stringify(('+code+')??null)'));
const avancer=(commande='advance_day')=>c2.command(commande,{fromDate:c2.command('snapshot').meta.calendarToday});
const choix=()=>lire('[S.reprise.program,S.reprise.camp]');
const STAFF={id:'equilibre',staff:true};
let ete,cible;
// Un club qui écrit ; ses deux jours de décision sont passés, sa première rencontre n'est pas jouée.
const accepter=()=>{
 c2.run(`S.renvoi.offres.push({club:${cible},semaine:S.worldMode.week});nativeSystems.domain('clubMail').deposer(S,'renvoi_poste','essai',{club:'x',president:'y',classement:'z',championnat:'w',matchs:'2 matchs'},{attente:true,club:${cible}})`);
 const m=lire("S.clubMail.mails.find(m=>m.type==='renvoi_poste'&&m.status==='nouveau')");
 return c2.command('club_mail_reply',{id:m.id,choice:'prendre_poste'});
};
// Renvoyé avant la reprise (seuils inchangés : on appelle l'étape finale), l'été passe sans club.
test('préparation : été passé sans club',()=>{
 c.close();c2=context(4242,{club:29,selections:true,career:{detailedLeagues:[],start:'premiers-clubs'},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true}});
 c2.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
 assert.equal(c2.run(D+".renvoyer('confiance')"),true);
 for(let i=0;i<60&&lire('!!CDPreseason.pending(S)');i++)avancer();
 assert.deepEqual(choix(),[null,null],'rien n’a été décidé sans club');
 cible=lire('S.reprise.plan.clubs.find(r=>!r[4]&&r[0]!==S.club&&managerMobilityOutlook(r[0]))[0]');
 ete=c2.checkpoint();
});

test('prise de poste : aucune décision périmée demandée, « Continuer » repart, le staff a choisi',()=>{
 c2.restore(ete);
 const modele=accepter();
 assert.equal(c2.run('S.club'),cible);
 assert.deepEqual(modele.clubLife.reprise.due,[]);
 assert.ok(modele.clubLife.reprise.decisions.every(d=>!d.pending&&!d.editable));
 avancer('advance_until_event');
 assert.deepEqual(choix(),[STAFF,STAFF]);
});

// Carrière déjà bloquée : le manager est en poste, les deux choix sont vides et les jours passés.
test('carrière déjà dans cet état : « Jour suivant » et la délégation de l’été passent',()=>{
 c2.restore(ete);accepter();
 const bloquee=c2.checkpoint();
 assert.deepEqual(choix(),[null,null]);
 c2.command('responsabilite',{key:'ete',value:true});
 c2.restore(bloquee);avancer();
 assert.deepEqual(choix(),[STAFF,STAFF]);
});

test('poste accepté en semaine, pris le lundi pendant « Continuer » : pas d’arrêt sur une décision périmée',()=>{
 c2.restore(ete);
 avancer();
 accepter();
 assert.notEqual(c2.run('S.club'),cible,'prise de poste lundi');
 for(let i=0;i<8&&c2.run('S.club')!==cible;i++){
  const modele=avancer('advance_until_event');
  assert.notEqual(modele.meta.advanceUntilEvent?.stop?.kind,'decision');
  assert.deepEqual(modele.clubLife.reprise.due??[],[]);
 }
 assert.equal(c2.run('S.club'),cible);
 avancer('advance_until_event');
 assert.deepEqual(choix(),[STAFF,STAFF]);
 assert.doesNotThrow(()=>c2.run('validateCareer(S)'));
});
}
