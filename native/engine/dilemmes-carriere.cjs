'use strict';
// Branchement des dilemmes de gestion (dilemmes.cjs : règles et tirages) dans la carrière : ouverture selon la situation
// du club, arrêt de « Continuer » à l'ouverture, effets sur les jauges et les joueurs, suites par courrier en Réception.
//
// Actif seulement avec `S.dilemmesVersion===1`, posé à la création d'une carrière (marque de journal `dilemmes`,
// worker.cjs) : les carrières déjà commencées se rejouent à l'identique. Aucun tirage du flux aléatoire du moteur.
const fs=require('node:fs'),path=require('node:path');
const files=Object.freeze([]),commands=Object.freeze(['dilemme_decider','dilemme_revenir']);
// Les règles (module Node) et leurs valeurs sont injectées telles quelles dans la VM de la carrière.
const prelude=()=>`const CDDilemmes=(()=>{const module={exports:{}};const require=()=>(${fs.readFileSync(path.join(__dirname,'dilemmes.json'),'utf8')});
 ${fs.readFileSync(path.join(__dirname,'dilemmes.cjs'),'utf8').replace(/^'use strict';/,'')}
 return module.exports;})();`;

function factory(){
 const check=(ok,msg)=>{if(!ok)throw Error('Dilemmes : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 // Carrières qui annoncent leur liste (`S.national.annonce` présent, 22/12/2026) : sans club, ces dossiers ne s'ouvrent même plus.
 const actif=s=>CDDilemmes.actif(s)&&!(sansClub(s)&&s.national.annonce!==undefined);
 // Sélectionneur sans club (22/12/2026) : rien du club de fond ne lui est soumis ni ne retient « Continuer » (ses réponses
 // sont refusées : la carrière se figeait). Les dossiers vivent sans lui, réglés par défaut à l'échéance : rejeu identique.
 const sansClub=s=>s?.national?.role?.club===false;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&s.worldMode?.day!==undefined;
 const aujourdhui=s=>CDWorldCareer.calendarToday(s);
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x));
 const joueurDe=(s,a)=>a?(s.clubs[s.club]?.players||[]).find(p=>p.id===a.id)||null:null;
 const cibles=(s,k)=>{
  const L=s.clubs[s.club]?.players||[];
  if(k==='jeunes')return L.filter(p=>(Number(p.age)||0)<=21);
  if(k==='cadres')return [...L].sort((a,b)=>(b.rating||0)-(a.rating||0)).slice(0,8);
  return L;
 };
 // Joueurs dont la satisfaction a bougé pendant la commande en cours (voir observe).
 const touches=new Set();
 function champ(s,p,nom,v,zero){
  if(!p)return;
  if(nom==='condition'&&Number.isFinite(p.condition))p.condition=borne(p.condition+v,30,100);
  else if(nom==='injury'){p.injury=zero?0:Math.max(0,(Number(p.injury)||0)+v);}
  else if(nom==='satisfaction'){
   const st=typeof ensureSatisfaction==='function'?ensureSatisfaction(p):p.satisfaction;
   if(st&&Number.isFinite(st.score)){st.score=borne(st.score+v,0,100);touches.add(st);}
  }
 }
 // Effets d'une étape : jauges du club, joueurs concernés, caisse. Jamais de valeur lue par l'écran.
 function appliquer(s,d,effets){
  const titre=CDDilemmes.REGLES.modeles.find(m=>m.id===d.modele).titre;
  for(const e of effets){
   if(e.k==='cash'){const n=CDDilemmes.montant(s,e.sem);if(n&&typeof ledgerEntry==='function')ledgerEntry('Dilemme · '+titre,n);}
   else if(e.k==='vestiaire'){if(Number.isFinite(s.morale))s.morale=borne(s.morale+e.v,25,98);}
   else if(e.k==='supporters'){const p=s.pressRelations;if(p&&Number.isFinite(p.fanTrust))p.fanTrust=borne(p.fanTrust+e.v,0,100);}
   else if(e.k==='presse'){const p=s.pressRelations;if(p&&Number.isFinite(p.mediaTrust))p.mediaTrust=borne(p.mediaTrust+e.v,0,100);}
   else if(e.k==='conseil'){const p=s.pressRelations;if(p&&Number.isFinite(p.boardPressure))p.boardPressure=borne(p.boardPressure+e.v,0,100);}
   else if(e.k==='joueur')champ(s,joueurDe(s,d.acteurs.joueur),e.champ,e.v,e.zero);
   else if(e.k==='autre')champ(s,joueurDe(s,d.acteurs.autre),e.champ,e.v,e.zero);
   else if(e.k==='jeunes'||e.k==='cadres'||e.k==='groupe')for(const p of cibles(s,e.k))champ(s,p,e.champ,e.v,false);
   else if(e.k==='contrat'){const p=joueurDe(s,d.acteurs[e.who]);if(p){p.contractEnd=(Number(p.contractEnd)||s.season)+e.annees;if(p.roleContrat&&Number.isFinite(p.roleContrat.fin))p.roleContrat.fin+=e.annees;}}
  }
 }
 const courrier=(d,cle,sujet,texte,signature)=>nativeSystems.domain('clubMail').deposer(S,'dilemme_suite',d.id+':'+cle,{sujet,texte,signature});
 function appliquerEvenements(s,evs){
  evs.forEach((ev,n)=>{
   const d=CDDilemmes.REGLES&&(s.dilemmes.dossiers.find(x=>x.id===ev.id));if(!d)return;
   appliquer(s,d,ev.effets);
   if(ev.etape==='suite'&&ev.courrier)courrier(d,'suite-'+ev.courrier.date+'-'+n,ev.courrier.sujet,ev.courrier.texte,ev.courrier.signature);
   else if(ev.etape==='engage'&&d.choisi?.parDefaut){
    const o=d.choisi&&CDDilemmes.REGLES.modeles.find(m=>m.id===d.modele).options.find(x=>x.id===d.choisi.id);
    courrier(d,'defaut',CDDilemmes.REGLES.modeles.find(m=>m.id===d.modele).titre,'Sans réponse à l’échéance : '+CDDilemmes.texte(d,o.libelle).toLowerCase()+'.','Le directeur général');
   }
  });
 }
 // Après chaque commande, décision comprise : satisfaction ramenée à la plage de la sauvegarde (20-95, dist/saves.js). À la
 // fin seulement, pas à chaque effet : une valeur qui revient dans la plage garde son résultat, donc son rejeu.
 function observe(){
  try{ouvrirEtSuivre();}
  finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}
 }
 // Suites à leur date, puis ouverture éventuelle du jour.
 function ouvrirEtSuivre(){
  const s=etat();
  if(!s||!actif(s)||!monde(s)||s.phase==='ended')return;
  // Avant-saison : son calendrier est à part (CDPreseason), celui du monde ne bouge pas : jamais de dilemme ni d'échéance tant qu'elle dure.
  if(typeof CDPreseason!=='undefined'&&CDPreseason.pending(s))return;
  const today=aujourdhui(s);
  appliquerEvenements(s,CDDilemmes.avancer(s,today));
  // Un imprévu en attente garde la main : jamais deux décisions à la fois.
  if((s.imprevus?.dossiers||[]).some(d=>d.etat==='alerte'))return;
  // Départ la veille (S.dilemmesApresMatch, posé à la création) : rien avant le premier match ; celui-ci joué, le dilemme
  // arrive au premier jour où la situation en justifie un (sans tirage de jour), puis le rythme ordinaire reprend.
  if(s.dilemmesApresMatch!==1){CDDilemmes.tirer(s,today);return;}
  if(!(s.history||[]).some(r=>r.pair?.includes(s.club)))return;
  if(CDDilemmes.tirer(s,today,true))delete s.dilemmesApresMatch;
 }
 function execute(command,payload){
  const s=etat();
  check((command==='dilemme_decider'||command==='dilemme_revenir')&&actif(s)&&monde(s),'décision indisponible');
  check(!!payload&&Object.keys(payload).every(k=>k==='id'||k==='choix')&&typeof payload.id==='string'&&typeof payload.choix==='string','décision invalide');
  const today=aujourdhui(s);
  const evs=command==='dilemme_decider'?CDDilemmes.decider(s,payload.id,payload.choix,today):CDDilemmes.revenir(s,payload.id,payload.choix,today);
  appliquerEvenements(s,evs);
  return {id:payload.id,choix:payload.choix};
 }
 // Arrêt de « Continuer » : une seule fois, à l'ouverture.
 function arret(s){
  if(!actif(s)||!monde(s)||sansClub(s))return null;
  const d=CDDilemmes.ouvert(s);
  if(!d||d.etat!=='ouvert')return null;
  return {id:d.id,detail:CDDilemmes.REGLES.modeles.find(m=>m.id===d.modele).titre};
 }
 function project(){
  const s=etat();if(!s||!actif(s)||!monde(s)||sansClub(s))return null;
  return CDDilemmes.vue(s);
 }
 function validate(state){CDDilemmes.valider(state);return true;}
 function installHooks(){}
 return {project,validate,execute,installHooks,observe,arret};
}
module.exports={files,commands,factory,get prelude(){return prelude();}};
