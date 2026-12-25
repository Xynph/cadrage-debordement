'use strict';
const files=Object.freeze([]),commands=Object.freeze(['doublon_relais','doublon_staff','doublon_retour','doublon_garder']);
// Semaine de doublon : règles du moteur (cadrage du 07/12/2026, prompts/CADRAGE-doublon-20261207.md). Aucun écran ici.
//  - absents du club du manager pour la prochaine journée de championnat jouée pendant une fenêtre internationale, poste
//    par poste : relais proposé et autres choix ; un choix (ou « Choix du staff ») est posé sur la feuille la semaine du
//    match, comme les plans en attente des doublons (doublons.cjs, applyPending) : la feuille sert aussi aux matchs d'ici là ;
//  - arrêt obligatoire : dès qu'un titulaire (XV type) manque et tant que la semaine n'est pas traitée ; au retour,
//    seulement si un international revient blessé ;
//  - bilan de retour : minutes jouées en sélection (recalculées à l'identique de international-native.cjs,
//    minutesSelection), état (frais, entamé, usé, blessé), choix XV / banc / repos, jamais imposé ;
//  - blessure « en sélection » : notée par international-native.cjs (effetsSelections) après le tirage, sans le toucher ;
//    information lue par le joker médical (pas refait ici) ;
//  - liste des 33 : crédit de 2 feuilles JIFF par joueur JIFF de la liste, compté quand il souffle (absent de la feuille,
//    apte et disponible), comme le règlement LNR du 08/07/2026 (lecture prudente : voir REGLES.creditJiff).
// Hors de ce module : les 14 joueurs rendus le mercredi, le crédit de plafond par international.
//
// RIEN N'EST ACTIF EN JEU (décision du directeur, 07/12/2026) tant qu'aucun écran ne permet de répondre : tout passe par la
// marque de journal `semaineDoublon` (worker.cjs, `nativeSemaineDoublon`) que le jeu n'écrit pas encore ; seuls les tests
// l'activent (option du moteur `semaineDoublon:true`). Sans elle : aucune écriture dans S, aucun arrêt, aucun crédit,
// projection { available:false } ; les carrières existantes se rejouent à l'identique.
// Sauvegarde (créée seulement marque active) : S.semaineDoublon = {version:1, relais:[{fixtureId, slot, playerId,
// sortant}], traites:{fixtureId:'staff'|'main'}, retours:{clé:choix}, blessures:{id:{fixtureId, nation, date, semaines}},
// jiff:{season, used:{id:n}}}.
function factory(){
 // Réglages en un seul endroit : les questions ouvertes du cadrage suivent sa recommandation, faciles à changer ici.
 const REGLES=Object.freeze({
  version:1,
  // Arrêt obligatoire à l'aller : au moins ce nombre de titulaires du XV type absents ; horizon du courrier (jours).
  arretTitulaires:1,horizonJours:7,
  // Au retour : l'arrêt n'a lieu que si un international revient blessé (false : à chaque retour).
  retourBloqueSeulementSiBlesse:true,
  // Retours montrés pendant ce nombre de jours après la fin du rassemblement (comme international-availability.cjs).
  retourJours:6,
  // Autres choix proposés en plus du relais, par poste.
  autresChoix:3,
  // État au retour d'après la condition : frais au-dessus de `frais`, entamé au-dessus de `entame`, usé sinon ; blessé
  // dès qu'une blessure court.
  etat:Object.freeze({frais:85,entame:65}),
  // Liste des 33 : feuilles JIFF créditées par joueur JIFF de la liste et par saison (LNR, comité du 08/07/2026).
  creditJiff:2,
  // « Les jeunes » : âge au plus ; relais montrés au retour.
  jeuneAge:23,relaisRetour:4,
  relaisMax:40,blessuresMax:40,retoursMax:80
 });
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const int=(n,a,b)=>Number.isSafeInteger(n)&&n>=a&&n<=b;
 const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_./-]{1,180}$/.test(x);
 const date=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const check=(yes,message)=>{if(!yes)throw Error('Semaine de doublon : '+message+'.');};
 const state=()=>typeof S==='undefined'?null:S;
 const marque=()=>typeof nativeSemaineDoublon!=='undefined'&&nativeSemaineDoublon===true;
 const worldOn=s=>!!s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const actif=s=>marque()&&worldOn(s)&&s.national?.role?.club!==false&&!!s.clubs?.[s.club];
 const shift=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
 const niveau=p=>typeof niveauMatch==='function'?niveauMatch(p):p.rating||0;
 const eligibleAt=(p,slot)=>slot<15?(typeof slotEligible==='function'?slotEligible(p,slot):true):(typeof benchEligible==='function'?benchEligible(p,slot-15):true);
 const released=(s,p,d)=>!!d&&typeof CDWorldCareer.clubReleaseOn==='function'&&!!CDWorldCareer.clubReleaseOn(s,p.id,d);
 const apte=(s,p,d)=>!!p&&!(Number(p.injury)>0)&&!(Number(p.suspension)>0)&&!released(s,p,d)&&(typeof clubMatchEligible!=='function'||clubMatchEligible(p));
 // Choix à la main : la première ligne et le banc gardent leurs règles ; ailleurs le manager reste libre.
 const posable=(p,slot)=>slot>=3&&slot<15?true:eligibleAt(p,slot);
 const nextFixture=s=>{try{return CDWorldCareer.userFixture(s);}catch(e){return null;}};
 const today=s=>{try{const d=typeof CDWorldCareer.calendarToday==='function'?CDWorldCareer.calendarToday(s):null;return date(d)?d:null;}catch(e){return null;}};
 const played=(s,fid)=>(s.history||[]).some(r=>r.fixtureId===fid);
 // Prochaine rencontre du club, même quand la semaine en cours n'en a pas.
 const prochaineDate=s=>nextFixture(s)?.date??(s.worldMode?.fixtures||[]).filter(z=>(z.homeId===s.club||z.awayId===s.club)&&z.date>=today(s)&&!played(s,z.id)).map(z=>z.date).sort()[0]??today(s);
 const sheet=s=>(s.lineup||[]).concat(s.reserves||[]);
 const setSlot=(s,slot,pid)=>{if(slot<15)s.lineup[slot]=pid;else s.reserves[slot-15]=pid;};
 function ensure(s){
  if(!object(s.semaineDoublon))s.semaineDoublon={version:1,relais:[],traites:{},retours:{},blessures:{},jiff:{season:s.season,used:{}}};
  return s.semaineDoublon;
 }
 const st=s=>object(s.semaineDoublon)?s.semaineDoublon:null;

 // ------------------------------------------------------------------ aller : absents et relais
 function xvType(club){
  const taken=new Set(),xv=[];
  // Au poste (naturalSlot) et non eligibleAt, qui admet tout joueur partout hors première ligne : la 3e ligne star et le centre
  // partis en sélection étaient dits titulaires en 5 et en 4, et le relais proposé était un 2e ligne (saison jouée du 25/12/2026).
  // Faute de joueur au poste : le meilleur à ce poste. Une ligne de journal sans la marque `doublonPostes` garde l'ancien XV type.
  const ancien=globalThis.nativeAncienDoublonPostes===true||typeof naturalSlot!=='function';
  for(let slot=0;slot<15;slot++){
   const libres=club.players.filter(p=>!p.injury&&!(Number(p.suspension)>0)&&!taken.has(p.id)&&eligibleAt(p,slot)).sort((a,b)=>niveau(b)-niveau(a)||(a.id<b.id?-1:1));
   const best=ancien?libres[0]:libres.find(p=>naturalSlot(p,slot))??[...libres].sort(parNote(slot))[0];
   xv.push(best?best.id:null);if(best)taken.add(best.id);
  }
  return xv;
 }
 // Journée de championnat du club du manager pendant une fenêtre internationale, dans l'horizon du courrier.
 function doublonFixture(s){
  const f=nextFixture(s);
  if(!f||f.phase!=='league'||played(s,f.id))return null;
  const t=today(s);
  if(t&&shift(t,REGLES.horizonJours)<f.date)return null;
  return f;
 }
 // Absents (convoqués, sans blessure) d'une rencontre : place sur la feuille (ou dans le XV type), relais et autres choix.
 function absents(s,f){
  const club=s.clubs[s.club],gone=club.players.filter(p=>!(Number(p.injury)>0)&&released(s,p,f.date));
  if(!gone.length)return {titulaires:0,joueurs:[]};
  const xv=xvType(club),slots=sheet(s);
  const relais=(st(s)?.relais||[]).filter(r=>r.fixtureId===f.id);
  const pris=new Set([...slots.filter(pid=>pid&&!gone.some(g=>g.id===pid)),...relais.map(r=>r.playerId)]);
  const liste=listeElite(s);
  const rows=gone.map(p=>{
   const surFeuille=slots.indexOf(p.id),dansXv=xv.indexOf(p.id),choisi=relais.find(r=>r.sortant===p.id)||null;
   const slot=choisi?choisi.slot:surFeuille>=0?surFeuille:dansXv>=0?dansXv:null;
   const camp=CDWorldCareer.clubReleaseOn(s,p.id,f.date);
   return {id:p.id,name:p.name,pos:p.pos,titulaire:dansXv>=0,slot,surFeuille:surFeuille>=0,choisi:choisi?choisi.playerId:null,
    nation:camp?.nation??null,retour:date(camp?.through)?shift(camp.through,1):null,liste33:liste.has(p.id)};
  }).sort((a,b)=>(a.slot??99)-(b.slot??99)||(a.id<b.id?-1:1));
  for(const row of rows){
   row.propose=null;row.autres=[];row.eligibles=row.slot===null?[]:optionsPour(s,f,row.slot,new Set()).filter(q=>auPoste(q,row.slot)).map(q=>q.id);
   if(row.slot===null||row.choisi)continue;
   const options=optionsPour(s,f,row.slot,pris);
   if(options.length){row.propose=options[0].id;pris.add(options[0].id);}
   row.autres=options.slice(1,1+REGLES.autresChoix).map(q=>q.id);
  }
  return {titulaires:rows.filter(r=>r.titulaire).length,joueurs:rows};
 }
 // Au poste : même famille que le maillot, ou presque aussi bon à ce poste qu'au sien. Hors du XV (banc), les règles du
 // banc suffisent. Le staff ne sort de cette liste que faute de joueur, d'abord dans la même moitié (avants, arrières).
 const famille=slot=>slot<15&&typeof FAMILIES!=='undefined'?FAMILIES[slot]:null;
 const noteAu=(p,slot)=>slot<15&&typeof noteAuPoste==='function'?noteAuPoste(p,slot):niveau(p);
 const auPoste=(p,slot)=>famille(slot)===null||p.fam===famille(slot)||noteAu(p,slot)>=.9*niveau(p);
 // Le spécialiste d'abord (un arrière en 15), puis qui tient le poste, puis la même moitié.
 // Banc (maillots 19 à 23) : 2e ligne, 3e ligne, demi de mêlée, charnière ou arrière, trois-quarts.
 const BANC=[p=>p.fam===2,p=>p.fam===3,p=>p.fam===4,p=>p.fam>=4,p=>p.fam>=6];
 const naturel=(p,slot)=>slot<15?famille(slot)===null||p.fam===famille(slot):slot<18||BANC[slot-18](p);
 const avant=slot=>slot<15?slot<8:slot<20;
 const rangPoste=(p,slot)=>naturel(p,slot)?0:slot<15&&auPoste(p,slot)?1:avant(slot)===(p.fam<4)?2:3;
 const parNote=slot=>(a,b)=>noteAu(b,slot)-noteAu(a,slot)||(a.id<b.id?-1:1);
 const optionsPour=(s,f,slot,pris,tri)=>s.clubs[s.club].players.filter(q=>!pris.has(q.id)&&(q.age||18)>=18&&apte(s,q,f.date)&&eligibleAt(q,slot)).sort((a,b)=>rangPoste(a,slot)-rangPoste(b,slot)||(tri?tri(slot):parNote(slot))(a,b));
 const listeElite=s=>{const D=typeof nativeSystems!=='undefined'?nativeSystems.domain('doublons'):null;try{return D&&D.idSet?D.idSet(s):new Set();}catch(e){return new Set();}};
 const etatCondition=p=>Number.isFinite(p.condition)?p.condition:100;

 const TRIS=Object.freeze({
  staff:parNote,
  frais:slot=>(a,b)=>etatCondition(b)-etatCondition(a)||parNote(slot)(a,b),
  jeunes:slot=>(a,b)=>Number((b.age||18)<=REGLES.jeuneAge)-Number((a.age||18)<=REGLES.jeuneAge)||parNote(slot)(a,b)
 });
 // « Staff », « Les plus frais », « Les jeunes » : un clic redistribue toutes les places des absents.
 function repartir(s,f,a,mode){
  const gone=new Set(a.joueurs.map(r=>r.id)),slots=sheet(s),places=a.joueurs.filter(r=>r.slot!==null);
  const x=ensure(s);x.relais=x.relais.filter(r=>r.fixtureId!==f.id);
  // Titulaires présents : ils restent. Un remplaçant peut monter au XV s'il est le meilleur choix.
  const aRemplir=new Set(places.map(r=>r.slot)),reste=(pid,k)=>pid&&!aRemplir.has(k)&&!gone.has(pid);
  const pris=new Set(slots.filter((pid,k)=>k<15&&reste(pid,k))),banc=slots.filter((pid,k)=>k>=15&&reste(pid,k));
  const faits=new Set();
  const poser=(row,exclus,filtre)=>{
   if(faits.has(row.id))return;
   const best=optionsPour(s,f,row.slot,exclus,TRIS[mode]).find(filtre);
   if(!best)return;
   faits.add(row.id);pris.add(best.id);relais(s,f,row.slot,best.id,row.id);
  };
  const xv=places.filter(r=>r.slot<15);
  for(const row of xv)poser(row,pris,q=>naturel(q,row.slot));
  for(const row of xv)poser(row,pris,()=>true);
  for(const row of places)if(row.slot>=15)poser(row,new Set([...pris,...banc]),()=>true);
 }
 // Aucun maillot vide tant qu'un joueur disponible peut le porter : le XV d'abord (le spécialiste, même s'il est sur
 // le banc), puis le banc. `exclus` : joueurs à ne pas déplacer (revenus déjà répartis).
 function combler(s,f,mode,exclus=new Set()){
  for(const [de,a] of [[0,15],[15,23]])for(const specialiste of [true,false])for(let slot=de;slot<a;slot++){
   const slots=sheet(s);if(slots[slot])continue;
   // Au XV, un remplaçant peut monter ; au banc, seuls les joueurs hors de la feuille.
   const pris=new Set([...slots.slice(0,a).filter(Boolean),...exclus]);
   const best=optionsPour(s,f,slot,pris,TRIS[mode]).find(q=>!specialiste||naturel(q,slot));
   if(!best)continue;
   const ancien=slots.indexOf(best.id);if(ancien>=0)setSlot(s,ancien,null);
   setSlot(s,slot,best.id);
  }
 }
 // Semaine traitée : « Choix du staff », ou plus aucun absent sur la feuille ni trou à leurs places du XV (relais posés ici
 // ou feuille faite dans Composition).
 function traitee(s,f,a=absents(s,f)){
  if(st(s)?.traites?.[f.id]==='staff')return true;
  const slots=sheet(s),partis=new Set(a.joueurs.map(r=>r.id));
  return !a.joueurs.some(r=>r.slot!==null&&(r.surFeuille&&!r.choisi||r.slot<15&&(!slots[r.slot]||partis.has(slots[r.slot]))));
 }
 // Relais en attente : posés la semaine de leur match (prochaine rencontre, hors direct), oubliés une fois le match joué.
 function applyRelais(s){
  const x=st(s);if(!x)return false;
  const before=x.relais.length;
  x.relais=x.relais.filter(r=>!played(s,r.fixtureId));
  let changed=x.relais.length!==before;
  for(const k of Object.keys(x.traites))if(played(s,k)){delete x.traites[k];changed=true;}
  const f=nextFixture(s);
  // Un relais n'est posé qu'une fois : le manager reste libre de retoucher sa feuille ensuite.
  if(!x.relais.some(r=>!r.pose))return changed;
  if(!f||s.live&&!s.live.finished)return changed;
  const club=s.clubs[s.club],byId=new Map(club.players.map(p=>[p.id,p]));
  for(const r of x.relais){
   if(r.fixtureId!==f.id||r.pose)continue;
   const relayeur=byId.get(r.playerId);
   if(!apte(s,relayeur,f.date))continue;
   r.pose=true;changed=true;
   const slots=sheet(s),at=slots.indexOf(r.sortant),slot=at>=0?at:r.slot;
   if(slots[slot]===r.playerId)continue;
   const occupant=slots[slot],ancien=slots.indexOf(r.playerId);
   // L'occupant d'une place prise par un relais déjà sur la feuille passe à la place libérée (cliqué-déposé).
   if(ancien>=0)setSlot(s,ancien,occupant&&occupant!==r.sortant&&apte(s,byId.get(occupant),f.date)?occupant:null);
   setSlot(s,slot,r.playerId);changed=true;
  }
  return changed;
 }
 function relais(s,f,slot,playerId,sortant){
  const x=ensure(s);
  x.relais=x.relais.filter(r=>!(r.fixtureId===f.id&&(r.slot===slot||r.sortant===sortant||r.playerId===playerId))).concat({fixtureId:f.id,slot,playerId,sortant}).slice(-REGLES.relaisMax);
 }

 // ------------------------------------------------------------------ retour : bilan
 // Minutes d'un camp, même calcul que international-native.cjs (minutesSelection, empreinte) : les 15 premiers de
 // `playedIds` titulaires, les suivants remplaçants entrés ; autant de titulaires remplacés que de remplaçants entrés.
 const empreinte=text=>{let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;return (h>>>0)/4294967296;};
 function minutesSelection(row,cle){
  const titulaires=row.playedIds.slice(0,15),entres=row.playedIds.slice(15);
  const remplaces=new Set(titulaires.map(x=>[empreinte(cle+'|remplace|'+x),x]).sort((a,b)=>a[0]-b[0]||(a[1]<b[1]?-1:1)).slice(0,entres.length).map(([,x])=>x));
  return [...titulaires.map(x=>[x,remplaces.has(x)?55+Math.floor(empreinte(cle+'|minutes|'+x)*16):80]),...entres.map(x=>[x,10+Math.floor(empreinte(cle+'|minutes|'+x)*16)])];
 }
 // Ordre : blessé, suspendu, puis la condition.
 const etatDe=p=>Number(p.injury)>0?'blesse':Number(p.suspension)>0?'suspendu':(Number.isFinite(p.condition)?p.condition:100)>=REGLES.etat.frais?'frais':(Number.isFinite(p.condition)?p.condition:100)>=REGLES.etat.entame?'entame':'use';
 const conseilDe=(p,dispo)=>!dispo?'repos':({frais:'xv',entame:'banc'})[etatDe(p)]||'repos';
 const cleRetour=(camp,pid)=>camp.nation+'/'+camp.competitionId+'/'+camp.through+'/'+pid;
 // Place habituelle au XV d’un revenu (blessé compris), pour le poser sur le terrain même s’il n’est plus sur la feuille.
 function placeUsuelle(club,pid){
  const k=xvType({players:club.players.map(p=>p.id===pid?{...p,injury:0,suspension:0}:p)}).indexOf(pid);
  return k<0?null:k;
 }
 function retours(s){
  const t=today(s);if(!t)return [];
  const career=s.national?.career,club=s.clubs[s.club],own=new Map(club.players.map(p=>[p.id,p]));
  if(!career)return [];
  const out=new Map();
  for(const camp of career.callups||[]){
   const retour=shift(camp.through,1);
   if(retour>t||retour<shift(t,-REGLES.retourJours))continue;
   for(const pid of camp.playerIds||[]){
    const p=own.get(pid);
    if(!p||released(s,p,t)||out.get(pid)?.retour>=retour)continue;
    let minutes=0,matchs=0;const detail=[];
    for(const row of career.appearances||[]){
     if(row.nation!==camp.nation||row.completed===false||!Array.isArray(row.playedIds)||row.date<camp.from||row.date>camp.through)continue;
     const m=row.playedIds.includes(pid)?minutesSelection(row,'selection|'+career.seed+'|'+row.fixtureId+'|'+row.nation).find(([x])=>x===pid):null;
     detail.push([row.date,m?m[1]:0]);
     if(m){minutes+=m[1];matchs++;}
    }
    detail.sort((a,b)=>a[0]<b[0]?-1:a[0]>b[0]?1:0);
    const b=st(s)?.blessures?.[pid],enSelection=!!b&&b.date>=camp.from&&b.date<=camp.through&&Number(p.injury)>0;
    const cle=cleRetour(camp,pid),dispo=apte(s,p,prochaineDate(s));
    out.set(pid,{id:pid,name:p.name,pos:p.pos,nation:camp.nation,competitionId:camp.competitionId,from:camp.from,through:camp.through,retour,cle,minutes,matchs,
     detail:detail.map(x=>x[1]),place:placeUsuelle(club,pid),liste33:listeElite(s).has(pid),conseil:conseilDe(p,dispo),
     ...(Number(p.injury)>0&&p.injuryType?{injuryType:p.injuryType}:{}),
     etat:etatDe(p),condition:Math.round(Number.isFinite(p.condition)?p.condition:100),blesseEnSelection:enSelection,semaines:Number(p.injury)||0,
     suspension:Number(p.suspension)||0,choix:st(s)?.retours?.[cle]??null,choixPossibles:dispo?['xv','banc','repos']:['repos']});
   }
  }
  return [...out.values()].sort((a,b)=>(a.retour<b.retour?1:a.retour>b.retour?-1:0)||(a.id<b.id?-1:1));
 }
 // Place d'un international revenu : sa place d'avant (relais noté) si elle convient, sinon la place de la feuille qu'il
 // peut tenir dont l'occupant a le niveau le plus bas (titulaires pour « xv », remplaçants pour « banc »).
 function placer(s,p,choix){
  const club=s.clubs[s.club],byId=new Map(club.players.map(q=>[q.id,q])),slots=sheet(s),now=slots.indexOf(p.id);
  // Les autres revenus déjà répartis : « XV » et « Banc » gardent leur maillot, « Repos » ne revient pas boucher un trou.
  const repartis=retours(s).filter(r=>r.id!==p.id&&r.choix!==null);
  const gardes=new Set(repartis.filter(r=>r.choix!=='repos').map(r=>r.id)),auRepos=repartis.filter(r=>r.choix==='repos').map(r=>r.id);
  if(choix==='repos'){
   if(now<0)return;
   const f=nextFixture(s),pris=new Set([...slots.filter(Boolean),...auRepos]);
   const option=optionsPour(s,{date:f?.date},now,pris)[0];
   setSlot(s,now,option?option.id:null);return;
  }
  // Jamais un joueur inapte (blessé, suspendu, retenu) sur la feuille.
  check(apte(s,p,prochaineDate(s)),p.name+' n’est pas disponible');
  const range=choix==='xv'?[0,15]:[15,23];
  if(now>=range[0]&&now<range[1])return;
  const avant=(st(s)?.relais||[]).filter(r=>r.sortant===p.id).map(r=>r.slot).find(k=>k>=range[0]&&k<range[1]&&eligibleAt(p,k)&&!gardes.has(slots[k]));
  let slot=avant;
  if(slot===undefined){
   let best=null;
   for(let k=range[0];k<range[1];k++){
    if(!eligibleAt(p,k)||gardes.has(slots[k]))continue;
    const q=slots[k]?byId.get(slots[k]):null,rank=(naturel(p,k)?0:1000)+(q?niveau(q):-1);
    if(!best||rank<best.rank)best={k,rank};
   }
   slot=best?.k;
  }
  check(slot!==undefined,'aucune place de la feuille ne convient à '+p.name);
  const occupant=slots[slot];
  if(now>=0)setSlot(s,now,occupant&&occupant!==p.id?occupant:null);
  setSlot(s,slot,p.id);
 }

 // Relais de la fenêtre : joueurs hors XV type qui ont joué pour le club pendant le rassemblement (notes de match).
 function relaisRetour(s,rows){
  if(!rows.length||s.matchNotes?.saison!==s.season)return {matchs:0,joueurs:[]};
  const from=rows.map(r=>r.from).sort()[0],through=rows.map(r=>r.through).sort().at(-1);
  const semaines=new Set((s.history||[]).filter(h=>h.season===s.season&&h.date>=from&&h.date<=through&&(h.homeId===s.club||h.awayId===s.club||h.pair?.includes?.(s.club))).map(h=>h.week??h.round));
  const club=s.clubs[s.club],xv=new Set(xvType(club)),revenus=new Set(rows.map(r=>r.id)),slots=sheet(s),out=[];
  for(const p of club.players){
   if(xv.has(p.id)||revenus.has(p.id))continue;
   const lignes=(s.matchNotes.detail?.[p.id]||[]).filter(l=>semaines.has(l[0])&&l[3]>0);
   if(!lignes.length)continue;
   out.push({id:p.id,minutes:lignes.reduce((n,l)=>n+l[3],0),note:Math.round(lignes.reduce((n,l)=>n+l[4],0)/lignes.length)/10,surFeuille:slots.includes(p.id),
    gardable:!slots.includes(p.id)&&apte(s,p,prochaineDate(s))&&[0,1,2,3,4,5,6,7].some(k=>benchEligible(p,k))});
  }
  out.sort((a,b)=>b.minutes-a.minutes||(a.id<b.id?-1:1));
  return {matchs:semaines.size,joueurs:out.slice(0,REGLES.relaisRetour)};
 }
 // Frise de la fenêtre : un samedi par semaine (rencontre du club ou non), puis la première rencontre après le retour.
 function fenetre(s,from,through){
  const club=s.clubs[s.club];
  const miens=(s.worldMode?.fixtures||[]).filter(z=>z.homeId===s.club||z.awayId===s.club).sort((a,b)=>a.date<b.date?-1:1);
  const adversaire=z=>{const id=z.homeId===s.club?z.awayId:z.homeId;return s.clubs[id]?.name??'';};
  const out=[];
  let d=from;while(new Date(d+'T00:00:00Z').getUTCDay()!==6)d=shift(d,1);
  for(;d<=through&&out.length<8;d=shift(d,7)){
   const z=miens.find(m=>m.date>=shift(d,-3)&&m.date<=shift(d,2));
   out.push({date:z?z.date:d,adversaire:z?adversaire(z):null,absents:club.players.filter(p=>released(s,p,z?z.date:d)).length,fixtureId:z?z.id:null});
  }
  const apres=miens.find(m=>m.date>through&&!out.some(o=>o.fixtureId===m.id));
  out.push({date:apres?apres.date:shift(through,7),adversaire:apres?adversaire(apres):null,absents:0,retour:true,fixtureId:apres?apres.id:null});
  return out;
 }
 function bornes(s,f,a,rows){
  const camps=[];
  for(const r of a?.joueurs||[]){const c=CDWorldCareer.clubReleaseOn(s,r.id,f.date);if(c)camps.push(c);}
  if(!camps.length)for(const r of rows)camps.push(r);
  if(!camps.length)return [];
  const frise=fenetre(s,camps.map(c=>c.from).sort()[0],camps.map(c=>c.through).sort().at(-1));
  // Au départ, la frise commence à la journée préparée : jamais un match déjà joué.
  return a?frise.filter(w=>w.retour||w.date>=f.date):frise;
 }

 // ------------------------------------------------------------------ blessure en sélection
 // Appelée par international-native.cjs (effetsSelections), marque active seulement, après les tirages du camp :
 // `groupe` {fixtureId, nation, date} et les nouveaux blessés rendus par CDEffetsSimules.appliquer.
 function noterBlessures(s,groupe,blesses){
  if(!actif(s)||!Array.isArray(blesses)||!blesses.length||!object(groupe))return;
  const own=new Set(s.clubs[s.club].players.map(p=>p.id));
  for(const b of blesses){
   if(!own.has(b.id))continue;
   const x=ensure(s);
   x.blessures[b.id]={fixtureId:String(groupe.fixtureId),nation:String(groupe.nation),date:date(groupe.date)?groupe.date:null,semaines:Number(b.semaines)||1};
  }
  const x=st(s);
  if(x){const keys=Object.keys(x.blessures);for(const k of keys.slice(0,Math.max(0,keys.length-REGLES.blessuresMax)))delete x.blessures[k];}
 }
 // Lecture pour le joker médical et les écrans : blessure en cours venue d'un match de sélection (marque active).
 function blesseEnSelection(s,pid){
  const b=s&&st(s)?.blessures?.[pid];if(!b)return null;
  const p=s.clubs[s.club]?.players.find(x=>x.id===pid);
  return p&&Number(p.injury)>0?{...b}:null;
 }

 // ------------------------------------------------------------------ liste des 33 : crédit JIFF
 // Après le comptage de la semaine (jiff.cjs, recordWeek) : pour chaque club compté, chaque joueur JIFF de la liste qui
 // souffle (hors feuille, apte, disponible) ajoute une feuille JIFF, deux fois par saison au plus, dans la limite de 23.
 function crediterJiff(s,avant){
  const J=typeof CDJiff!=='undefined'?CDJiff:null,D=nativeSystems.domain('doublons');
  if(!J||!D||!s.jiff)return;
  const liste=D.idSet(s);if(!liste.size)return;
  let x=st(s);
  for(const [ci,row] of Object.entries(s.jiff.counts)){
   const prev=avant[ci]||[0,0];
   if(row[0]!==prev[0]+1)continue;
   const c=s.clubs[+ci],q=J.quota(s,+ci);
   if(!c||!q||q.kind!=='jiff')continue;
   const f=CDWorldCareer.fixtures(s).find(z=>z.phase==='league'&&(z.homeId===c.id||z.awayId===c.id));
   const ids=c.id===s.club?sheet(s).filter(Boolean):(()=>{const b=buildSheet(c);return [...b.lineup,...b.bench].filter(Boolean);})();
   const on=new Set(ids);
   let place=23-(row[1]-prev[1]);
   for(const p of c.players){
    if(place<=0)break;
    if(!liste.has(p.id)||on.has(p.id)||!J.isJiff(s,p)||!apte(s,p,f?.date))continue;
    x=x||ensure(s);
    if(x.jiff.season!==s.season)x.jiff={season:s.season,used:{}};
    const used=x.jiff.used[p.id]||0;
    if(used>=REGLES.creditJiff)continue;
    x.jiff.used[p.id]=used+1;row[1]++;place--;
   }
  }
 }

 // ------------------------------------------------------------------ arrêt obligatoire
 // {raison:'absents', fixtureId} | {raison:'retour', playerIds} | null. Lu par l'écran (bouton « ACTION À FAIRE ») ;
 // le moteur n'empêche aucune avance tant qu'aucun écran n'existe.
 function arret(s){
  if(!actif(s))return null;
  const f=doublonFixture(s);
  if(f){const a=absents(s,f);if(a.titulaires>=REGLES.arretTitulaires&&!traitee(s,f,a))return {raison:'absents',fixtureId:f.id};}
  const r=retours(s).filter(x=>x.choix===null&&(!REGLES.retourBloqueSeulementSiBlesse||x.etat==='blesse'));
  return r.length?{raison:'retour',playerIds:r.map(x=>x.id)}:null;
 }

 // ------------------------------------------------------------------ domaine
 function observe(){
  const s=state();
  if(!actif(s)||s.phase==='ended')return false;
  return applyRelais(s);
 }
 function project(){
  const s=state();
  if(!s||!actif(s))return {available:false};
  const f=doublonFixture(s),a=f?absents(s,f):null;
  const rows=retours(s),depart=a&&a.joueurs.length;
  return {available:true,regles:REGLES,fixtureId:depart?f.id:null,date:depart?f.date:null,
   adversaire:depart?s.clubs[f.homeId===s.club?f.awayId:f.homeId]?.name??null:null,journee:depart?f.round??null:null,
   titulaires:a?.titulaires??0,absents:a?.joueurs??[],traitee:!!(f&&a&&traitee(s,f,a)),retours:rows,relaisRetour:relaisRetour(s,rows),
   fenetre:bornes(s,f,depart?a:null,rows),arret:arret(s),
   blessesEnSelection:Object.keys(st(s)?.blessures||{}).filter(pid=>blesseEnSelection(s,pid))};
 }
 function fixtureFor(s,payload){
  const f=doublonFixture(s);
  check(f&&f.id===payload?.fixtureId,'cette rencontre n’est pas la prochaine journée à préparer');
  return f;
 }
 function execute(command,payload){
  const s=state();
  check(s&&actif(s),'pas encore disponible');
  check(!(s.live&&!s.live.finished),'indisponible pendant un match');
  if(command==='doublon_relais'){
   const f=fixtureFor(s,payload),a=absents(s,f),club=s.clubs[s.club];
   const row=a.joueurs.find(r=>r.id===payload.sortant)||a.joueurs.find(r=>r.slot===payload.slot);
   check(row&&row.slot!==null,'aucun absent à cette place');
   const p=club.players.find(q=>q.id===payload.playerId);
   check(p&&apte(s,p,f.date)&&posable(p,row.slot),'ce joueur ne peut pas tenir cette place');
   relais(s,f,row.slot,p.id,row.id);
   if(ensure(s).traites[f.id]!=='staff')s.semaineDoublon.traites[f.id]='main';
   applyRelais(s);
   return {semaineDoublon:project()};
  }
  if(command==='doublon_staff'){
   const f=fixtureFor(s,payload),a=absents(s,f);
   if(payload.mode!==undefined){
    check(Object.hasOwn(TRIS,payload.mode),'choix inconnu');
    repartir(s,f,a,payload.mode);ensure(s).traites[f.id]='staff';applyRelais(s);combler(s,f,payload.mode);
    return {semaineDoublon:project()};
   }
   const slots=sheet(s);
   // Le staff ne remplace jamais un joueur présent : seulement la place d'un absent sur la feuille ou une place vide.
   for(const row of a.joueurs)if(row.slot!==null&&!row.choisi&&row.propose&&(row.surFeuille||!slots[row.slot]))relais(s,f,row.slot,row.propose,row.id);
   ensure(s).traites[f.id]='staff';
   applyRelais(s);combler(s,f,'staff');
   return {semaineDoublon:project()};
  }
  if(command==='doublon_retour'){
   if(payload?.staff===true){
    // « Suivre le staff » : le conseil de chaque revenu, sans toucher aux choix déjà faits.
    const attente=retours(s).filter(r=>r.choix===null);
    check(attente.length,'plus personne à répartir');
    for(const r of attente){
     const p=s.clubs[s.club].players.find(q=>q.id===r.id);let choix=r.conseil;
     try{placer(s,p,choix);}catch(e){choix='repos';placer(s,p,choix);}
     ensure(s).retours[r.cle]=choix;
    }
    combler(s,{date:prochaineDate(s)},'staff',new Set(retours(s).filter(r=>r.choix!==null).map(r=>r.id)));
    const x=ensure(s),keys=Object.keys(x.retours);for(const k of keys.slice(0,Math.max(0,keys.length-REGLES.retoursMax)))delete x.retours[k];
    return {semaineDoublon:project()};
   }
   const r=retours(s).find(x=>x.id===payload?.playerId);
   check(r,'ce joueur ne revient pas de sélection');
   check(r.choixPossibles.includes(payload.choix),r.etat==='blesse'?'un blessé ne peut que souffler':r.choixPossibles.length===1?'un joueur indisponible ne peut que souffler':'choix inconnu');
   const p=s.clubs[s.club].players.find(q=>q.id===r.id);
   placer(s,p,payload.choix);
   const x=ensure(s);x.retours[r.cle]=payload.choix;
   const keys=Object.keys(x.retours);for(const k of keys.slice(0,Math.max(0,keys.length-REGLES.retoursMax)))delete x.retours[k];
   return {semaineDoublon:project()};
  }
  if(command==='doublon_garder'){
   const row=relaisRetour(s,retours(s)).joueurs.find(r=>r.id===payload?.playerId);
   check(row&&row.gardable,'ce joueur ne peut pas entrer dans le groupe');
   placer(s,s.clubs[s.club].players.find(q=>q.id===row.id),'banc');
   return {semaineDoublon:project()};
  }
  throw Error('Semaine de doublon : commande inconnue.');
 }
 function validate(s){
  if(!s||s.semaineDoublon===undefined)return true;
  const x=s.semaineDoublon;
  check(object(x)&&x.version===1&&Object.keys(x).length===6,'état invalide');
  check(Array.isArray(x.relais)&&x.relais.length<=REGLES.relaisMax&&x.relais.every(r=>object(r)&&id(r.fixtureId)&&int(r.slot,0,22)&&id(r.playerId)&&id(r.sortant)&&(r.pose===undefined||r.pose===true)),'relais invalides');
  check(object(x.traites)&&Object.keys(x.traites).length<=REGLES.relaisMax&&Object.entries(x.traites).every(([k,v])=>id(k)&&['staff','main'].includes(v)),'semaines traitées invalides');
  check(object(x.retours)&&Object.keys(x.retours).length<=REGLES.retoursMax&&Object.entries(x.retours).every(([k,v])=>id(k)&&['xv','banc','repos'].includes(v)),'retours invalides');
  check(object(x.blessures)&&Object.keys(x.blessures).length<=REGLES.blessuresMax&&Object.entries(x.blessures).every(([k,b])=>id(k)&&object(b)&&id(b.fixtureId)&&typeof b.nation==='string'&&(b.date===null||date(b.date))&&int(b.semaines,1,60)),'blessures en sélection invalides');
  check(object(x.jiff)&&int(x.jiff.season,1,s.season)&&object(x.jiff.used)&&Object.entries(x.jiff.used).every(([k,v])=>id(k)&&int(v,1,REGLES.creditJiff)),'crédit JIFF invalide');
  return true;
 }
 function installHooks(){
  const J=typeof nativeSystems!=='undefined'?nativeSystems.domain('jiff'):null;
  if(J&&typeof J.beforeWeek==='function'&&!J.beforeWeek.__semaineDoublon){
   const original=J.beforeWeek,wrapped=function(s){
    const on=!!s&&actif(s)&&!!s.jiff,last=on?s.jiff.lastCount:null,avant=on?JSON.parse(JSON.stringify(s.jiff.counts)):null;
    const result=original.apply(this,arguments);
    if(on&&s.jiff&&s.jiff.lastCount!==last)crediterJiff(s,avant);
    return result;
   };
   wrapped.__semaineDoublon=true;J.beforeWeek=wrapped;
  }
  return true;
 }
 return {REGLES,project,validate,execute,installHooks,observe,arret,absents:(s,f)=>actif(s)?absents(s,f):{titulaires:0,joueurs:[]},retours:s=>actif(s)?retours(s):[],
  noterBlessures,blesseEnSelection,minutesSelection,actif:s=>actif(s)};
}
module.exports={files,commands,factory};
