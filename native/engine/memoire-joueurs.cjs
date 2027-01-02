'use strict';
// Mémoire des joueurs passés au club du manager (écrans Club > Histoire > Légendes et Anciens et recrues, 07/12/2026).
// Contrats : docs/legendes-contrat.md (model.legendesClub) et docs/devenus-contrat.md (model.devenusClub), assemblés côté
// worker (legendes-club.cjs, devenus-club.cjs) à partir de la projection clubLife.memoireJoueurs ci-dessous.
//
// Le jeu oublie ce qui disparaît : un joueur retraité quitte le Monde, un joueur parti n'a plus de lien avec le club, les
// notes de match basculent à chaque saison. À partir de ce lot, le club garde :
//  - l'identité de chaque joueur passé par son effectif (nom, poste, âge, visage : appearanceId et banque, nation d'un pack) ;
//  - chaque arrivée et chaque départ (saison, semaine, montant réel lu dans le grand livre du club s'il existe, Niveau du
//    joueur au moment du mouvement, origine ou motif, destination) ;
//  - l'effectif de chaque saison terminée (minutes jouées pour le club, Niveau en fin de saison) et le nombre de matchs du
//    club, pour le temps de jeu.
// Relevés : après chaque commande qui peut toucher les clubs (worker, comme roleContrat) et au passage de saison
// (advanceSeason : départs de fin de saison, retraites et fins de contrat, rattachés à la saison qui s'achève). Montants :
// écritures nouvelles du grand livre (S.ledger) depuis le relevé précédent (« Indemnité de transfert », « Libération
// anticipée », « Vente », « Signature », « Prime de pré-contrat » et leurs annulations), gardées en attente jusqu'au
// mouvement du joueur du même nom. Rien n'est inventé : montant inconnu = null.
//
// Rejeu (action-journal.cjs) : une ligne de journal sans la marque `memoireJoueurs` (moteur d'avant) n'écrit rien
// (nativeAncienMemoireJoueurs, worker.cjs). Aucune consommation de hasard, aucune autre écriture que S.memoireJoueurs.
//
// Passages temporaires, jamais des mouvements : un jeune du centre appelé pour un match (espoirLoan) reste au centre ; un
// joueur prêté par le club (academy_loan) reste au club ; un joueur prêté au club ne fait que passer. Les sélections
// nationales ne sortent personne de l'effectif ; les jokers du manager sont de vraies signatures.
// Retraite : seulement quand le jeu la dit (liste des retraités, ou âge de la retraite atteint au passage de saison, gardé
// dans `retraites` car la liste du jeu est courte). Disparu du Monde sans retraite : destination inconnue.
// Sauvegarde (facultative, absente = rien d'enregistré) :
//  S.memoireJoueurs = {version:1, debut, courant:{club, joueurs:[[id, niveau|null, finContrat|null]]}|null,
//   fiches:{id:[nom, poste|null, âge|null, appearanceId|null, banque 1|2|null, nationCode|null]},
//   mouvements:[[saison, club, sens 1|-1, id, semaine, montant|null, niveau|null, motif|null, destination|null]],
//   saisons:[{saison, club, matchs, joueurs:[[id, minutes, niveau|null]]}],
//   frais:[[nom, "A"|"S"|"D", montant, saison]], grand:[signature des 3 dernières écritures], retraites?:[id],
//   debuts?:[[id, moment 1|2|3, saison, semaine, minute|null, pour, contre, adversaire, niveau|null, club]],
//   totaux?:{id:[[saison, matchs, essais, minutes]]} (joueurs formés au club qui ont joué : instantané des notes de match),
//   suivi?:{club:1|0}, faits?:{id:[[genre, saison, semaine, a|null, club]]}, vus?:{id:[blessé 0|1, semaineDébut|null, finContrat|null, prêté 0|1]}}
//  faits (19/12/2026, « Parcours du joueur ») : ce que la carrière ne gardait pas encore, relevé à chaque observation (jamais
//  de tirage) : 1 blessure (a = semaines annoncées), 2 retour de blessure (a = semaines d'absence, null si inconnu), 3
//  prolongation (a = saison de fin du nouveau contrat), 4 départ en prêt (a = club d'accueil), 5 retour de prêt. Un joueur vu
//  pour la première fois n'écrit rien (son état d'avant est inconnu : aucun fait inventé). `vus` = dernier état relevé.
//  Marque de journal `parcoursJoueur` : une ligne d'avant n'écrit rien (rejeu identique).
//  suivi (par club du manager) : 1 = journal actif depuis le premier match officiel de la carrière à ce club ; 0 = carrière ou
//  club commencé avant (aucune « première » inventée : l'histoire d'avant est inconnue ; les totaux restent exacts).
//  debuts (14/12/2026, « Les débuts d'un jeune ») : journal des premiers moments d'un jeune formé au club, un par moment et
//  par joueur : 1 première convocation (dans les 23 d'un match officiel), 2 première titularisation (dans les 15), 3 premier
//  essai (minute lue dans le journal du match). Un joueur n'entre au journal qu'à sa première convocation, quand il n'avait
//  encore aucun match officiel : une carrière d'avant garde donc ses joueurs sans moments (rien d'inventé). Score du point de
//  vue du club, adversaire = index du club, Niveau du jeune à cet instant. Jamais de tirage ; marque de journal `debutsJeune`.
//  motif d'une arrivée : "transfert" | "libre" | "formation" | null ; d'un départ : "vente" | "finContrat" | "retraite" |
//  "depart". destination d'un départ : index du club du Monde, -1 joueur libre, null retraité ou inconnu.
//  (absent du Monde : -1 pour une fin de contrat, sinon null).
// Taille : ≈ 60 à 90 ko de JSON après 20 saisons (tests/devenus-club.cjs la mesure sur 20 saisons simulées).
// Projection : clubLife.memoireJoueurs = {club, saison, semaines, termine, debut, effectif:[[id, niveau, finContrat, saisonRetraite]],
//  fiches:[[id, nom, poste, âge, appearanceId, banque, nationCode]], mouvements:[[saison, sens, id, semaine, montant, niveau,
//  motif, destination]], saisons:[[saison, matchs, [[id, minutes, niveau]]]] (saison en cours provisoire en dernier),
//  partis:[[id, club|-1|null, retraité, Niveau estimé|null]], carrieres:[[id, [[saison, matchs, essais, points]]]],
//  dernierDomicile:{semaine, adversaire, pour, contre, affluence, dernier, minutes:[[id, minutes]]}|null, pretes:[id],
//  pretesNiveaux:[[id, niveau]], centre:[id], debuts:[[id, moment, saison, semaine, minute, pour, contre, adversaire, niveau]], totaux:[[id, saison, matchs, essais, minutes]], suivi:bool} | null ; tuples seulement (la connaissance des joueurs et les portraits du
// worker ne s'y appliquent pas : le Niveau d'un joueur des autres clubs y est déjà réduit à ce que sait le staff).
//  finClub : plus aucun match possible pour le club cette saison ; definitives:[id] : retraites annoncées, sans retour ; brassard : capitaine
//  désigné par le manager, ou null ; managerRevenu : il avait déjà quitté ce club (ses totaux d'avant peuvent manquer).
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const VERSION=1,MAX_FICHES=3000,MAX_MOUVEMENTS=4000,MAX_SAISONS=200,MAX_JOUEURS=150,MAX_FRAIS=40,MAX_TEXTE=180,MINUTES=3,MAX_DEBUTS=600,MAX_FAITS=60;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,vide=false)=>typeof x==='string'&&(vide||x.length>0)&&x.length<=MAX_TEXTE;
 const cles=(o,permises)=>Object.keys(o).every(k=>permises.includes(k));
 const check=(ok,msg)=>{if(!ok)throw Error('Mémoire des joueurs : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 // Ligne de journal d'avant ce lot : rien n'est écrit (rejeu identique).
 const ancien=()=>typeof nativeAncienMemoireJoueurs!=='undefined'&&nativeAncienMemoireJoueurs===true;
 // Ligne de journal d'avant le journal des débuts : aucun moment écrit (rejeu identique).
 // Ligne de journal d'avant le parcours du joueur : aucun fait écrit (rejeu identique).
 const ancienParcours=()=>typeof nativeAncienParcours!=='undefined'&&nativeAncienParcours===true;
 const ancienDebuts=()=>typeof nativeAncienDebuts!=='undefined'&&nativeAncienDebuts===true;
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const roleClub=s=>s.national?.role?.club!==false;
 const actif=s=>!!s&&monde(s)&&roleClub(s)&&Number.isSafeInteger(s.club)&&!!s.clubs?.[s.club];
 const semaine=s=>int(s.worldMode?.week,0,1000)?s.worldMode.week:int(s.round,0,1000)?s.round:0;
 const groupe=s=>(s.clubs?.[s.club]?.players||[]).filter(p=>p&&p.id!=null);
 const prets=s=>[s.v78to81,...Object.values(s.nativeAcademy?.offices||{}).map(o=>o?.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l&&l.season===s.season);
 // Effectif du club : sans les jeunes appelés pour un match ni les joueurs prêtés au club.
 const effectif=s=>{
  const recus=new Set(prets(s).filter(l=>l.to===s.club&&l.from!==s.club).map(l=>String(l.id)));
  return groupe(s).filter(p=>!p.espoirLoan&&!recus.has(String(p.id)));
 };
 // Joueurs du club prêtés, retrouvés dans leur club d'accueil.
 const pretesAilleurs=s=>{
  const out=new Map();
  for(const l of prets(s)){
   if(l.from!==s.club||l.to===s.club)continue;
   const p=(s.clubs?.[l.to]?.players||[]).find(q=>q&&String(q.id)===String(l.id));
   if(p)out.set(String(p.id),p);
  }
  return [...out.values()];
 };
 // Joueurs suivis pour les arrivées et départs.
 const suivis=s=>[...effectif(s),...pretesAilleurs(s)];
 // Jeunes du centre, appelés compris : du club sans être de l'effectif.
 const jeunesDuClub=s=>[...(s.development?.academy||[]),...groupe(s).filter(p=>p.espoirLoan)].filter(p=>p&&p.id!=null);
 const niveau=p=>Number.isFinite(p?.rating)?Math.max(0,Math.min(100,Math.round(p.rating))):null;
 const fin=p=>int(p?.contractEnd,0,1000)?p.contractEnd:null;
 const MOTIFS_ARRIVEE=['transfert','libre','formation'],MOTIFS_DEPART=['vente','finContrat','retraite','depart'];

 function fiche(p){
  return [String(p.name||'').slice(0,MAX_TEXTE),typeof p.pos==='string'&&p.pos.length<=60?p.pos:null,int(p.age,0,120)?p.age:null,
   typeof p.appearanceId==='string'&&p.appearanceId.length>0&&p.appearanceId.length<=MAX_TEXTE?p.appearanceId:null,
   p.appearanceBankVersion===1||p.appearanceBankVersion===2?p.appearanceBankVersion:null,
   typeof p.nationCode==='string'&&/^[A-Z]{2,4}$/.test(p.nationCode)?p.nationCode:null];
 }
 function poserFiche(m,p){
  const id=String(p.id);
  if(!Object.hasOwn(m.fiches,id)&&Object.keys(m.fiches).length>=MAX_FICHES)return;
  m.fiches[id]=fiche(p);
 }
 function assurer(s){
  if(!obj(s.memoireJoueurs)||s.memoireJoueurs.version!==VERSION)s.memoireJoueurs={version:VERSION,debut:s.season,courant:null,fiches:{},mouvements:[],saisons:[],frais:[],grand:[]};
  return s.memoireJoueurs;
 }

 // Grand livre : écritures nouvelles depuis le relevé précédent (S.ledger, plus récente en tête, 100 au plus).
 const signature=e=>(String(e?.title??'')+'|'+String(e?.amount??'')).slice(0,300);
 function nouvellesEcritures(s,m){
  const l=Array.isArray(s.ledger)?s.ledger:[],g=m.grand;
  let n=l.length;
  if(!g.length)n=l.length;
  for(let i=0;i<l.length&&g.length;i++){
   let ok=true;
   for(let k=0;k<g.length&&ok&&i+k<l.length;k++)ok=signature(l[i+k])===g[k];
   if(ok){n=i;break;}
  }
  m.grand=l.slice(0,3).map(signature);
  return l.slice(0,n);
 }
 const FRAIS=[[/^Indemnité de transfert : (.+?) \(arrivée le /,'A'],[/^Libération anticipée(?: négociée)? : (.+)$/,'A'],[/^Signature : (.+)$/,'S'],
  [/^Prime de pré-contrat : (.+)$/,'S'],[/^Vente(?: décidée par le président)? : (.+?)(?: \(départ le [^)]*\))?$/,'D']];
 const ANNULATIONS=[[/^Indemnité rendue : (.+)$/,'A'],[/^Vente annulée : (.+)$/,'D'],[/^Prime de pré-contrat remboursée : (.+)$/,'S']];
 function lireFrais(m,ecritures,saison){
  // Plus ancienne d'abord.
  for(let i=ecritures.length-1;i>=0;i--){
   const e=ecritures[i],t=typeof e?.title==='string'?e.title:'',montant=Math.abs(Math.round(Number(e?.amount)||0));
   let vu=false;
   for(const [re,sens] of FRAIS){const r=re.exec(t);if(r){m.frais.push([r[1].slice(0,MAX_TEXTE),sens,Math.min(montant,1e9),saison]);vu=true;break;}}
   if(vu)continue;
   for(const [re,sens] of ANNULATIONS){const r=re.exec(t);if(r){const k=m.frais.findLastIndex(f=>f[0]===r[1]&&f[1]===sens);if(k>=0)m.frais.splice(k,1);break;}}
  }
  m.frais=m.frais.filter(f=>f[3]>=saison-1).slice(-MAX_FRAIS);
 }
 function prendre(m,nom,sens){
  const k=m.frais.findLastIndex(f=>f[0]===nom&&f[1]===sens);
  if(k<0)return null;
  const montant=m.frais[k][2];m.frais.splice(k,1);return montant;
 }
 // Où est chaque joueur du Monde (club, libre) ; retraités connus du centre de développement.
 function lieux(s){
  const ou=new Map();
  (s.clubs||[]).forEach((c,i)=>{for(const p of c?.players||[])if(p&&p.id!=null)ou.set(String(p.id),{club:i,p});});
  for(const p of [...(s.economy?.freeAgents||[]),...(Array.isArray(s.market)?s.market:[])])if(p&&p.id!=null&&!ou.has(String(p.id)))ou.set(String(p.id),{club:-1,p});
  return ou;
 }
 const retraites=s=>new Set([...(s.development?.retired||[]).map(r=>String(r?.id)),...(s.memoireJoueurs?.retraites||[])]);
 // Avant un passage de saison : âge et âge de retraite des joueurs suivis et des anciens encore dans le Monde.
 function ages(s){
  const out=new Map(),ou=lieux(s),m=s.memoireJoueurs;
  const ids=[...suivis(s).map(p=>String(p.id)),...(m?.mouvements||[]).filter(x=>x[2]===-1).map(x=>x[3])];
  for(const id of ids){const p=ou.get(id)?.p;if(p&&int(p.age,0,120)&&int(p.dev?.retireAge,17,99))out.set(id,[p.age,p.dev.retireAge]);}
  return out;
 }
 // Après : retraités annoncés par le jeu, ou sortis du Monde à l'âge de leur retraite.
 function noterRetraites(s,avant){
  const m=assurer(s),ou=lieux(s),liste=new Set((s.development?.retired||[]).map(r=>String(r?.id))),notes=new Set(m.retraites||[]);
  for(const [id,[age,limite]] of avant)if(liste.has(id)||!ou.has(id)&&age+1>=limite)notes.add(id);
  if(notes.size)m.retraites=[...notes].slice(-MAX_FICHES);
 }
 function pousser(m,ligne){m.mouvements.push(ligne);if(m.mouvements.length>MAX_MOUVEMENTS)m.mouvements.splice(0,m.mouvements.length-MAX_MOUVEMENTS);}

 // Relevé : effectif du club comparé au précédent. `bord` : saison qui s'achève (départs du passage de saison).
 function observerBase(s,bord=null){
  if(!actif(s)||ancien())return false;
  const m=assurer(s);
  const ecritures=m.courant?nouvellesEcritures(s,m):(m.grand=(Array.isArray(s.ledger)?s.ledger:[]).slice(0,3).map(signature),[]);
  if(ecritures.length)lireFrais(m,ecritures,s.season);
  const joueurs=suivis(s),actuel=joueurs.map(p=>[String(p.id),niveau(p),fin(p)]);
  for(const p of groupe(s))if(p.espoirLoan)poserFiche(m,p);
  // Premier relevé ou nouveau club du manager : point de départ, aucun mouvement inventé.
  if(!m.courant||m.courant.club!==s.club){
   for(const p of joueurs)poserFiche(m,p);
   m.courant={club:s.club,joueurs:actuel};
   return true;
  }
  const avant=new Map(m.courant.joueurs.map(j=>[j[0],j])),ici=new Set(actuel.map(j=>j[0]));
  const w=semaine(s);
  for(const p of joueurs){
   const id=String(p.id);
   if(avant.has(id))continue;
   poserFiche(m,p);
   let montant=prendre(m,String(p.name||''),'A'),motif=montant!==null?'transfert':null;
   if(motif===null){const libre=prendre(m,String(p.name||''),'S');if(libre!==null){montant=0;motif='libre';}}
   if(motif===null&&(/^(academy|youth)-/.test(id)||p.trainingOrigin?.clubId===s.club)){montant=0;motif='formation';}
   pousser(m,[s.season,s.club,1,id,w,montant,niveau(p),motif,null]);
  }
  let ou=null,partis=null;
  for(const [id,j] of avant){
   if(ici.has(id))continue;
   ou??=lieux(s);partis??=retraites(s);
   const lieu=ou.get(id)??null,saison=bord??s.season,nom=lieu?String(lieu.p.name||''):m.fiches[id]?.[0]??'';
   if(lieu)poserFiche(m,lieu.p);
   let montant=null,motif;
   if(partis.has(id))motif='retraite';
   else{montant=prendre(m,nom,'D');motif=montant!==null?'vente':j[2]!==null&&j[2]<=saison?'finContrat':'depart';}
   if(motif==='finContrat')montant=0;
   pousser(m,[saison,s.club,-1,id,w,montant,j[1],motif,motif==='retraite'?null:lieu?lieu.club:motif==='finContrat'?-1:null]);
  }
  m.courant.joueurs=actuel;
  return true;
 }
 // Parcours du joueur : faits datés que la mémoire ne gardait pas (blessure, retour, prolongation, prêt). Relevé de l'état de
 // chaque joueur suivi comparé au relevé précédent ; premier relevé d'un joueur = point de départ, aucun fait inventé.
 const GENRES=[1,2,3,4,5];
 function relevePrets(s){
  const out=new Map();
  for(const l of prets(s))if(l.from===s.club&&l.to!==s.club)out.set(String(l.id),l.to);
  return out;
 }
 function observerFaits(s){
  if(!actif(s)||ancien()||ancienParcours())return false;
  const m=assurer(s),w=semaine(s),dehors=relevePrets(s),vus=obj(m.vus)?m.vus:{},faits=obj(m.faits)?m.faits:{},neuf={};
  let ecrit=false;
  const noter=(id,genre,a)=>{
   const l=faits[id]??=[];
   l.push([genre,s.season,w,a,s.club]);if(l.length>MAX_FAITS)l.splice(0,l.length-MAX_FAITS);
   ecrit=true;
  };
  for(const p of suivis(s)){
   const id=String(p.id),blesse=Number(p.injury)>0?1:0,f=fin(p),pret=dehors.has(id)?1:0,avant=vus[id];
   let debut=blesse?w:null;
   if(avant){
    if(!avant[0]&&blesse)noter(id,1,Math.max(1,Math.ceil(Number(p.injury))));
    else if(avant[0]&&!blesse)noter(id,2,int(avant[1],0,1000)&&w>=avant[1]?w-avant[1]:null);
    if(avant[0]&&blesse)debut=avant[1];
    if(avant[2]!==null&&f!==null&&f>avant[2])noter(id,3,f);
    if(!avant[3]&&pret)noter(id,4,dehors.get(id));
    else if(avant[3]&&!pret)noter(id,5,null);
   }
   neuf[id]=[blesse,debut,f,pret];
  }
  if(JSON.stringify(neuf)!==JSON.stringify(vus)||ecrit){
   m.vus=neuf;
   if(Object.keys(faits).length)m.faits=faits;
   ecrit=true;
  }
  return ecrit;
 }
 function observer(s,bord=null){
  const r=observerBase(s,bord);
  observerFaits(s);
  return r;
 }
 // Matchs du club dans l'historique de la saison (toutes compétitions, comme la mémoire du club).
 function matchsDuClub(s,club){
  let n=0;for(const r of Array.isArray(s.history)?s.history:[])if(Array.isArray(r?.pair)&&r.pair.includes(club)&&Array.isArray(r.score))n++;
  return Math.min(n,500);
 }
 // Minutes de chaque joueur pour le club cette saison (détail des notes de match, matchs du club du manager seulement).
 function minutesSaison(s){
  const out=new Map(),st=s.matchNotes;
  if(!obj(st)||st.saison!==s.season||!obj(st.detail))return out;
  for(const [id,lignes] of Object.entries(st.detail)){
   if(!Array.isArray(lignes))continue;
   let t=0;for(const r of lignes)if(Array.isArray(r))t+=Math.max(0,Number(r[MINUTES])|0);
   if(t>0)out.set(id,Math.min(t,100000));
  }
  return out;
 }
 function ligneSaison(s){
  const minutes=minutesSaison(s),out=[];
  for(const p of effectif(s)){const id=String(p.id);out.push([id,minutes.get(id)||0,niveau(p)]);minutes.delete(id);}
  // Joueurs partis en cours de saison : leurs minutes restent ; leur Niveau au départ est celui du mouvement.
  for(const [id,t] of minutes)out.push([id,t,null]);
  return {saison:s.season,club:s.club,matchs:matchsDuClub(s,s.club),joueurs:out.slice(0,MAX_JOUEURS)};
 }
 function noterSaison(s,ligne){
  const m=assurer(s);
  const saisons=m.saisons.filter(x=>!(x.saison===ligne.saison&&x.club===ligne.club));
  saisons.push(ligne);saisons.sort((a,b)=>a.saison-b.saison||a.club-b.club);
  m.saisons=saisons.slice(-MAX_SAISONS);
 }

 // Ce que le staff sait du Niveau d'un joueur des autres clubs : milieu de la dernière fourchette observée (jamais la
 // vraie valeur, player-knowledge.cjs) ; jamais observé = inconnu.
 function estimations(s){
  const out=new Map();
  for(const bloc of Array.isArray(s.playerKnowledge?.records)?s.playerKnowledge.records:[])for(const r of Array.isArray(bloc)?bloc:[])
   if(Array.isArray(r)&&typeof r[0]==='string'&&Number.isFinite(r[7])&&Number.isFinite(r[8]))out.set(r[0],Math.round((r[7]+r[8])/2));
  return out;
 }
 // Saison de retraite annoncée par le jeu (« Retraite prévue à l'issue de la saison », dist/development.js), sans écrire.
 const saisonRetraite=(s,p)=>int(p?.dev?.retireAge,17,99)&&int(p?.age,0,120)?s.season+Math.max(0,p.dev.retireAge-p.age-1):null;
 // Dernier match à domicile joué cette saison et s'il en reste un au calendrier.
 function dernierDomicile(s){
  const club=s.club;let dernier=null;
  for(const r of Array.isArray(s.history)?s.history:[])if(Array.isArray(r?.pair)&&r.pair[0]===club&&r.neutral!==true&&Array.isArray(r.score))dernier=r;
  if(!dernier)return null;
  const joues=new Set((s.history||[]).map(r=>r?.fixtureId));
  const reste=(s.worldMode?.fixtures||[]).some(f=>f&&f.homeId===club&&f.neutral!==true&&!joues.has(f.id));
  return {semaine:int(dernier.week,0,1000)?dernier.week:null,adversaire:Number.isSafeInteger(dernier.pair[1])?dernier.pair[1]:null,
   pour:Number(dernier.score[0])|0,contre:Number(dernier.score[1])|0,affluence:int(dernier.affluence,0,1e6)?dernier.affluence:null,dernier:!reste};
 }
 // Plus aucun match possible pour le club cette saison : tout est joué, le tour où il s'est arrêté est complet (le suivant a donc été
 // mis au calendrier sans lui) et les barrages entre divisions qui pourraient le concerner sont fixés. Dans le doute : non.
 function saisonFinie(s){
  if(s.phase==='ended')return true;
  const w=s.worldMode,fx=w?.fixtures;
  if(!Array.isArray(fx)||s.live&&!s.live.finished)return false;
  const joues=new Set((s.history||[]).map(r=>r?.fixtureId)),siens=fx.filter(f=>f&&(f.homeId===s.club||f.awayId===s.club));
  if(!siens.length||siens.some(f=>!joues.has(f.id)))return false;
  for(const comp of new Set(siens.map(f=>f.competitionId))){
   const phase=siens.filter(f=>f.competitionId===comp).reduce((a,b)=>b.week>=a.week?b:a).phase,etat=w.leagues?.[comp]??w.europe?.[comp];
   if(fx.some(f=>f.competitionId===comp&&f.phase===phase&&!joues.has(f.id)))return false;
   if(etat&&(phase==='league'||phase==='pool')&&!etat.seeds)return false;
  }
  const ligue=Object.keys(w.leagues||{}).find(id=>w.leagues[id]?.members?.includes(s.club));
  if((ligue==='elite'||ligue==='accession')&&!w.access)return false;
  if(w.leagues?.nationale&&(ligue==='accession'||ligue==='nationale')&&!w.nationale)return false;
  if(/^jlo-/.test(ligue||'')&&!w.japan)return false;
  return true;
 }
 // Retraite annoncée (calendrier-mutations.cjs : plus d'achat, de vente ni de pré-contrat), ou saison close : elle ne change plus.
 const definitive=(s,p)=>saisonRetraite(s,p)===s.season&&(s.phase==='ended'||p?.dev?.annonceRetraite===s.season);
 // Débuts d'un jeune (journal des premiers moments). Appelé à la fin d'un match officiel du club (notes de match) avec
 // `vierges` (joueurs du club sans aucun match officiel avant celui-ci) et le journal du match pour la minute de l'essai.
 const MOMENTS=[1,2,3];
 // Formé au club : appelé du centre pour un match, passé par l'académie du club (historique de formation) ou né chez lui.
 function formeAuClub(s,p){
  if(!p)return false;
  const o=p.trainingOrigin;
  return !!p.espoirLoan||/^(academy|youth)-/.test(String(p.id))||o?.clubId===s.club||(Array.isArray(o?.history)&&o.history.some(h=>h?.club===s.club&&h?.phase==='academy'));
 }
 // Les 23 joueurs de la feuille d'un match (convoqués), XV de départ puis remplaçants.
 function feuille23(sh){
  const noms=Array.isArray(sh?.nominated)&&sh.nominated.length?sh.nominated:[...(sh?.initial||[]),...(sh?.bench||[])];
  return noms.filter(x=>x!=null).map(String);
 }
 // Formés au club, sur la feuille de ce match officiel, dont on sait qu'ils n'ont encore marqué aucun essai officiel :
 // {id: âge} ou null. Mêmes règles que `noterDebuts` (rien d'inventé quand l'histoire d'avant est inconnue), sans écrire.
 function sansEssai(s,l,cote){
  if(ancienDebuts()||ancien()||!actif(s)||!l?.sheets?.[cote]||l.pair?.[cote]!==s.club)return null;
  const m=s.memoireJoueurs||{},st=s.matchNotes||{},suivi=m.suivi?.[s.club];
  if(suivi===0||suivi===undefined&&(Object.keys(st.detail||{}).length>0||Object.keys(st.passees||{}).length>0||(m.saisons||[]).length>0))return null;
  const connuJoue=new Set([...(m.saisons||[]).flatMap(l=>l.joueurs.filter(j=>j[1]>0).map(j=>j[0])),...Object.keys(m.totaux||{})]);
  const connus=new Set((m.debuts||[]).filter(d=>d[9]===s.club).map(d=>d[0]+':'+d[1])),ids=new Map(groupe(s).map(p=>[String(p.id),p])),out={};
  for(const id of new Set(feuille23(l.sheets[cote]))){
   const p=ids.get(id);if(!p||connus.has(id+':3')||!formeAuClub(s,p))continue;
   const vierge=!(st.joueurs?.[id]?.s?.[0]>0)&&!(st.passees?.[id]?.length)&&!connuJoue.has(id);
   if(connus.has(id+':1')||vierge)out[id]=p.age;
  }
  return out;
 }
 function noterDebuts(s,l,notes,cote,vierges,journal,avant=false){
  if(ancienDebuts()||ancien()||!actif(s)||!l?.sheets?.[cote]||!(vierges instanceof Set))return false;
  const m=assurer(s),sh=l.sheets[cote],w=semaine(s),adv=Number.isSafeInteger(l.pair?.[1-cote])?l.pair[1-cote]:null;
  const pour=Number(l.score?.[cote])|0,contre=Number(l.score?.[1-cote])|0;
  if(adv===null)return false;
  // Feuille du match : `initial` ne porte que le XV de départ ; les 8 remplaçants sont dans `bench` (qui se vide au fil des
  // changements) et tous les 23 dans `nominated`, figés au coup d'envoi.
  const a23=[...new Set(feuille23(sh))],a15=new Set((sh.initial||[]).slice(0,15).filter(x=>x!=null).map(String));
  const ids=new Map(groupe(s).map(p=>[String(p.id),p]));
  // Carrière commencée avant ce journal : ni convocation ni titularisation ni essai passés ne sont connus, donc aucune
  // « première » n'est inventée (suivi = 0) ; les totaux de saison, eux, restent exacts (lus des notes de match).
  let ecrit=false;
  // Le suivi vaut par club du manager : au nouveau club d'un manager qui change, l'histoire d'avant est inconnue (suivi 0).
  if(!obj(m.suivi))m.suivi={};
  if(m.suivi[s.club]===undefined){m.suivi[s.club]=avant?0:1;ecrit=true;}
  const silence=m.suivi[s.club]===0;
  // Joueurs dont un match officiel est déjà connu : notes de match, bilans, effectif des saisons passées, totaux gardés.
  const connuJoue=new Set([...(m.saisons||[]).flatMap(l=>l.joueurs.filter(j=>j[1]>0).map(j=>j[0])),...Object.keys(m.totaux||{})]);
  const deja=m.debuts||[];
  const connus=new Set(deja.filter(d=>d[9]===s.club).map(d=>d[0]+':'+d[1]));
  const suivis=new Set(deja.filter(d=>d[9]===s.club&&d[1]===1).map(d=>d[0]));
  const pousserDebut=(id,moment,minute,p)=>{
   if((m.debuts?.length||0)>=MAX_DEBUTS)return;
   (m.debuts??=[]).push([id,moment,s.season,w,minute,pour,contre,adv,niveau(p),s.club]);connus.add(id+':'+moment);ecrit=true;
   poserFiche(m,p); // identité gardée : un Espoir appelé puis reparti au centre n'est ni dans l'effectif ni dans les mouvements
  };
  for(const id of a23){
   const p=ids.get(id);
   if(silence||!p||!formeAuClub(s,p))continue;
   // Entrée au journal : première convocation d'un joueur sans match officiel.
   if(!suivis.has(id)){
    if(!vierges.has(id)||connuJoue.has(id))continue;
    pousserDebut(id,1,null,p);suivis.add(id);
   }
   if(a15.has(id)&&!connus.has(id+':2'))pousserDebut(id,2,null,p);
   const n=notes?.joueurs?.[id];
   if(n&&n.essais>0&&!connus.has(id+':3')){
    const e=(Array.isArray(journal)?journal:[]).find(x=>x?.scene?.kind==='try'&&x.scene.actor!=null&&String(x.scene.actor)===id);
    pousserDebut(id,3,int(e?.min,0,200)?e.min:null,p);
   }
  }
  // Totaux de la saison (matchs joués, essais, minutes) de tout joueur formé au club qui a joué : instantané des notes de
  // match (exact depuis le début de la saison), gardé ici car les notes ne portent que l'effectif pro de la saison en cours
  // (un Espoir reparti au centre ou une saison passée y ont disparu).
  const jn=s.matchNotes?.saison===s.season&&obj(s.matchNotes.joueurs)?s.matchNotes.joueurs:{};
  for(const id of a23){
   const n=notes?.joueurs?.[id],j=jn[id]?.s;
   if(!n||!(n.minutes>0)||!Array.isArray(j)||!formeAuClub(s,ids.get(id)))continue;
   const lignes=(m.totaux??={})[id]??=[];
   const r=[s.season,Math.min(500,j[0]|0),Math.min(500,j[3]|0),Math.min(100000,j[2]|0)],k=lignes.findIndex(x=>x[0]===s.season);
   if(k>=0)lignes[k]=r;else lignes.push(r);
   ecrit=true;
  }
  return ecrit;
 }

 function project(){
  const s=etat();
  if(!actif(s))return null;
  const m=obj(s.memoireJoueurs)&&s.memoireJoueurs.version===VERSION?s.memoireJoueurs:null,club=s.club;
  const joueurs=effectif(s);
  const eff=joueurs.map(p=>[String(p.id),niveau(p),fin(p),saisonRetraite(s,p)]);
  const mouvements=(m?.mouvements||[]).filter(x=>x[1]===club).map(x=>[x[0],x[2],x[3],x[4],x[5],x[6],x[7],x[8]]);
  const saisons=(m?.saisons||[]).filter(l=>l.club===club&&l.saison<s.season).map(l=>[l.saison,l.matchs,l.joueurs]);
  const courante=ligneSaison(s);
  saisons.push([s.season,courante.matchs,courante.joueurs]);
  // Identités : joueur encore dans le Monde = ses données du jour ; sinon la fiche gardée.
  const ids=new Set(eff.map(e=>e[0]));
  for(const x of mouvements)ids.add(x[2]);
  for(const l of saisons)for(const j of l[2])ids.add(j[0]);
  for(const d of m?.debuts||[])if(d[9]===club)ids.add(d[0]);
  const ou=lieux(s),partis=retraites(s),connus=estimations(s);
  const jeunes=new Map(jeunesDuClub(s).map(p=>[String(p.id),p]));
  const fiches=[];
  for(const id of ids){
   const p=ou.get(id)?.p??jeunes.get(id),f=p?fiche(p):m?.fiches?.[id];
   if(f)fiches.push([id,...f]);
  }
  // Où sont les joueurs partis : club, libre, retraité ; Niveau tel que le staff le connaît.
  const ici=new Set(eff.map(e=>e[0])),partisIds=new Set(mouvements.filter(x=>x[1]===-1).map(x=>x[2]));
  const lieuxPartis=[];
  for(const id of partisIds){
   if(ici.has(id))continue;
   const lieu=ou.get(id)??null,retraite=partis.has(id);
   lieuxPartis.push([id,retraite?null:lieu?.club??null,retraite,retraite||!lieu?null:connus.get(id)??null]);
  }
  // Joueurs qui partent en fin de saison (retraite annoncée ou fin de contrat) : saison par saison pour le club (mémoire du
  // club, saison en cours comprise) et minutes du dernier match à domicile.
  const sortants=eff.filter(e=>e[3]===s.season||e[2]!==null&&e[2]<=s.season),carrieres=[];
  if(sortants.length){
   const lignes=obj(s.memoireClub)&&Array.isArray(s.memoireClub.saisons)?s.memoireClub.saisons.filter(l=>l.club===club&&l.saison<s.season):[];
   let courant=null;
   try{const d=nativeSystems.domain('memoireClub');courant=d&&typeof d.releve==='function'?d.releve(s):null;}catch(e){courant=null;}
   const toutes=[...lignes,...(courant?[courant]:[])];
   for(const e of sortants){
    const parSaison=[];
    for(const l of toutes){const j=(l.joueurs||[]).find(x=>x[0]===e[0]);if(j)parSaison.push([l.saison,j[2],j[3],j[4]]);}
    carrieres.push([e[0],parSaison]);
   }
  }
  const dom=dernierDomicile(s);
  if(dom){
   const st=s.matchNotes,detail=obj(st)&&st.saison===s.season&&obj(st.detail)?st.detail:{};
   dom.minutes=sortants.map(e=>{
    const l=(Array.isArray(detail[e[0]])?detail[e[0]]:[]).findLast(r=>Array.isArray(r)&&r[0]===dom.semaine&&r[1]===dom.adversaire);
    return [e[0],l?Math.max(0,Number(l[MINUTES])|0):0];
   });
  }
  // Joueurs prêtés par le club cette saison (espoirs-parcours) : hors effectif, mais toujours du club.
  const pretes=prets(s).filter(l=>l.from===club).map(l=>String(l.id));
  const pretesNiveaux=pretesAilleurs(s).map(p=>[String(p.id),niveau(p)]);
  const debuts=(m?.debuts||[]).filter(d=>d[9]===club).map(d=>d.slice(0,9));
  const faits=[];
  for(const [id,l] of Object.entries(m?.faits||{}))for(const f of l)if(f[4]===club)faits.push([id,f[0],f[1],f[2],f[3]]);
  const totaux=[];
  for(const [id,lignes] of Object.entries(m?.totaux||{}))for(const r of lignes)totaux.push([id,...r]);
  // Longueur de la saison en semaines (rail de la fiche, onglet Parcours) : dernière semaine du calendrier du club.
  let semaines=0;for(const f of s.worldMode?.fixtures||[])if(Number.isSafeInteger(f?.week)&&f.week+1>semaines)semaines=f.week+1;
  return {club,saison:s.season,semaines:Math.min(semaines,100),termine:s.phase==='ended',debut:m?.debut??null,pretes,pretesNiveaux,centre:[...jeunes.keys()],effectif:eff,fiches,mouvements,saisons,partis:lieuxPartis,carrieres,dernierDomicile:dom,debuts,totaux,faits,suivi:m?.suivi?.[club]===1,
   finClub:sortants.length>0&&saisonFinie(s),definitives:joueurs.filter(p=>definitive(s,p)).map(p=>String(p.id)),
   brassard:(typeof CDBrassard!=='undefined'?CDBrassard.capitaine(s)?.id:null)!=null?String(CDBrassard.capitaine(s).id):null,
   managerRevenu:(s.managerMobility?.history||[]).some(h=>h?.fromClub===club)};
 }
 function validate(s){
  if(!s||s.memoireJoueurs===undefined)return true;
  const m=s.memoireJoueurs,nbClubs=(s.clubs?.length??1)-1;
  check(obj(m)&&m.version===VERSION&&cles(m,['version','debut','courant','fiches','mouvements','saisons','frais','grand','retraites','debuts','totaux','suivi','faits','vus'])&&int(m.debut,1,s.season),'état invalide');
  check(m.retraites===undefined||Array.isArray(m.retraites)&&m.retraites.length<=MAX_FICHES&&m.retraites.every(x=>texte(x)),'retraites invalides');
  check(m.debuts===undefined||Array.isArray(m.debuts)&&m.debuts.length<=MAX_DEBUTS&&m.debuts.every(d=>Array.isArray(d)&&d.length===10&&texte(d[0])&&MOMENTS.includes(d[1])
   &&int(d[2],1,s.season)&&int(d[3],0,1000)&&(d[4]===null||int(d[4],0,200))&&int(d[5],0,500)&&int(d[6],0,500)&&int(d[7],0,nbClubs)&&(d[8]===null||int(d[8],0,100))&&int(d[9],0,nbClubs)),'débuts invalides');
  check(m.suivi===undefined||obj(m.suivi)&&Object.entries(m.suivi).every(([c,v])=>int(Number(c),0,nbClubs)&&(v===0||v===1)),'suivi des débuts invalide');
  check(m.totaux===undefined||obj(m.totaux)&&Object.keys(m.totaux).length<=MAX_DEBUTS&&Object.entries(m.totaux).every(([id,l])=>texte(id)&&Array.isArray(l)&&l.length<=50
   &&l.every(r=>Array.isArray(r)&&r.length===4&&int(r[0],1,s.season)&&int(r[1],0,500)&&int(r[2],0,500)&&int(r[3],0,100000))),'totaux des débuts invalides');
  check(m.faits===undefined||obj(m.faits)&&Object.keys(m.faits).length<=MAX_FICHES&&Object.entries(m.faits).every(([id,l])=>texte(id)&&Array.isArray(l)&&l.length<=MAX_FAITS
   &&l.every(f=>Array.isArray(f)&&f.length===5&&GENRES.includes(f[0])&&int(f[1],1,s.season)&&int(f[2],0,1000)&&(f[3]===null||int(f[3],0,1000))&&int(f[4],0,nbClubs))),'faits du parcours invalides');
  check(m.vus===undefined||obj(m.vus)&&Object.keys(m.vus).length<=400&&Object.entries(m.vus).every(([id,v])=>texte(id)&&Array.isArray(v)&&v.length===4&&(v[0]===0||v[0]===1)&&(v[1]===null||int(v[1],0,1000))&&(v[2]===null||int(v[2],0,1000))&&(v[3]===0||v[3]===1)),'relevé du parcours invalide');
  const c=m.courant;
  check(c===null||obj(c)&&cles(c,['club','joueurs'])&&int(c.club,0,nbClubs)&&Array.isArray(c.joueurs)&&c.joueurs.length<=400
   &&c.joueurs.every(j=>Array.isArray(j)&&j.length===3&&texte(j[0])&&(j[1]===null||int(j[1],0,100))&&(j[2]===null||int(j[2],0,1000))),'effectif suivi invalide');
  check(obj(m.fiches)&&Object.keys(m.fiches).length<=MAX_FICHES&&Object.entries(m.fiches).every(([id,f])=>texte(id)&&Array.isArray(f)&&f.length===6&&texte(f[0],true)
   &&(f[1]===null||typeof f[1]==='string'&&f[1].length<=60)&&(f[2]===null||int(f[2],0,120))&&(f[3]===null||texte(f[3]))&&[null,1,2].includes(f[4])&&(f[5]===null||typeof f[5]==='string'&&/^[A-Z]{2,4}$/.test(f[5]))),'fiches invalides');
  check(Array.isArray(m.mouvements)&&m.mouvements.length<=MAX_MOUVEMENTS&&m.mouvements.every(x=>Array.isArray(x)&&x.length===9&&int(x[0],1,s.season)&&int(x[1],0,nbClubs)&&(x[2]===1||x[2]===-1)
   &&texte(x[3])&&int(x[4],0,1000)&&(x[5]===null||int(x[5],0,1e9))&&(x[6]===null||int(x[6],0,100))
   &&(x[2]===1?x[7]===null||MOTIFS_ARRIVEE.includes(x[7]):MOTIFS_DEPART.includes(x[7]))&&(x[8]===null||x[2]===-1&&int(x[8],-1,nbClubs))),'mouvements invalides');
  check(Array.isArray(m.saisons)&&m.saisons.length<=MAX_SAISONS,'saisons invalides');
  let avant=0;const vues=new Set();
  for(const l of m.saisons){
   check(obj(l)&&cles(l,['saison','club','matchs','joueurs'])&&int(l.saison,1,s.season-1)&&int(l.club,0,nbClubs)&&int(l.matchs,0,500)&&l.saison>=avant&&!vues.has(l.saison+':'+l.club),'saison invalide');
   avant=l.saison;vues.add(l.saison+':'+l.club);
   check(Array.isArray(l.joueurs)&&l.joueurs.length<=MAX_JOUEURS&&new Set(l.joueurs.map(j=>j?.[0])).size===l.joueurs.length
    &&l.joueurs.every(j=>Array.isArray(j)&&j.length===3&&texte(j[0])&&int(j[1],0,100000)&&(j[2]===null||int(j[2],0,100))),'joueurs d’une saison invalides');
  }
  check(Array.isArray(m.frais)&&m.frais.length<=MAX_FRAIS&&m.frais.every(f=>Array.isArray(f)&&f.length===4&&texte(f[0],true)&&['A','S','D'].includes(f[1])&&int(f[2],0,1e9)&&int(f[3],0,s.season)),'montants en attente invalides');
  check(Array.isArray(m.grand)&&m.grand.length<=3&&m.grand.every(g=>typeof g==='string'&&g.length<=300),'repère du grand livre invalide');
  return true;
 }
 // Passage de saison : relevé et effectif de fin de saison avant, départs de l'intersaison après (rattachés à la saison
 // qui s'achève), écrits seulement si le passage a bien eu lieu.
 function installHooks(){
  if(typeof advanceSeason!=='function'||advanceSeason.__memoireJoueurs)return true;
  const original=advanceSeason;
  const wrapped=function(){
   const s=etat();let ligne=null,avant=null;
   if(s&&!ancien()&&s.phase==='ended'&&!s.live&&actif(s)){try{observer(s);for(const p of effectif(s))poserFiche(s.memoireJoueurs,p);ligne=ligneSaison(s);avant=ages(s);}catch(e){ligne=null;}}
   const prior=s?.season,result=original.apply(this,arguments),t=etat();
   if(ligne&&t&&t.season===prior+1){noterSaison(t,ligne);noterRetraites(t,avant);observer(t,prior);}
   return result;
  };
  Object.assign(wrapped,original);wrapped.__memoireJoueurs=true;advanceSeason=wrapped;
  return true;
 }
 return {feuille23,project,validate,execute(){throw Error('Aucune commande de la mémoire des joueurs.');},installHooks,observe(){return observer(etat());},observer,ligneSaison,dernierDomicile,saisonFinie,noterDebuts,sansEssai,feuille23};
}
module.exports={files,commands,factory};
