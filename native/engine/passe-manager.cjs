'use strict';
// Le passé du manager compte (étude du 31/12/2026, docs/etude-manager-personnalise-20261231.md) : ce qui est choisi à la
// création (S.identiteManager : passé, poste, rugby défendu, caractère, club de cœur) donne un appui et un poids, petits,
// montrés à l'écran avant de commencer (ui/immersive08/passe_manager_mots.gd : mêmes règles, en mots).
//
//  Règles : chaque effet reste dans les bornes du système touché ; jamais le score, une note, l'argent, la confiance du
//  président ou le renvoi ; rien selon le genre ou la nationalité ; trois scènes (lettre ou question de presse) au plus par
//  saison ; quelqu'un de nommé existe toujours dans la carrière ; aucun tirage dans le hasard de la carrière (empreintes).
//
//  Où cela agit (chaque système interroge ce module, qui rend une valeur neutre sans S.passeManager) :
//   causerie       dist/match-pilotage.js reactionAttendue   international, analyste, rugby, caractère
//   banc           dist/match-pilotage.js niveauAdverse      pro (l'équipe de l'ancien coéquipier lit plus vite tes consignes)
//   lecture        avant-match.cjs planAdverse                pro (son plan est connu), analyste (deux fois moins d'erreurs)
//   entretien      conversations.cjs reaction                 amateur, formateur, franc
//   entretienStaff conversations-staff.cjs reaction           préparateur
//   patience       club-mail.cjs temps_de_jeu                 formateur (cadres), poste (remplaçants)
//   charge         club-mail.cjs surcharge                    préparateur
//   (sur place)    player-knowledge.cjs record                poste (premier rapport déjà serré)
//   presse         press.cjs                                  international, club de cœur, rugby, amateur
//   banc d'été     reputation-manager.cjs inviter             club de cœur
//
// Sauvegarde, posée à la création seulement (worker.cjs, marque de journal `passeManager`) ; une carrière d'avant n'a rien :
//  S.passeManager = {version:1, contact:{sorte, id, nom}|null, premiere:'AAAA-MM-JJ'|null, dernier:clé|null (dernier match
//   compté), jeu:{saison, club, n:{style:matchs}}, scenes:[{saison, cle}], tours:{type:n}}.
// Projection : clubLife.passeManager = {contact:{sorte, nom, club}|null, jeu:{n, styles}}|null.
const files=Object.freeze([]),commands=Object.freeze([]);
const prelude='const nativePasseReglages='+JSON.stringify(require('./passe-manager.json'))+';';
function factory(){
 const R=()=>nativePasseReglages,STYLES=['conquete','large','occupation','equilibre'],MAX_SCENES=60;
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x),int=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const texte=(x,max=200)=>typeof x==='string'&&x.length>0&&x.length<=max;
 const check=(ok,msg)=>{if(!ok)throw Error('Passé du manager : '+msg+'.');};
 const etat=()=>typeof S==='undefined'?null:S;
 const present=s=>obj(s?.passeManager)&&s.passeManager.version===1&&obj(s.identiteManager);
 const monde=s=>typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const sansClub=s=>s.national?.role?.club===false;
 const hash=t=>{let h=2166136261;for(const c of String(t)){h^=c.charCodeAt(0);h=Math.imul(h,16777619);}return h>>>0;};
 const graine=s=>String(s.careerVariation?.seed??0);
 // Identité quand la règle vaut pour cette carrière, null sinon : tout effet commence par là.
 const moi=(s=etat())=>present(s)?s.identiteManager:null;
 const passe=(s=etat())=>moi(s)?.passe??'';
 function activer(s){
  if(monde(s)&&obj(s.identiteManager)&&!obj(s.passeManager))s.passeManager={version:1,contact:null,premiere:null,dernier:null,jeu:{saison:s.season,club:s.club,n:{}},scenes:[],tours:{}};
  return present(s);
 }

 // ------------------------------------------------------------------ les gens du passé
 const joueur=(s,id)=>{for(const c of s.clubs||[]){const p=(c.players||[]).find(x=>String(x.id)===id);if(p)return {p,club:c.id};}return null;};
 // Club du contact aujourd'hui : null quand il n'entraîne ou ne joue plus nulle part (l'appui et le poids s'arrêtent là).
 function clubDuContact(s){
  const c=s?.passeManager?.contact;if(!c)return null;
  if(c.sorte==='entraineur'){
   for(const [id,x] of Object.entries(s.clubDirections?.clubs||{}))if(x?.coach?.id===c.id&&Number(id)!==s.club)return Number(id);
   return null;
  }
  if(c.sorte==='eleve'){const j=joueur(s,c.id);return j&&j.club!==s.club?j.club:null;}
  return null;
 }
 const clubAmi=(s=etat())=>passe(s)==='pro'?clubDuContact(s):null;
 const staff=(s,role)=>(s.staffCareer?.version===1&&Array.isArray(s.staffCareer.people)?s.staffCareer.people.flat():[]).filter(p=>p&&p.clubId===s.club&&p.role===role&&texte(p.name)).sort((a,b)=>b.level-a.level||(a.id<b.id?-1:1))[0]||null;
 // Celui qui écrit la première lettre, toujours quelqu'un en place ; null : personne ne convient, aucune lettre.
 function choisirContact(s){
  const p=passe(s),h=k=>hash([graine(s),'passe',p,k].join('|')),tri=l=>l.sort((a,b)=>h(a.id)-h(b.id)||(String(a.id)<String(b.id)?-1:1))[0]||null;
  const ligue=CDWorldCareer.leagueId(s),voisins=(s.clubs||[]).filter(c=>c.id!==s.club&&CDWorldCareer.leagueId(s,c.id)===ligue);
  if(p==='pro'){
   const l=voisins.map(c=>s.clubDirections?.clubs?.[c.id]?.coach).filter(x=>x&&typeof x.id==='string'&&texte(x.name));
   const x=tri(l);return x?{sorte:'entraineur',id:x.id,nom:x.name}:null;
  }
  if(p==='formateur'){
   // Un vrai joueur de l'équipe d'en face : parmi les trois meilleurs de 20 à 24 ans de chaque club voisin.
   const l=voisins.flatMap(c=>(c.players||[]).filter(x=>x.age>=20&&x.age<=24&&texte(x.name)).sort((a,b)=>b.rating-a.rating||(String(a.id)<String(b.id)?-1:1)).slice(0,3));
   const x=tri(l);return x?{sorte:'eleve',id:String(x.id),nom:x.name}:null;
  }
  const club=s.clubs?.[s.club]?.players||[];
  if(p==='international'){
   const x=club.filter(y=>y.age<=22&&texte(y.name)).sort((a,b)=>b.rating-a.rating||(String(a.id)<String(b.id)?-1:1))[0];
   return x?{sorte:'joueur',id:String(x.id),nom:x.name}:null;
  }
  if(p==='amateur'){
   let x=null;try{x=typeof CDRelationsV70!=='undefined'?CDRelationsV70.leader(s):null;}catch(e){x=null;}
   x=x||[...club].sort((a,b)=>(b.attributesV2?.leadership??0)-(a.attributesV2?.leadership??0)||(String(a.id)<String(b.id)?-1:1))[0];
   return x&&texte(x.name)?{sorte:'joueur',id:String(x.id),nom:x.name}:null;
  }
  const x=staff(s,p==='preparateur'?'fitness':'analyst');
  return x?{sorte:'staff',id:String(x.id),nom:x.name}:null;
 }

 // ------------------------------------------------------------------ effets (lectures pures)
 // Avant la trêve de la première saison : le rugby annoncé porte encore.
 const avantTreve=s=>{const a=s.worldMode?.startYear??2026;let d=null;try{d=CDWorldCareer.calendarToday(s);}catch(e){}return s.season===1&&typeof d==='string'&&d<=a+'-12-31';};
 // Causerie : écart ajouté à la réaction attendue d'un joueur, avant l'imprévu ; et part gardée de l'usure du ton.
 const NEUTRE=Object.freeze({ecart:0,usure:1});
 function causerie(p,ton,tonsDits,confiance){
  const s=etat(),m=moi(s);if(!m)return NEUTRE;
  const T=R(),c=T.tons[m.caractere];let ecart=0;
  if(m.passe==='international'&&tonsDits<T.international.causeries&&s.season===1)ecart+=T.international.ecoute;
  if(m.passe==='analyste'&&confiance<T.analyste.confiance)ecart-=T.analyste.reserve;
  if((T.rugby.familles[m.rugby]||[]).includes(p?.fam)&&avantTreve(s))ecart+=T.rugby.ecoute;
  if(c)ecart+=ton===c.ton?T.tons.ecart:ton===c.contraire?-T.tons.ecart:0;
  return {ecart,usure:c&&ton===c.ton?T.tons.usure:1};
 }
 function banc(niveau,adverse){
  const T=R().pro;if(!moi()||clubAmi()===null||clubAmi()!==adverse)return niveau;
  return Math.max(niveau,Math.min(T.bancMax,niveau+T.banc));
 }
 // Plan de l'adversaire lu par le staff : part gardée du risque d'erreur (0 : lu à coup sûr).
 const lecture=(s,adverse)=>{const p=passe(s);return p==='analyste'?R().analyste.erreur:p==='pro'&&clubAmi(s)===adverse?0:1;};
 function entretien(s,{nature,rang,connu,joueur:p}){
  const m=moi(s);if(!m)return 0;let r=0;
  if(m.passe==='amateur'&&!connu&&(rang==='cadre'||rang==='relais'))r--;
  if(m.passe==='formateur'&&Number(p?.age)<=R().formateur.jeune)r++;
  if(m.caractere==='franc'&&nature==='franchise')r++;
  return r;
 }
 const paroleRompue=s=>moi(s)?.caractere==='franc'?1:0;
 const entretienStaff=(s,role,nature)=>passe(s)==='preparateur'&&role==='fitness'&&['exigence','franchise'].includes(nature)?-1:0;
 // Matchs d'attente en moins avant qu'un joueur réclame du temps de jeu.
 function patience(s,p){
  const m=moi(s);if(!m)return 0;
  return m.passe==='formateur'&&Number(p?.age)>=R().formateur.cadre||m.poste!==null&&m.poste===p?.fam?1:0;
 }
 const charge=s=>passe(s)==='preparateur'?R().preparateur:{fatigue:0,condition:0};
 const banDete=(s,club)=>moi(s)&&s.identiteManager.clubCoeur===club?R().banc:0;

 // ------------------------------------------------------------------ presse
 const scenesDe=s=>s.passeManager.scenes.filter(x=>x.saison===s.season);
 const libre=(s,cle)=>scenesDe(s).length<R().scenes&&!scenesDe(s).some(x=>x.cle===cle);
 const convoque=(s,serie,rival)=>{const m=moi(s);return !!m&&(m.passe==='international'&&serie<=-R().international.defaites||m.clubCoeur!==null&&m.clubCoeur!==s.club&&m.clubCoeur===rival);};
 // Style annoncé contre style joué cette saison au club ; null tant que rien ne le contredit.
 function ecartDeStyle(s){
  const m=moi(s),j=s.passeManager.jeu,T=R().rugby;if(!m||m.rugby==='equilibre'||j.saison!==s.season||j.club!==s.club)return null;
  const n=STYLES.reduce((t,k)=>t+(j.n[k]||0),0);if(n<T.matchs||(j.n[m.rugby]||0)>n*T.part)return null;
  const joue=STYLES.filter(k=>k!==m.rugby).sort((a,b)=>(j.n[b]||0)-(j.n[a]||0))[0],x=j.n[joue]||0;
  return x*2>=n?{joue,x,n}:null;
 }
 // Question née du passé pour cette conférence : {cle, question, reponses} ou null. Lecture pure.
 function question(s,{apres=false,arrivee=false,serie=0,rival=null}={}){
  const m=moi(s);if(!m||arrivee||sansClub(s))return null;
  const Q=R().questions,mots=R().mots,maj=t=>t[0].toUpperCase()+t.slice(1);
  let cle=null,vars={};
  if(apres&&m.clubCoeur!==null&&m.clubCoeur!==s.club&&m.clubCoeur===rival&&libre(s,'coeur')){cle='coeur';vars={club:s.clubs?.[rival]?.name||''};}
  else if(apres&&m.passe==='international'&&serie<=-R().international.defaites&&libre(s,'etiquette')){cle='etiquette';vars={n:NOMBRES[-serie]||String(-serie)};}
  else{const e=ecartDeStyle(s);if(e&&libre(s,'rugby')){cle='rugby';vars={annonce:mots[m.rugby],joue:mots[e.joue],joue_maj:maj(mots[e.joue]),x:String(e.x),n:String(e.n)};}}
  if(!cle)return null;
  const l=Q[cle],q=l[(hash(graine(s)+cle)+(s.passeManager.tours[cle]||0))%l.length],remplir=t=>maj(t.replace(/\{(\w+)\}/g,(x,k)=>vars[k]??x));
  return {cle,question:remplir(q.question),reponses:q.reponses.map(remplir)};
 }
 const NOMBRES=['zéro','une','deux','trois','quatre','cinq','six','sept','huit','neuf','dix'];
 const noter=(s,cle)=>{const p=s.passeManager;p.scenes=[...p.scenes,{saison:s.season,cle}].slice(-MAX_SCENES);p.tours[cle]=(p.tours[cle]||0)+1;};
 const questionPosee=(s,cle)=>{if(present(s)&&['coeur','etiquette','rugby'].includes(cle))noter(s,cle);};
 // Supporters après une conférence : indulgents avec un ancien amateur, chaleureux quand le manager dirige son club de cœur ; quelques
 // points par saison au plus (réglage supporters.saison) : sans cette borne, l'écart s'additionnait sur toute une saison (mesuré : +45).
 function supporters(s,avant,apres){
  const m=moi(s);if(!m||!Number.isFinite(avant)||!Number.isFinite(apres))return apres;
  const d=apres-avant;
  const voulu=d<0&&m.passe==='amateur'?Math.ceil(d/2)-d:d>0&&m.clubCoeur===s.club?Math.min(100-apres,R().supporters.accueil):0;
  const t=s.passeManager.tours,cle='supporters-'+s.season,gain=Math.min(voulu,R().supporters.saison-(t[cle]||0));
  if(!(gain>0))return apres;
  t[cle]=(t[cle]||0)+Math.ceil(gain);
  return apres+gain;
 }

 // ------------------------------------------------------------------ chaque jour
 // Un match du club compté une seule fois : le style joué, et ce qu'en disent les supporters.
 function compter(s){
  const p=s.passeManager,l=s.live,fini=l?.finished&&l.userSide>=0&&l.pair?.[l.userSide]===s.club&&l.worldContext?.id&&(s.worldMode?.resultConfirmed||s.worldMode?.day===undefined)?l:null;
  const h=fini?null:[...(s.history||[])].reverse().find(r=>r&&Array.isArray(r.pair)&&r.pair.includes(s.club)&&Array.isArray(r.score)&&(r.season??s.season)===s.season);
  const r=fini?{cle:s.season+':'+fini.worldContext.id,pair:fini.pair,score:fini.score,style:fini.tactics?.[fini.userSide]}:h?{cle:s.season+':'+(h.fixtureId??h.week+':'+h.pair.join('-')),pair:h.pair,score:h.score,style:s.tactic}:null;
  // Nouveau club : ce qu'il a joué avant l'arrivée du manager ne compte pas.
  if(p.jeu.club!==s.club){p.jeu={saison:s.season,club:s.club,n:{}};if(!fini){p.dernier=r?.cle??null;return;}}
  if(!r||r.cle===p.dernier)return;
  p.dernier=r.cle;
  if(p.jeu.saison!==s.season)p.jeu={saison:s.season,club:s.club,n:{}};
  if(STYLES.includes(r.style))p.jeu.n[r.style]=(p.jeu.n[r.style]||0)+1;
  const m=moi(s),i=r.pair.indexOf(s.club),rival=r.pair[1-i],T=R().supporters,pr=s.pressRelations;
  if(!(r.score[i]<r.score[1-i])||m.clubCoeur===null||!Number.isFinite(pr?.fanTrust))return;
  const derby=typeof isDerby==='function'&&!!isDerby(s,s.clubs?.[s.club]?.id??s.club,s.clubs?.[rival]?.id??rival);
  const d=m.clubCoeur===rival?T.coeur:m.clubCoeur===s.club&&derby?T.derby:0;
  if(d)pr.fanTrust=Math.max(0,Math.min(100,pr.fanTrust+d));
 }
 const rangFormulation=(s,type,cas)=>{
  const l=nativeClubMailData.types[type].formulations.map((x,i)=>[x,i]).filter(([x])=>!cas||(x.passe??x.cas)===cas).map(([,i])=>i),k=type+(cas?'_'+cas:'');
  return {k,f:l[(hash(graine(s)+k)+(s.passeManager.tours[k]||0))%l.length]};
 };
 function ecrire(s,type,cas,cle,scene,vars,plus={}){
  const {k,f}=rangFormulation(s,type,cas);
  if(!nativeSystems.domain('clubMail').deposer(s,type,cle,vars,{tournure:f,...plus}))return false;
  noter(s,scene);if(k!==scene)s.passeManager.tours[k]=(s.passeManager.tours[k]||0)+1;
  return true;
 }
 function premiereLettre(s,jour,quand={}){
  const p=s.passeManager,m=moi(s);
  p.contact=choisirContact(s);p.premiere=jour;
  const c=p.contact;if(!c)return;
  const club=clubDuContact(s),membre=c.sorte==='staff'?staff(s,m.passe==='preparateur'?'fitness':'analyst'):null,role=String(membre?.roleLabel||'');
  ecrire(s,'passe_lettre',m.passe,'debut','lettre',{contact:c.nom,club_contact:club===null?'':s.clubs[club].name,role_contact:role?role.toLowerCase():'du staff'},{...quand,...(club===null?{}:{club}),...(c.sorte==='joueur'?{joueur:c.id}:{})});
 }
 function observe(){
  const s=etat();if(!present(s)||!monde(s)||sansClub(s))return 0;
  compter(s);
  // Carrière à la semaine (simulations) : aucun courrier, mais l'ancien coéquipier est bien sur son banc.
  if(s.worldMode.day===undefined&&s.passeManager.contact===null)s.passeManager.contact=choisirContact(s);
  // Marque `debutCoherent` (02/01/2027) : « Il t'écrit le premier jour » vaut aussi en pré-saison, avant que le courrier du
  // monde n'ait commencé (la lettre attendait sinon la reprise, plus d'un mois après).
  if(s.passeManager.premiere===null&&globalThis.nativeAncienDebutCoherent!==true&&s.worldMode.day!==undefined&&!s.live&&s.phase!=='ended'&&obj(s.clubMail)){
   let pre=null;try{pre=typeof CDPreseason!=='undefined'?CDPreseason.pending(s)?.today??null:null;}catch(e){}
   if(pre){premiereLettre(s,pre,{le:pre});return 1;}
  }
  if(s.worldMode.day===undefined||s.live||s.phase==='ended'||!obj(s.clubMail)||s.clubMail.last===null)return 0;
  let jour=null;try{jour=CDWorldCareer.calendarToday(s);}catch(e){}
  if(!jour)return 0;
  const p=s.passeManager,m=moi(s);
  if(p.premiere===null){premiereLettre(s,jour);return 1;}
  const f=CDWorldCareer.userFixture?.(s);if(!f?.date||f.date!==demain(jour))return 0;
  const rival=f.homeId===s.club?f.awayId:f.homeId,ami=clubDuContact(s);
  if(ami===rival&&libre(s,'retrouvailles'))ecrire(s,'passe_retrouvailles',m.passe,s.season+':'+f.id,'retrouvailles',{contact:p.contact.nom,club_contact:s.clubs[rival].name},{club:rival});
  else if(m.clubCoeur!==null&&m.clubCoeur===rival&&libre(s,'veille'))ecrire(s,'coeur_veille',null,s.season+':'+f.id,'veille',{adversaire:s.clubs[rival].name},{club:rival});
  return 1;
 }
 const demain=j=>{const d=new Date(j+'T12:00:00Z');d.setUTCDate(d.getUTCDate()+1);return d.toISOString().slice(0,10);};

 // ------------------------------------------------------------------ projection, validation
 function project(){
  const s=etat();if(!present(s))return null;
  const c=s.passeManager.contact,club=clubDuContact(s),j=s.passeManager.jeu;
  return {contact:c?{sorte:c.sorte,nom:c.nom,club}:null,jeu:{n:STYLES.reduce((t,k)=>t+(j.n[k]||0),0),styles:{...j.n}}};
 }
 function validate(s){
  const p=s?.passeManager;if(p===undefined)return true;
  const cles=(x,l)=>obj(x)&&Object.keys(x).length===l.length&&l.every(k=>Object.hasOwn(x,k));
  check(cles(p,['version','contact','premiere','dernier','jeu','scenes','tours'])&&p.version===1&&obj(s.identiteManager),'état invalide');
  check(p.contact===null||cles(p.contact,['sorte','id','nom'])&&['entraineur','eleve','joueur','staff'].includes(p.contact.sorte)&&texte(p.contact.id,240)&&texte(p.contact.nom),'contact invalide');
  check((p.premiere===null||/^\d{4}-\d{2}-\d{2}$/.test(p.premiere))&&(p.dernier===null||texte(p.dernier,240)),'dates invalides');
  check(cles(p.jeu,['saison','club','n'])&&int(p.jeu.saison,1,s.season)&&int(p.jeu.club,0,s.clubs.length-1)&&obj(p.jeu.n)&&Object.entries(p.jeu.n).every(([k,n])=>STYLES.includes(k)&&int(n,1,200)),'style joué invalide');
  check(Array.isArray(p.scenes)&&p.scenes.length<=MAX_SCENES&&p.scenes.every(x=>cles(x,['saison','cle'])&&int(x.saison,1,s.season)&&texte(x.cle,40)),'scènes invalides');
  check(obj(p.tours)&&Object.entries(p.tours).every(([k,n])=>texte(k,60)&&int(n,1,100000)),'tournures invalides');
  return true;
 }
 return {project,validate,activer,observe,causerie,banc,lecture,entretien,paroleRompue,entretienStaff,patience,charge,banDete,convoque,question,questionPosee,supporters,clubAmi,ecartDeStyle,execute(){throw Error('Aucune commande du passé du manager.');},installHooks(){return true;}};
}
module.exports={files,commands,factory,prelude};
