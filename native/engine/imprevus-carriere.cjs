'use strict';
// Branchement des imprévus (imprevus.cjs : règles et tirages) dans la carrière : ouverture au bon jour, arrêt de
// « Continuer », fenêtre Traitement (maquette B choisie par Léo le 08/12/2026), effets et suivi en Réception.
//
// Actif seulement avec `S.imprevusVersion===1`, posé à la création d'une carrière de la partie du joueur
// (worker.cjs) : les carrières déjà commencées se rejouent à l'identique (cadrage du 07/12/2026).
// Aucun tirage du moteur : tout vient des empreintes d'imprevus.cjs.
const fs=require('node:fs'),path=require('node:path');
const files=Object.freeze([]),commands=Object.freeze(['imprevu_decider']);
// Les règles (module Node) et leurs valeurs sont injectées telles quelles dans la VM de la carrière.
const prelude=()=>`const CDImprevus=(()=>{const module={exports:{}};const require=()=>(${fs.readFileSync(path.join(__dirname,'imprevus.json'),'utf8')});
 ${fs.readFileSync(path.join(__dirname,'imprevus.cjs'),'utf8').replace(/^'use strict';/,'')}
 return module.exports;})();`;

function factory(){
 const check=(ok,msg)=>{if(!ok)throw Error('Imprévus : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const R=()=>CDImprevus.REGLES;
 // Carrières qui annoncent leur liste (`S.national.annonce` présent, 22/12/2026) : sans club, ces dossiers ne s'ouvrent même plus.
 const actif=s=>CDImprevus.actif(s)&&!(sansClub(s)&&s.national.annonce!==undefined);
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&s.worldMode?.day!==undefined;
 const aujourdhui=s=>CDWorldCareer.calendarToday(s);
 const jours=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/86400000);
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const minutes=h=>Number(h.slice(0,2))*60+Number(h.slice(3,5));
 const heure=m=>String(Math.floor(m/60)).padStart(2,'0')+':'+String(m%60).padStart(2,'0');
 const cinq=m=>Math.round(m/5)*5;
 const duClub=(s,f)=>f.homeId===s.club||f.awayId===s.club;
 const rencontre=(s,id)=>(s.worldMode.fixtures||[]).find(f=>f.id===id&&duClub(s,f))||null;
 const joue=(s,f)=>(s.history||[]).some(r=>r.fixtureId===f.id)||!!(s.live&&Array.isArray(s.live.pair)&&s.live.pair.includes(f.homeId)&&s.live.pair.includes(f.awayId));
 const coupDEnvoi=(s,f)=>{try{const h=nativeWorldSchedule(f,CDWorldCareer.edition(s).registry).kickoffLocal;return /^\d\d:\d\d$/.test(h||'')?h:'15:00';}catch(e){return '15:00';}};
 // Sélectionneur sans club (22/12/2026) : rien du club de fond ne lui est soumis ni ne retient « Continuer » (ses réponses
 // sont refusées : la carrière se figeait). Les dossiers vivent sans lui, réglés par défaut à l'échéance : rejeu identique.
 const sansClub=s=>s?.national?.role?.club===false;
 const attente=s=>actif(s)&&!sansClub(s)?(s.imprevus?.dossiers||[]).find(d=>d.etat==='alerte')||null:null;

 // Textes : le titre de la fenêtre, la cause en pastille, le nom de chaque choix et sa précision.
 const TITRES={gel:{gel:'Terrain gelé',neige:'Pelouse enneigée',givre:'Pelouse givrée'},car:{panne:'Car en panne',accident:'Route coupée',barrage:'Car bloqué',neige:'Car dans la neige'},polemique:{essai_refuse:'Essai refusé',carton_tardif:'Carton contesté',penalite_finale:'Pénalité contestée'}};
 const CAUSES={panne:'Panne mécanique',accident:'Accident sur la route',barrage:'Barrage d’agriculteurs',neige:'Chutes de neige',gel:'Gel annoncé',givre:'Givre annoncé',essai_refuse:'Essai refusé',carton_tardif:'Carton en fin de match',penalite_finale:'Pénalité en fin de match'};
 const CHOIX={
  car:{attendre:['Attendre sur place','Le car reste dans la file'],detour:['Prendre un détour','Route plus longue'],navettes:['Faire venir des navettes','Les joueurs finissent à bord'],demander_delai:['Demander un coup d’envoi plus tard','30 minutes au plus']},
  gel:{bacher:['Bâcher la pelouse','Bâches posées ce soir'],substitution:['Terrain de substitution','Autre pelouse, moins de places'],attendre:['Attendre le matin du match','L’arbitre tranchera'],decaler_heure:['Jouer plus tard dans la journée','Même stade']},
  polemique:{se_taire:['Ne rien dire','Aucun commentaire'],regretter:['Regretter la décision','Ton mesuré'],accuser:['Mettre en cause l’arbitre','Déclaration publique'],saisir_prive:['Saisir l’arbitrage en privé','Dossier vidéo']},
 };
 const ROLES={intendant:'Intendant',directeur:'Directeur sportif',preparateur:'Préparateur',manager_general:'Manager général',attache_presse:'Attaché de presse'};
 const TONS={favorable:'Pour',reserve:'Réservé',defavorable:'Contre'};
 // Jauge à trois barres : [barres, mot].
 const j=(n,mot)=>({n,mot});

 // Un car en panne ne fait ni file ni détour : mêmes choix du moteur, dits autrement.
 const PANNE={attendre:['Attendre le dépanneur','Le car reste sur le bas-côté'],detour:['Louer un car sur place','Les joueurs changent de car']};
 const texteChoix=(d,id)=>(d.cause==='panne'&&PANNE[id])||CHOIX[d.type][id];
 // Estimations montrées avant d'agir : tirées des plages des règles, jamais du résultat qui sera tiré.
 function estimationCar(id,ko){
  const C=R().car,o=C.choix[id],[a,b]=C.retardBrut,plafond=C.presenceAvantMinutes+C.decalageMax;
  const alea=o.alea||0,min=borne(a*(1-(o.gain||0)*(1+alea)),0,plafond),max=borne(b*(1-(o.gain||0)*(1-alea)),0,plafond);
  const presence=minutes(ko)-C.presenceAvantMinutes,moyen=(min+max)/2;
  const temps=C.presenceAvantMinutes-moyen+(o.delai?Math.min(C.decalageMax,Math.max(0,C.echauffementMinutes-(C.presenceAvantMinutes-moyen))):Math.max(0,moyen-C.presenceAvantMinutes));
  const risque=o.delai||max<=C.presenceAvantMinutes?0:borne((max-Math.max(min,C.presenceAvantMinutes))/Math.max(1,max-min),0,1);
  return {arrivee:[heure(cinq(presence+min)),heure(cinq(presence+max))],jauges:[
   temps>=C.echauffementMinutes?j(3,'Complet'):temps>=25?j(2,'Raccourci'):j(1,'Écourté'),
   o.fraicheur<=1?j(3,'Préservée'):o.fraicheur===2?j(2,'Entamée'):j(1,'Très entamée'),
   risque>=.5?j(3,'Élevé'):risque>0?j(2,'Moyen'):j(1,o.delai?'Aucun':'Faible')]};
 }
 function estimationGel(id,expert){
  const o=R().gel.choix[id],dur=expert==='dur';
  const terrain=id==='substitution'?j(3,'Assuré'):!dur?(id==='attendre'?j(2,'Possible'):j(3,'Probable')):id==='bacher'?j(2,'Possible'):j(1,'Peu probable');
  return {jauges:[terrain,id==='substitution'?j(1,'Petite jauge'):dur&&id!=='bacher'?j(2,'Menacé'):j(3,'Au complet')],cout:o.cout};
 }
 function estimationPolemique(id){
  const o=R().polemique.choix[id];
  const vestiaire=o.vestiaire>=2?j(3,'Galvanisé'):o.vestiaire===1?j(2,'Rassuré'):o.vestiaire===0?j(2,'Calme'):j(1,'Frustré');
  const supporters=o.supporters>=2?j(3,'Conquis'):o.supporters===0?j(2,'Neutres'):j(1,'Déçus');
  const presse=o.presse<=-2?j(3,'Tempête'):o.presse>0?j(1,'Apaisée'):j(1,'Silence');
  const risque=o.convocation>=.5?j(3,'Élevé'):o.convocation>0?j(1,'Faible'):j(1,'Aucun');
  return {jauges:[vestiaire,supporters,presse,risque]};
 }
 const COLONNES={
  car:[['Échauffement','vert'],['Fraîcheur','bleu'],['Risque de sanction','rouge']],
  gel:[['Tenue du match','vert'],['Public','rose']],
  polemique:[['Vestiaire','bleu'],['Supporters','rose'],['Presse','violet'],['Risque de sanction','rouge']],
 };

 function vue(s,d){
  const f=rencontre(s,d.fixtureId);if(!f)return null;
  const domicile=f.homeId===s.club,adversaireId=domicile?f.awayId:f.homeId,ko=coupDEnvoi(s,f),today=aujourdhui(s);
  const ordre=CDImprevus.choixStaff(d);
  const out={id:d.id,type:d.type,cause:d.cause,causeLibelle:CAUSES[d.cause],titre:TITRES[d.type][d.cause],date:today,heure:heureArret(s,d),match:d.match,echeance:d.echeance,
   coupDEnvoi:ko,domicile,adversaireId,adversaire:s.clubs[adversaireId]?.name||'',stade:domicile?s.clubs[s.club]?.stadium||'':s.clubs[f.homeId]?.stadium||'',colonnes:COLONNES[d.type].map(([titre,teinte])=>({titre,teinte}))};
  if(d.type==='car'){
   const C=R().car,presence=minutes(ko)-C.presenceAvantMinutes,[a,b]=C.retardBrut,plafond=C.presenceAvantMinutes+C.decalageMax;
   out.presence=heure(presence);out.limite=heure(minutes(ko)+C.decalageMax);out.arrivee=[heure(cinq(presence+Math.min(a,plafond))),heure(cinq(presence+Math.min(b,plafond)))];
  }
  if(d.type==='gel'){
   out.expert=d.faits.expert;
   try{const n=typeof budgetSpectateursMatch==='function'&&budgetActif()&&!budgetFrance()?budgetSpectateursMatch(s.clubs[s.club],f):null;if(Number.isInteger(n))out.spectateurs=Math.round(n/500)*500;}catch(e){}
  }
  if(d.type==='polemique'){
   out.pour=d.faits.pour;out.contre=d.faits.contre;out.minute=d.faits.minuteFait;
   const a=typeof arbitreDuMatch==='function'?arbitreDuMatch(f.id,f.competitionId):null;
   if(a)out.arbitre={nom:a.nom,civilite:a.civilite,femme:a.f===true};
  }
  out.choix=d.choix.map(id=>{
   const e=d.type==='car'?estimationCar(id,ko):d.type==='gel'?estimationGel(id,d.faits.expert):estimationPolemique(id);
   const prix=d.type==='car'?R().car.choix[id].cout:0;
   return {id,libelle:texteChoix(d,id)[0],precision:texteChoix(d,id)[1]+(prix?' · ≈ '+String(prix/1000).replace('.',',')+' k€':''),...e,avis:{role:ROLES[d.avis[id].role],ton:d.avis[id].ton,mot:TONS[d.avis[id].ton]},conseille:id===ordre};
  });
  return out;
 }
 // Heure de l'arrêt (présentation) : le car se bloque sur la route du stade ; l'expert et la presse le matin.
 function heureArret(s,d){
  const f=rencontre(s,d.fixtureId);
  if(d.type==='car'&&f)return heure(Math.max(9*60,minutes(coupDEnvoi(s,f))-R().car.presenceAvantMinutes-35));
  return d.type==='gel'?'11:00':'10:00';
 }
 function arret(s){
  const d=attente(s);if(!d||!monde(s)||!rencontre(s,d.fixtureId))return null;
  return {id:d.id,heure:heureArret(s,d),detail:TITRES[d.type][d.cause]+' · '+(s.clubs[rencontre(s,d.fixtureId).homeId===s.club?rencontre(s,d.fixtureId).awayId:rencontre(s,d.fixtureId).homeId]?.name||'')};
 }

 // ------------------------------------------------------------------ effets
 function effetsPolemique(s,d){
  const r=CDImprevus.effets(s,d.id);if(!r)return;
  const E=R().branchement.polemique;
  if(Number.isFinite(s.morale))s.morale=borne(s.morale+r.vestiaire*E.vestiaire,25,98);
  const p=s.pressRelations;
  if(p){if(Number.isFinite(p.fanTrust))p.fanTrust=borne(p.fanTrust+r.supporters*E.supporters,0,100);if(Number.isFinite(p.mediaTrust))p.mediaTrust=borne(p.mediaTrust+r.presse*E.presse,0,100);}
 }
 const POSTES={bacher:'bâches',substitution:'terrain de substitution',decaler_heure:'horaire décalé',urgence:'frais d’urgence',amende:'amende',detour:'détour',navettes:'navettes',attendre:'attente',demander_delai:'délai',se_taire:'',regretter:'',accuser:'',saisir_prive:''};
 const euros=n=>String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g,' ')+' €';
 // Courrier en Réception (club-mail.cjs), jour même : le résultat puis la facture.
 const message=(d,etape,sujet,texte,signature)=>nativeSystems.domain('clubMail').deposer(S,'imprevu_'+etape,d.id,{sujet,texte,signature,heure:heureSuite(S,d,etape)});
 // Heure du courrier (présentation) : jamais avant ce qu'il raconte (arrivée du car, pelouse jugée à midi).
 function heureSuite(s,d,etape){
  const f=rencontre(s,d.fixtureId),r=CDImprevus.effets(s,d.id);
  const verdict=d.type==='car'&&f?Math.min(23*60,minutes(coupDEnvoi(s,f))-R().car.presenceAvantMinutes+r.retard):d.type==='gel'?12*60:14*60;
  return heure(etape==='verdict'?verdict:d.facture===d.verdict?Math.min(23*60+30,verdict+10):10*60);
 }
 // Verdict : ce qui s'est passé, en faits courts.
 function raconter(s,d){
  const r=CDImprevus.effets(s,d.id),titre=TITRES[d.type][d.cause],parts=[];
  if(d.choisi.parStaff)parts.push('Choix du staff : '+texteChoix(d,d.choisi.id)[0].toLowerCase()+'.');
  if(d.type==='car'){
   const f=rencontre(s,d.fixtureId),ko=f?minutes(coupDEnvoi(s,f)):15*60;
   parts.push('Arrivée au stade à '+heure(ko-R().car.presenceAvantMinutes+r.retard)+'.');
   if(r.coupEnvoiDecale)parts.push('Coup d’envoi à '+heure(ko+r.coupEnvoiDecale)+'.');
   parts.push('Échauffement '+({complet:'complet',ecourte:'écourté',bacle:'bâclé'})[r.echauffement]+'.');
   if(r.convocation)parts.push('La commission de discipline inflige une amende.');
  }else if(d.type==='gel'){
   parts.push(({maintenu:'La pelouse est jouable : match au stade.',substitution:'Match sur le terrain de substitution.',urgence:'Pelouse impraticable à midi : repli en urgence, coup d’envoi retardé.'})[r.issue]);
   if(r.heureDecalee)parts.push('Coup d’envoi décalé dans l’après-midi.');
  }else{
   parts.push(r.convocation?r.instance+' : '+(r.amende?'amende.':'rappel à l’ordre.'):'Aucune suite disciplinaire.');
   if(r.reconnaissance)parts.push('L’arbitrage reconnaît une erreur.');
  }
  message(d,'verdict',titre,parts.join(' '),d.type!=='polemique'?'L’intendant':r.convocation?r.instance:'L’attaché de presse');
 }
 function payer(s,d){
  const r=CDImprevus.effets(s,d.id);
  if(!r||!rencontre(s,d.fixtureId)||typeof ledgerEntry!=='function')return;
  for(const l of r.facture)ledgerEntry('Imprévu · '+(POSTES[l.poste]||TITRES[d.type][d.cause].toLowerCase()),-l.montant);
  message(d,'facture',TITRES[d.type][d.cause]+' : la facture',r.facture.map(l=>{const p=POSTES[l.poste]||'frais';return p[0].toUpperCase()+p.slice(1)+' '+euros(l.montant);}).join(' · '),'L’intendant');
 }
 function appliquer(s,evenements){
  for(const e of evenements){
   const d=s.imprevus.dossiers.find(x=>x.id===e.id);if(!d)continue;
   if(e.etape==='decision'&&d.type==='polemique')effetsPolemique(s,d);
   else if(e.etape==='verdict')raconter(s,d);
   else if(e.etape==='facture')payer(s,d);
  }
 }
 // Fraîcheur entamée au coup d'envoi (car) : les 23 de la feuille.
 function avantMatch(s){
  if(!actif(s)||!monde(s)||!s.imprevus)return;
  const f=CDWorldCareer.userFixture(s);if(!f)return;
  const E=R().branchement.car,feuille=new Set([...(s.lineup||[]),...(s.reserves||[])]);
  for(const x of CDImprevus.avantCoupEnvoi(s,f.id)){
   if(x.type!=='car'||!x.effets)continue;
   const perte=x.effets.fraicheur*E.fraicheur+(E.echauffement[x.effets.echauffement]||0);
   for(const p of s.clubs[s.club].players)if(feuille.has(p.id)&&Number.isFinite(p.condition))p.condition=Math.max(E.plancher,p.condition-perte);
  }
 }

 // ------------------------------------------------------------------ polémique : le fait tardif du match perdu
 function releverFait(s){
  const l=s.live;if(!l||!l.finished||!Array.isArray(l.pair)||!Array.isArray(l.score)||!Array.isArray(l.events))return;
  const f=(s.worldMode.fixtures||[]).find(f=>duClub(s,f)&&l.pair.includes(f.homeId)&&l.pair.includes(f.awayId)&&f.date<=aujourdhui(s)&&jours(f.date,aujourdhui(s))<=1);
  if(!f||s.imprevusFait?.fixtureId===f.id)return;
  const i=l.pair.indexOf(s.club),P=R().frequences.polemique,ecart=l.score[1-i]-l.score[i];
  if(!(ecart>=1&&ecart<=P.ecartMax))return;
  const nous=s.clubs[s.club],adv=s.clubs[l.pair[1-i]],noms=nous.players.map(p=>p.name);
  let fait=null;
  for(const e of l.events){
   if(!(e.min>=P.minuteTardive)||typeof e.text!=='string')continue;
   if(e.type==='card'&&/^Carton /.test(e.text)&&noms.some(n=>e.text.includes('pour '+n+' ')||e.text.includes('pour '+n+':')))fait={minute:e.min,cause:'carton_tardif'};
   else if(e.type==='goal'&&e.text.includes('('+adv.abbr+')')&&e.text.includes('Pénalité réussie'))fait={minute:e.min,cause:'penalite_finale'};
  }
  if(fait)s.imprevusFait={fixtureId:f.id,date:f.date,pour:l.score[i],contre:l.score[1-i],minute:Math.min(120,Math.round(fait.minute)),cause:fait.cause};
 }

 function tirages(s){
  const today=aujourdhui(s);
  for(const f of s.worldMode.fixtures||[]){
   if(!duClub(s,f)||typeof f.date!=='string')continue;
   const dans=jours(today,f.date);
   if(dans>=1&&dans<=R().gel.alerteJoursAvant&&!joue(s,f))CDImprevus.tirer(s,'gel',{fixture:f},today);
   if(dans===0&&!joue(s,f))CDImprevus.tirer(s,'car',{fixture:f},today);
  }
  const x=s.imprevusFait,f=x&&rencontre(s,x.fixtureId);
  if(f)CDImprevus.tirer(s,'polemique',{fixture:f,pour:x.pour,contre:x.contre,minuteFait:x.minute,cause:x.cause},today);
 }
 // Après chaque commande : suites à leur date, puis ouverture éventuelle.
 function observe(){
  const s=etat();
  if(!s||!actif(s)||!monde(s)||s.phase==='ended'||s.renvoi?.depart||s.renvoi?.fin)return;
  const today=aujourdhui(s);
  releverFait(s);
  appliquer(s,CDImprevus.avancer(s,today));
  tirages(s);
 }
 function execute(command,payload){
  const s=etat();
  check(command==='imprevu_decider'&&actif(s)&&monde(s),'décision indisponible');
  check(!!payload&&Object.keys(payload).every(k=>k==='id'||k==='choix')&&typeof payload.id==='string'&&typeof payload.choix==='string','décision invalide');
  const d=CDImprevus.decider(s,payload.id,payload.choix,aujourdhui(s));
  if(d.type==='polemique')effetsPolemique(s,d);
  return {id:d.id,choix:payload.choix};
 }
 function project(){
  const s=etat();if(!s||!actif(s)||!monde(s)||sansClub(s))return null;
  const d=attente(s);
  return {attente:d?vue(s,d):null,suivi:CDImprevus.vue(s).dossiers};
 }
 function validate(state){
  CDImprevus.valider(state);
  const x=state?.imprevusFait;
  if(x===undefined)return true;
  check(state.imprevusVersion===1&&!!x&&Object.keys(x).length===6&&typeof x.fixtureId==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x.date)&&Number.isInteger(x.pour)&&Number.isInteger(x.contre)&&Number.isInteger(x.minute)&&['essai_refuse','carton_tardif','penalite_finale'].includes(x.cause),'fait de match invalide');
  return true;
 }
 function installHooks(){
  // Coup d'envoi : à la création de la rencontre du club (après la séance, faite le jour même ou avant).
  const creer=createRugbyMatch;
  createRugbyMatch=function(pair,legacy=null,automated=false,preparation=null){
   if(!legacy&&!automated&&pair?.includes(etat()?.club))avantMatch(etat());
   return creer.call(this,pair,legacy,automated,preparation);
  };
 }
 // Gel : affluence et recette de la rencontre suivent le terrain choisi (club-budget.cjs, budgetSpectateurs).
 function billetterie(s,c,f,n){
  if(!actif(s)||c?.id!==s.club||!Number.isFinite(n))return n;
  const d=(s.imprevus?.dossiers||[]).find(d=>d.type==='gel'&&d.saison===s.season&&d.fixtureId===(f.id??f.fixtureId));
  return d?.resultat?Math.round(n*d.resultat.billetterie):n;
 }
 return {project,validate,execute,installHooks,observe,arret,billetterie};
}
module.exports={files,commands,factory,get prelude(){return prelude();}};
