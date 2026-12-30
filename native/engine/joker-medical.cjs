'use strict';
// Joker médical du club du manager (règlement 2026-27). Les jokers des clubs gérés restent dans club-directions.cjs.
//
// Marqueur : S.jokerMedical, posé à la création seulement (worker.cjs). Sans lui, rien n'est lu ni écrit : une ancienne
// sauvegarde se rejoue à l'identique. Aucun tirage dans le flux de hasard du moteur (empreintes seulement).
//
// Droit : un professionnel du club, blessé avant le 14 mars, absent au moins trois mois (début → retour prévu). Dossier
// jusqu'au 31 mars, contrat jusqu'au 6 avril (après le 31 mars : dossier déposé obligatoire). Le joker arrive tout de
// suite, jusqu'au retour prévu du blessé (30 juin au plus). Le blessé ne revient ni avant trois mois ni avant le
// 1er octobre. Deux jokers par saison, première ligne sans limite. Un joueur sous contrat ailleurs repart dans son club.
// Plafond salarial : le joker compte, sauf un par saison pour un blessé en sélection. Un joueur non formé en France prend
// une place de non formé en France (celle du blessé s'il en occupe une).
//
// Discussion de contrat (affaires-transferts.cjs, affaire marquée `joker`) : jokerMedicalConditions(playerId, blesseId,
// salary) donne la demande, la date de fin imposée et ce qui bloque (lecture pure).
// Branchement d'une négociation : jokerMedicalSigner({playerId, blesseId, salary}, {salaireConvenu:true}) signe après un
// accord obtenu ailleurs ; jokerMedicalAccepte(playerId, salary) est la réponse minimale du joueur, remplaçable.
//
// Sauvegarde : S.jokerMedical = {version:1, absences:{idBlessé:{debut, retour, selection, club}}, contrats:[{playerId,
//  blesseId, saison, club, origine:null|idClub, signe, retourMin, fin, salaire, premiereLigne, horsPlafond, avant,
//  termine:null|date, motif:null|'echeance'|'retour'|'saison'|'depart'}], dossiers:{idBlessé:date}, refus:{idJoueur:saison}}.
// Projection : clubLife.jokerMedical (absente sans le marqueur) ; lecture pure.
const files=Object.freeze([]),commands=Object.freeze(['joker_dossier','joker_signer']);
function factory(){
 const DAY=86400000,MAX=2,MOIS_ABSENCE=3,CANDIDATS=4,HISTORIQUE=40;
 const LIMITES=Object.freeze({blessure:'03-14',dossier:'03-31',contrat:'04-06',fin:'06-30',retour:'10-01'});
 const MOTIFS=['echeance','retour','saison','depart'];
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const date=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const check=(ok,msg)=>{if(!ok)throw Error('Joker médical : '+msg+'.');};
 const requis=(ok,msg)=>{if(!ok)throw Error(msg);};
 const jours=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/DAY);
 const plus=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*DAY).toISOString().slice(0,10);
 const plusMois=(d,n)=>{const x=new Date(d+'T00:00:00Z'),j=x.getUTCDate();x.setUTCDate(1);x.setUTCMonth(x.getUTCMonth()+n);
  x.setUTCDate(Math.min(j,new Date(Date.UTC(x.getUTCFullYear(),x.getUTCMonth()+1,0)).getUTCDate()));return x.toISOString().slice(0,10);};
 const hash=str=>{let h=2166136261;for(let i=0;i<str.length;i++){h^=str.charCodeAt(i);h=Math.imul(h,16777619)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;return h>>>0;};
 const etat=()=>typeof S==='undefined'?null:S;
 const actif=s=>!!s&&s.jokerMedical?.version===1&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s);
 const aujourdhui=s=>{try{const d=CDWorldCareer.calendarToday(s);return date(d)?d:null;}catch(e){return null;}};
 const graine=s=>Number.isInteger(s?.careerVariation?.seed)?s.careerVariation.seed:0;
 // Les deux divisions professionnelles françaises (le quota n'est relevé qu'à la première semaine : on lit le championnat).
 const soumis=(s,clubId=s.club)=>['elite','accession'].includes(CDWorldCareer.leagueId(s,clubId));
 const forme=(s,p)=>typeof CDJiff!=='undefined'&&CDJiff.isJiff(s,p);
 // Dates de la saison en cours (de juillet à juin).
 function dates(auj){
  const an=Number(auj.slice(0,4))-(auj.slice(5)<'07-01'?1:0);
  return {blessure:(an+1)+'-'+LIMITES.blessure,dossier:(an+1)+'-'+LIMITES.dossier,contrat:(an+1)+'-'+LIMITES.contrat,fin:(an+1)+'-'+LIMITES.fin,retour:an+'-'+LIMITES.retour};
 }
 const retourMinimum=(debut,auj)=>{const trois=plusMois(debut,MOIS_ABSENCE),oct=dates(auj).retour;return trois>oct?trois:oct;};
 const finImposee=(a,auj)=>{const min=retourMinimum(a.debut,auj),r=a.retour>min?a.retour:min,max=dates(auj).fin;return r<max?r:max;};
 const slotDe=p=>Math.max(0,POS.indexOf(p.pos));
 const premiereLigne=p=>slotDe(p)<3;
 // naturalSlot et non slotEligible (qui admet tout joueur partout) : le joker se prend au poste du blessé.
 const trouve=(s,id)=>s.clubs[s.club].players.find(p=>p.id===id)||null;
 const enCours=s=>actif(s)?s.jokerMedical.contrats.filter(c=>c.termine===null):[];
 const deLaSaison=s=>s.jokerMedical.contrats.filter(c=>c.saison===s.season&&c.club===s.club);
 const eligible=(a,auj)=>a.debut<dates(auj).blessure&&a.retour>=plusMois(a.debut,MOIS_ABSENCE);
 const estJoker=id=>{const s=etat();return !!s&&enCours(s).some(c=>c.playerId===id);};
 const libreAbsence=(s,id)=>!enCours(s).some(c=>c.blesseId===id)&&!deLaSaison(s).some(c=>c.blesseId===id);

 // ------------------------------------------------------------------ absences, retours, départs
 function debutAbsence(s,p,auj){
  if(date(p.injuryDate)&&p.injuryDate<=auj)return p.injuryDate;
  const l=s.testsPhysiques?.historique?.[p.id],e=Array.isArray(l)?l[l.length-1]:null;
  return e&&e.f===null&&date(e.d)&&e.d<=auj?e.d:auj;
 }
 const enSelection=(s,p,d)=>{try{return typeof CDWorldCareer.clubReleaseOn==='function'&&!!CDWorldCareer.clubReleaseOn(s,p.id,d);}catch(e){return false;}};
 function releve(s,auj){
  const st=s.jokerMedical,presents=new Set();
  for(const p of s.clubs[s.club].players){
   if(!(Number(p.injury)>0)||estJoker(p.id))continue;
   presents.add(p.id);
   const estime=plus(auj,Math.ceil(Number(p.injury))*7),a=st.absences[p.id];
   if(!a||a.club!==s.club){const debut=debutAbsence(s,p,auj);st.absences[p.id]={debut,retour:estime,selection:enSelection(s,p,debut),club:s.club};continue;}
   if(date(p.injuryDate)&&p.injuryDate<a.debut&&jours(p.injuryDate,a.debut)<=7)a.debut=p.injuryDate;
   // Le compteur de semaines ne bouge qu'une fois par semaine : le retour prévu ne change qu'à une semaine d'écart.
   if(Math.abs(jours(a.retour,estime))>=7)a.retour=estime;
  }
  for(const id of Object.keys(st.absences))if(!presents.has(id)){delete st.absences[id];delete st.dossiers[id];}
 }
 // Le blessé remplacé reste indisponible jusqu'à son retour minimum.
 function retenir(s,c,auj){
  const p=S.clubs[c.club]?.players.find(x=>x.id===c.blesseId);
  if(!p||auj>=c.retourMin)return;
  const semaines=Math.ceil(jours(auj,c.retourMin)/7);
  if(Number(p.injury)<semaines)p.injury=semaines;
 }
 function sansOffres(s,id){
  if(!s.economy)return;
  if(s.economy.listings)delete s.economy.listings[id];
  if(s.economy.offers?.some(o=>o.playerId===id))s.economy.offers=s.economy.offers.filter(o=>o.playerId!==id);
 }
 function terminer(s,c,motif,auj){
  const mien=s.clubs[c.club],p=mien?.players.find(x=>x.id===c.playerId);
  c.termine=auj;c.motif=p?motif:'depart';
  if(!p)return;
  mien.players=mien.players.filter(x=>x.id!==p.id);
  p.salary=c.avant.salary;p.contractEnd=c.avant.contractEnd;
  for(const k of ['joinedSeason','joinedRound','price','formerClub']){if(c.avant[k]===null)delete p[k];else p[k]=c.avant[k];}
  const origine=c.origine===null?null:s.clubs[c.origine];
  if(origine)origine.players.push(p);
  else{p.contractEnd=null;if(!s.economy.freeAgents.some(x=>x.id===p.id))s.economy.freeAgents.push(p);}
  sansOffres(s,p.id);
  if(c.club===s.club){
   s.lineup=s.lineup.map(x=>x===p.id?null:x);s.reserves=s.reserves.map(x=>x===p.id?null:x);
   if(typeof repairSheet==='function')repairSheet();
   if(typeof news==='function')news(p.name+' quitte le club : son contrat de joker médical est terminé.');
  }
 }
 // Après chaque commande (worker.cjs), avant le courrier du jour.
 function observe(){
  const s=etat();
  if(!actif(s)||s.live&&!s.live.finished)return 0;
  const auj=aujourdhui(s);if(!auj)return 0;
  let n=0;
  for(const c of enCours(s)){
   const joueur=s.clubs[c.club]?.players.find(x=>x.id===c.playerId),blesse=s.clubs[c.club]?.players.find(x=>x.id===c.blesseId);
   if(!joueur){c.termine=auj;c.motif='depart';n++;continue;}
   if(c.saison!==s.season){terminer(s,c,'saison',auj);n++;continue;}
   if(auj>=c.fin){terminer(s,c,'echeance',auj);n++;continue;}
   retenir(s,c,auj);
   if(blesse&&!(Number(blesse.injury)>0)&&auj>=c.retourMin){terminer(s,c,'retour',auj);n++;continue;}
   sansOffres(s,c.playerId);
  }
  releve(s,auj);
  // Droit ouvert avant la première semaine : statuts de formation posés tout de suite (calcul sans tirage).
  if(typeof CDJiff!=='undefined'&&s.jiff?.version!==1&&soumis(s)&&Object.values(s.jokerMedical.absences).some(a=>eligible(a,auj)))CDJiff.initialize(s);
  return n;
 }

 // ------------------------------------------------------------------ règles d'un candidat
 const masseCompteur=s=>{const hors=horsPlafondHebdo(s.club);return ((typeof budgetMasse==='function'?budgetMasse(s.clubs[s.club]):s.clubs[s.club].players.reduce((n,p)=>n+p.salary,0))-hors)*52;};
 const plafondClub=s=>typeof budgetPlafondAnnuel==='function'?budgetPlafondAnnuel(s.clubs[s.club]):null;
 // Salaire hebdomadaire du joker hors plafond encore au club.
 function horsPlafondHebdo(clubId){
  const s=etat();if(!actif(s))return 0;
  return enCours(s).filter(c=>c.club===clubId&&c.horsPlafond).reduce((n,c)=>n+c.salaire,0);
 }
 // Clôture des comptes : le joker hors plafond resté jusqu'au bout est dans la masse relevée ; montant annuel à retirer.
 function horsPlafondCloture(clubId,saison){
  const s=etat();if(!actif(s))return 0;
  return s.jokerMedical.contrats.filter(c=>c.club===clubId&&c.saison===saison&&c.horsPlafond&&(c.termine===null||c.motif==='saison')).reduce((n,c)=>n+c.salaire*52,0);
 }
 const maxNonFormes=s=>{const cible=CDJiff.quota(s,s.club)?.target;return cible===13?15:cible===14.5?14:13;};
 function nonFormes(s){
  // Le joker non formé en France d'un blessé qui l'est aussi occupe la même place.
  const partagees=enCours(s).filter(c=>{const a=trouve(s,c.playerId),b=trouve(s,c.blesseId);return a&&b&&!forme(s,a)&&!forme(s,b);}).length;
  return {utilises:s.clubs[s.club].players.filter(p=>!forme(s,p)).length-partagees,max:maxNonFormes(s)};
 }
 function chercher(s,playerId){
  const libre=s.economy?.freeAgents?.find(p=>p.id===playerId);
  if(libre)return {p:libre,origine:null};
  for(const c of s.clubs){if(c.id===s.club)continue;const p=c.players.find(x=>x.id===playerId);if(p)return {p,origine:c};}
  return null;
 }
 function engage(s,p){
  return !!s.venteJoueurs?.accords?.some(a=>a.playerId===p.id)||!!s.clubDirections?.loans?.some(l=>l.playerId===p.id)
   ||typeof preContratSigne==='function'&&!!preContratSigne(p.id)||typeof calRetraite==='function'&&calRetraite(p);
 }
 const disponible=(s,p)=>!(Number(p.injury)>0)&&p.age>=18&&!engage(s,p);
 const plancher=()=>typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000;
 // Salaire hebdomadaire demandé pour la durée du joker.
 function demande(s,p,origine){
  const base=origine?Math.round(p.salary*1.1/100)*100:typeof askingWage==='function'?askingWage(p,'recruit'):p.salary;
  return Math.max(plancher(),Math.min(CONTRACT_MAX_WEEKLY_WAGE,Math.round(base)));
 }
 function accepte(playerId,salaire){
  const s=etat(),x=s&&chercher(s,playerId);
  return !!x&&Number.isInteger(salaire)&&salaire>=demande(s,x.p,x.origine);
 }
 // Son club le laisse-t-il partir ? Un titulaire part rarement. Réponse fixée pour la saison, jamais montrée avant.
 function clubRefuse(s,p,origine){
  const slot=slotDe(p),devant=origine.players.filter(q=>q.id!==p.id&&!(Number(q.injury)>0)&&naturalSlot(q,slot)&&roleNote(q)>roleNote(p)).length;
  return hash('joker-club|'+graine(s)+'|'+s.season+'|'+origine.id+'|'+p.id)%100<[90,65,35,15][Math.min(devant,3)];
 }
 function conditions(s,p,origine,blesse,absence,salaire){
  const horsPlafond=absence.selection&&!deLaSaison(s).some(c=>c.horsPlafond);
  const masseApres=masseCompteur(s)+(horsPlafond?0:salaire*52),plafond=plafondClub(s),places=nonFormes(s),formeFrance=forme(s,p);
  let verrou=null,raison='';
  if(s.jokerMedical.refus[p.id]===s.season&&origine){verrou='refus_club';raison='Refus de son club';}
  // Très bon libre qui attend mieux au début de la saison (ai-roster-cycle.js) ; en joker, le rôle ne compte pas.
  else if(!origine&&typeof aiRosterLibreRefus==='function'&&aiRosterLibreRefus(p,'titulaire')){verrou='offre';raison='Il attend une meilleure offre';}
  else if(!horsPlafond&&plafond!==null&&masseApres>plafond){verrou='plafond';raison='Plafond salarial dépassé';}
  else if(!formeFrance&&forme(s,blesse)&&places.utilises+1>places.max){verrou='non_forme';raison='Plus de place de non formé en France';}
  else if(typeof a2rRefusRecrue==='function'){const r=(typeof a2rRefusSansBudget==='function'?a2rRefusSansBudget:a2rRefusRecrue)(salaire);if(r){verrou='gestion';raison=r;}}
  return {horsPlafond,masseApres,plafond,formeFrance,verrou,raison};
 }
 // Date de retour annoncée partout : jamais avant le retour minimum (le blessé remplacé est retenu jusque-là).
 const retourPrevu=(a,auj)=>{const min=retourMinimum(a.debut,auj);return a.retour>min?a.retour:min;};
 // Droit ouvert pour ce blessé, aujourd'hui : '' ou la raison.
 function fermeture(s,p,auj){
  const a=s.jokerMedical.absences[p?.id],d=dates(auj);
  if(!soumis(s))return 'Joker médical indisponible dans ce championnat.';
  if(!p||!a||a.club!==s.club||!(Number(p.injury)>0)||!eligible(a,auj))return 'Aucun joker médical pour ce joueur.';
  if(!libreAbsence(s,p.id))return 'Son joker médical a déjà été engagé.';
  if(auj>d.contrat||auj>d.dossier&&!s.jokerMedical.dossiers[p.id])return 'Date limite dépassée.';
  if(!premiereLigne(p)&&deLaSaison(s).filter(c=>!c.premiereLigne).length>=MAX)return 'Les deux jokers médicaux de la saison sont engagés.';
  return '';
 }
 // Conditions d'une discussion de contrat avec un candidat, pour ce blessé et ce salaire (lecture pure).
 function conditionsDiscussion(playerId,blesseId,salaire){
  const s=etat();if(!actif(s))return null;
  const auj=aujourdhui(s),x=chercher(s,playerId),blesse=trouve(s,blesseId);
  if(!auj||!x)return null;
  const {p,origine}=x,ferme=fermeture(s,blesse,auj),a=s.jokerMedical.absences[blesseId],mini=plancher();
  const base={nom:p.name,poste:p.pos,age:p.age,origineId:origine?origine.id:null,origineNom:origine?origine.name:null,plancher:mini,demande:demande(s,p,origine),fin:null,horsPlafond:false,blocage:null};
  if(ferme)return {...base,blocage:{code:'joker',raison:ferme}};
  if(!disponible(s,p)||!naturalSlot(p,slotDe(blesse)))return {...base,blocage:{code:'indisponible',raison:'Ce joueur ne peut pas être joker à ce poste.'}};
  const k=conditions(s,p,origine,blesse,a,Number.isInteger(salaire)?salaire:mini);
  return {...base,fin:finImposee(a,auj),horsPlafond:k.horsPlafond,blocage:k.verrou?{code:k.verrou,raison:k.raison+'.'}:null};
 }
 function deposer(playerIdBlesse){
  const s=etat();requis(actif(s)&&!s.live,'Joker médical indisponible.');
  const auj=aujourdhui(s),p=trouve(s,playerIdBlesse),raison=fermeture(s,p,auj);
  requis(!raison,raison);requis(auj<=dates(auj).dossier,'Date limite du dossier dépassée.');
  s.jokerMedical.dossiers[p.id]??=auj;
  return {jokerMedical:{status:'dossier',blesseId:p.id,date:s.jokerMedical.dossiers[p.id]}};
 }
 // Signature : {playerId, blesseId, salary}. options.salaireConvenu : accord déjà obtenu du joueur.
 // Un refus (joueur ou son club) se lit dans la réponse ; une règle non respectée lève une erreur.
 function signer(payload,options={}){
  const s=etat();requis(actif(s)&&!s.live&&s.phase!=='ended','Joker médical indisponible.');
  const {playerId,blesseId,salary}=payload||{};
  const auj=aujourdhui(s),blesse=trouve(s,blesseId),ferme=fermeture(s,blesse,auj);
  requis(!ferme,ferme);
  requis(Number.isInteger(salary)&&salary>=plancher()&&salary<=CONTRACT_MAX_WEEKLY_WAGE,'Salaire hebdomadaire invalide.');
  const x=chercher(s,playerId);
  requis(x&&disponible(s,x.p)&&naturalSlot(x.p,slotDe(blesse)),'Ce joueur ne peut pas être joker à ce poste.');
  const {p,origine}=x,a=s.jokerMedical.absences[blesse.id],k=conditions(s,p,origine,blesse,a,salary);
  requis(!k.verrou,k.raison+'.');
  const reponse=status=>({jokerMedical:{status,playerId:p.id,blesseId:blesse.id,salary,message:status==='refus_joueur'?p.name+' demande davantage.':status==='refus_club'?origine.name+' refuse de laisser partir '+p.name+'.':p.name+' rejoint le club.'}});
  if(options.salaireConvenu!==true&&!accepte(p.id,salary))return reponse('refus_joueur');
  if(origine&&clubRefuse(s,p,origine)){s.jokerMedical.refus[p.id]=s.season;return reponse('refus_club');}
  const contrat={playerId:p.id,blesseId:blesse.id,saison:s.season,club:s.club,origine:origine?origine.id:null,signe:auj,
   retourMin:retourMinimum(a.debut,auj),fin:finImposee(a,auj),salaire:salary,premiereLigne:premiereLigne(blesse),horsPlafond:k.horsPlafond,
   avant:{salary:p.salary,contractEnd:p.contractEnd??null,joinedSeason:p.joinedSeason??null,joinedRound:p.joinedRound??null,price:p.price??null,formerClub:p.formerClub??null},
   termine:null,motif:null};
  if(origine){origine.players=origine.players.filter(q=>q.id!==p.id);p.formerClub=origine.name;}
  else{s.economy.freeAgents=s.economy.freeAgents.filter(q=>q.id!==p.id);s.market=(s.market||[]).filter(q=>q.id!==p.id);}
  for(const key of Object.keys(s.economy.talks||{}))if(s.economy.talks[key]?.playerId===p.id)delete s.economy.talks[key];
  p.salary=salary;p.contractEnd=s.season;p.joinedSeason=s.season;p.joinedRound=s.round;
  s.clubs[s.club].players.push(p);
  s.jokerMedical.contrats.push(contrat);
  if(s.jokerMedical.contrats.length>HISTORIQUE)s.jokerMedical.contrats=s.jokerMedical.contrats.slice(-HISTORIQUE);
  retenir(s,contrat,auj);
  if(typeof news==='function')news(p.name+' s’engage comme joker médical de '+blesse.name+'.');
  return reponse('signe');
 }
 function execute(command,payload){
  if(command==='joker_dossier')return deposer(payload?.blesseId);
  if(command==='joker_signer')return signer(payload);
  throw Error('Commande de joker médical inconnue.');
 }

 // ------------------------------------------------------------------ lecture
 function candidats(s,blesse,absence){
  const slot=slotDe(blesse),seed=graine(s)+'|'+s.season+'|';
  // Avis du recruteur : jamais la note exacte.
  const avis=p=>roleNote(p)+hash('joker-avis|'+seed+p.id)%9-4;
  const plafondNiveau=roleNote(blesse)+4;
  const tri=liste=>liste.map(x=>({...x,n:avis(x.p)})).filter(x=>x.n<=plafondNiveau).sort((a,b)=>b.n-a.n||(a.p.id<b.p.id?-1:1)).slice(0,CANDIDATS);
  const libres=(s.economy?.freeAgents||[]).filter(p=>naturalSlot(p,slot)&&disponible(s,p)).map(p=>({p,origine:null}));
  const ailleurs=[];
  for(const c of s.clubs){
   if(c.id===s.club)continue;
   const poste=c.players.filter(p=>naturalSlot(p,slot)).sort((a,b)=>roleNote(b)-roleNote(a)||(a.id<b.id?-1:1));
   // Ni son titulaire ni son premier remplaçant, et le club garde deux joueurs au poste.
   for(const p of poste.slice(2))if(disponible(s,p)&&p.contractEnd!=null&&p.contractEnd>=s.season)ailleurs.push({p,origine:c});
  }
  // Retenu en sélection aujourd'hui ou au prochain match : il manquerait aussitôt signé, la liste le dit avant.
  const auj=aujourdhui(s),retenu=id=>{try{return (auj&&CDWorldCareer.clubReleaseOn(s,id,auj))||CDWorldCareer.clubReleaseOn(s,id)||null;}catch(e){return null;}};
  return [...tri(libres),...tri(ailleurs)].map(({p,origine})=>{
   const salaire=demande(s,p,origine),k=conditions(s,p,origine,blesse,absence,salaire);
   // Présentation comme sur le marché : la frontière de connaissance (player-knowledge.cjs) masque ensuite ce que le
   // staff ne sait pas, et tire de là l'estimation affichée.
   const copie=JSON.parse(JSON.stringify(p)),fiche=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(copie):{};
   return {...fiche,...(p.appearanceId===undefined?{}:{appearanceId:p.appearanceId}),...(p.appearanceBankVersion===undefined?{}:{appearanceBankVersion:p.appearanceBankVersion}),
    rating:p.rating,condition:p.condition??null,playerId:p.id,name:p.name,pos:p.pos,age:p.age,...(retenu(p.id)?{enSelection:retenu(p.id).through}:{}),origine:origine?'club':'libre',clubId:origine?origine.id:null,clubName:origine?origine.name:null,
    salaire,formeFrance:k.formeFrance,masseApres:k.masseApres,horsPlafond:k.horsPlafond,verrou:k.verrou,raison:k.raison};
  });
 }
 function ligneContrat(s,c){
  const nom=id=>(s.clubs[c.club]?.players.find(p=>p.id===id)||chercher(s,id)?.p)?.name??null;
  return {playerId:c.playerId,nom:nom(c.playerId),blesseId:c.blesseId,blesseNom:nom(c.blesseId),clubOrigine:c.origine===null?null:s.clubs[c.origine]?.name??null,
   salaire:c.salaire,signe:c.signe,fin:c.fin,retourMinimum:c.retourMin,premiereLigne:c.premiereLigne,horsPlafond:c.horsPlafond,termine:c.termine,motif:c.motif};
 }
 // Blessés qui ouvrent le droit aujourd'hui (courrier du médecin compris) ou qui ont leur joker.
 function ouvertures(s){
  if(!actif(s)||!soumis(s))return [];
  const auj=aujourdhui(s);if(!auj)return [];
  return s.clubs[s.club].players.filter(p=>!fermeture(s,p,auj)).map(p=>{const a=s.jokerMedical.absences[p.id];return {playerId:p.id,name:p.name,pos:p.pos,debut:a.debut,retour:retourPrevu(a,auj),limite:s.jokerMedical.dossiers[p.id]?dates(auj).contrat:dates(auj).dossier};});
 }
 // Recherche ciblée (recherche-ciblee.cjs), type « joker » : raison de la fermeture ('' si un blessé ouvre droit), et
 // joueur qui pourrait être le joker d'un de ces blessés (règles de la liste des candidats, hors réponse et argent).
 function jokerFerme(s){if(!actif(s))return 'Joker médical indisponible.';return ouvertures(s).length?'':'Aucun blessé n’ouvre droit au joker.';}
 function jokerPossible(s,p,origine){
  if(!actif(s)||!disponible(s,p))return false;
  return ouvertures(s).some(o=>{
   const b=s.clubs[s.club].players.find(q=>q.id===o.playerId),slot=b?slotDe(b):-1;
   if(slot<0||!naturalSlot(p,slot))return false;if(!origine)return true;
   if(!(p.contractEnd!=null&&p.contractEnd>=s.season))return false;
   // Ni son titulaire ni son premier remplaçant.
   return origine.players.filter(q=>q.id!==p.id&&naturalSlot(q,slot)&&(roleNote(q)>roleNote(p)||roleNote(q)===roleNote(p)&&q.id<p.id)).length>=2;
  });
 }
 function project(){
  const s=etat();
  if(!actif(s))return undefined;
  const auj=aujourdhui(s);if(!auj)return undefined;
  const d=dates(auj),ouvert=soumis(s),saison=deLaSaison(s),pris=saison.filter(c=>!c.premiereLigne).length;
  const absents=!ouvert?[]:s.clubs[s.club].players.flatMap(p=>{
   const a=s.jokerMedical.absences[p.id];
   if(!a||a.club!==s.club||!(Number(p.injury)>0))return [];
   const c=saison.find(x=>x.blesseId===p.id);
   if(!c&&!eligible(a,auj))return [];
   const raison=c?'':fermeture(s,p,auj);
   return [{playerId:p.id,name:p.name,pos:p.pos,debut:a.debut,retour:retourPrevu(a,auj),retourMinimum:retourMinimum(a.debut,auj),finJoker:c?c.fin:finImposee(a,auj),
    premiereLigne:premiereLigne(p),selection:a.selection,formeFrance:forme(s,p),dossier:s.jokerMedical.dossiers[p.id]??null,
    ouvert:!c&&!raison,raison,joker:c?ligneContrat(s,c):null,candidats:c||raison?[]:candidats(s,p,a)}];
  });
  return {available:ouvert,aujourdhui:auj,
   compteur:{utilises:pris,max:MAX,restants:Math.max(0,MAX-pris),premiereLigne:saison.length-pris,horsPlafondUtilise:saison.some(c=>c.horsPlafond)},
   dates:{limiteBlessure:d.blessure,limiteDossier:d.dossier,limiteContrat:d.contrat,finMax:d.fin,retourAuPlusTot:d.retour},
   frise:[{cle:'retour',date:d.retour},{cle:'blessure',date:d.blessure},{cle:'dossier',date:d.dossier},{cle:'contrat',date:d.contrat},{cle:'fin',date:d.fin}],
   masse:ouvert?masseCompteur(s):null,plafond:ouvert?plafondClub(s):null,nonFormes:ouvert?nonFormes(s):null,
   absents,contrats:saison.map(c=>ligneContrat(s,c))};
 }
 function validate(s){
  if(!s||s.jokerMedical===undefined)return true;
  const st=s.jokerMedical;
  check(obj(st)&&st.version===1&&obj(st.absences)&&Array.isArray(st.contrats)&&st.contrats.length<=HISTORIQUE&&obj(st.dossiers)&&obj(st.refus),'état invalide');
  for(const a of Object.values(st.absences))check(obj(a)&&date(a.debut)&&date(a.retour)&&typeof a.selection==='boolean'&&Number.isInteger(a.club),'absence invalide');
  for(const c of st.contrats)check(obj(c)&&typeof c.playerId==='string'&&typeof c.blesseId==='string'&&Number.isInteger(c.saison)&&Number.isInteger(c.club)&&!!s.clubs[c.club]
   &&(c.origine===null||!!s.clubs[c.origine])&&date(c.signe)&&date(c.retourMin)&&date(c.fin)&&Number.isInteger(c.salaire)&&c.salaire>0&&typeof c.premiereLigne==='boolean'&&typeof c.horsPlafond==='boolean'
   &&obj(c.avant)&&(c.termine===null&&c.motif===null||date(c.termine)&&MOTIFS.includes(c.motif)),'contrat invalide');
  for(const d of Object.values(st.dossiers))check(date(d),'dossier invalide');
  for(const n of Object.values(st.refus))check(Number.isInteger(n),'refus invalide');
  return true;
 }
 function installHooks(){
  globalThis.jokerMedicalSigner=signer;
  globalThis.jokerMedicalAccepte=accepte;
  globalThis.jokerMedicalConditions=conditionsDiscussion;
  globalThis.jokerMedicalEst=estJoker;
  globalThis.jokerMedicalHorsPlafondHebdo=horsPlafondHebdo;
  globalThis.jokerMedicalHorsPlafondCloture=horsPlafondCloture;
  // 1er juillet (calendrier-mutations.cjs) : les jokers repartent avant les fins de contrat du jour.
  globalThis.jokerMedicalFinSaison=()=>{const s=etat();if(!actif(s)||s.live&&!s.live.finished)return;const auj=aujourdhui(s);if(auj)for(const c of enCours(s))terminer(s,c,'saison',auj);};
  // Fin de saison : les jokers repartent avant les échéances de contrat.
  const avancer=globalThis.advanceSeason;
  if(typeof avancer==='function'&&!avancer.__jokerMedical){
   const wrapped=function(){const s=etat();if(actif(s)&&s.phase==='ended'&&!s.live){const auj=aujourdhui(s);if(auj)for(const c of enCours(s))terminer(s,c,'saison',auj);}return avancer.apply(this,arguments);};
   Object.assign(wrapped,avancer);wrapped.__jokerMedical=true;globalThis.advanceSeason=wrapped;
  }
  return true;
 }
 return {project,validate,execute,installHooks,observe,ouvertures,signer,accepte,estJoker,jokerFerme,jokerPossible,_tests:{clubRefuse}};
}
module.exports={files,commands,factory};
