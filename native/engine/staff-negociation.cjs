'use strict';
// Négociation d'un contrat du staff (maquette B choisie par Léo le 07/12/2026) : demande, offre, contre-offre, quatre
// offres au plus, montants libres, offre contre offre.
//
// Règles :
//  - Montants écrits à la semaine (salaire du jeu sur 52 semaines) ; le contrat paie le montant par paie correspondant
//    (staff-employment.cjs, champ `nego`), la prime de signature et les clauses passent par la trésorerie du club.
//  - Il répond selon son caractère, sa priorité, les autres clubs intéressés et une part de hasard issue de la graine de
//    carrière (aucun tirage dans le flux de hasard). Sa limite n'est jamais montrée.
//  - Une offre qui couvre sa dernière demande est toujours acceptée. Sinon il contre-propose, se tend si l'offre est trop
//    basse, et rompt à la quatrième offre refusée. Un candidat avec d'autres clubs intéressés signe ailleurs à la
//    rupture ; sinon il reste libre. Dans les deux cas, plus de discussion avec lui avant la saison suivante.
//  - Club qui ne peut pas payer sa demande : un membre en poste se reconduit toujours à ce qu'il coûte déjà (même salaire,
//    sans prime ni clause). Une prolongation sans surcoût ne demande jamais de réserve ; au coût actuel, sans contrat
//    rémunéré, elle reste la prolongation ordinaire du staff (aucun passage en contrats payés).
//  - Clauses : « formation » (4 semaines de salaire à la signature, niveau + 2), « maintien » (6 semaines de salaire à
//    chaque fin de saison sans relégation), « relegation » (il part libre si le club descend).
//  - Rejeu : seules ses deux commandes écrivent S.staffNegociation ; sans elles une carrière est inchangée, et aucune
//    marque n'est ajoutée aux lignes du journal.
const files=Object.freeze([]),commands=Object.freeze(['staff_nego_offre','staff_nego_rompre']);
function factory(){
 const MAX_OFFRES=4,MAX_DOSSIERS=48,CLAUSES=['formation','maintien','relegation'];
 const COUT=Object.freeze({formation:4,maintien:6}),GAIN_FORMATION=2;
 // Clause de formation : +1 à +3 selon « Détermination » (attributs-staff.cjs) ; +2 sans attributs.
 const gainFormation=(s,p)=>typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.formation(p,GAIN_FORMATION,s):GAIN_FORMATION;
 const TEMPERAMENTS=['exigeant','pose','ambitieux','loyal'],PRIORITES=['salaire','duree','prime'];
 const PROFILS=Object.freeze({
  exigeant:{marge:1.18,prime:3,saisons:2,seuil:.965,usure:.006,pas:.25,humeur:2},
  ambitieux:{marge:1.14,prime:4,saisons:1,seuil:.945,usure:.01,pas:.35,humeur:3},
  pose:{marge:1.07,prime:2,saisons:2,seuil:.91,usure:.02,pas:.55,humeur:3},
  loyal:{marge:1.05,prime:1,saisons:3,seuil:.915,usure:.015,pas:.45,humeur:3}});
 const check=(ok,msg)=>{if(!ok)throw Error('Négociation du staff : '+msg+'.');};
 const copy=x=>JSON.parse(JSON.stringify(x)),object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const int=(v,a,b)=>Number.isSafeInteger(v)&&v>=a&&v<=b,id=v=>typeof v==='string'&&/^[A-Za-z0-9:._-]{1,240}$/.test(v);
 const hache=t=>{let h=2166136261;for(const c of String(t))h=Math.imul(h^c.codePointAt(0),16777619)>>>0;h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;return h>>>0;};
 const borne=(x,a,b)=>Math.max(a,Math.min(b,x)),pas10=x=>Math.round(x/10)*10,pas100=x=>Math.round(x/100)*100;
 const etat=()=>typeof S==='undefined'?null:S;
 const graine=s=>Number.isInteger(s?.careerVariation?.seed)?s.careerVariation.seed:0;
 const week=s=>s.worldMode?.week??s.round;
 const context=s=>({season:s.season,week:week(s),club:s.club});
 const people=s=>(s?.staffCareer?.people||[]).flat();
 const emploi=()=>nativeSystems.domain('staffEmployment');
 const actif=s=>!!s?.worldMode&&s.staffCareer?.version===1&&Array.isArray(s.staffCareer.people);
 const ouvert=s=>actif(s)&&!s.live&&s.phase==='league';
 const paies=s=>typeof wageForecastWeeks==='function'?wageForecastWeeks(s):29;
 const hebdo=(s,parPaie)=>Math.round(parPaie*paies(s)/52),parPaie=(s,semaine)=>Math.round(semaine*52/paies(s));
 const dossierDe=(s,staffId)=>s.staffNegociation?.dossiers.find(d=>d.staffId===staffId&&d.club===s.club&&d.season===s.season)||null;
 const termes=o=>({salaire:o.salaire,saisons:o.saisons,prime:o.prime,clauses:[...o.clauses]});

 // Durées possibles, comme le devis du staff (staff-career.cjs) ; null : ni embauche ni prolongation.
 function durees(s,p){
  const max=Math.max(0,Math.min(3,p.retireAge-p.age)),min=p.clubId===s.club?Math.max(1,p.contractEnd-s.season+2):1;
  if(p.clubId!==null&&p.clubId!==s.club)return null;
  return max>=min?{min,max}:null;
 }
 // Autres clubs intéressés par ce membre cette saison (0 à 3), plus nombreux pour les bons profils.
 function rivaux(s,p){
  const h=hache('rivaux:'+graine(s)+':'+s.season+':'+p.id);
  return borne(Math.floor((p.level-55)/10)+(h%3===0?1:0)-(h%5===0?1:0),0,3);
 }
 const temperament=(s,p)=>TEMPERAMENTS[hache('caractere:'+graine(s)+':'+p.id)%TEMPERAMENTS.length];
 const priorite=(s,p)=>PRIORITES[hache('priorite:'+graine(s)+':'+p.id)%PRIORITES.length];
 // Tout ce qui se déduit d'un membre cette saison : sa demande d'ouverture, les bornes de saisie, son caractère.
 function profil(s,p){
  const d=durees(s,p);if(!d)return null;
  const t=temperament(s,p),prio=priorite(s,p),R=PROFILS[t],n=rivaux(s,p),renew=p.clubId===s.club;
  const h=hache('demande:'+graine(s)+':'+s.season+':'+p.id),b=emploi().bareme(s,p),base=hebdo(s,b.bareme),actuel=hebdo(s,b.actuel);
  let salaire=pas10(base*(R.marge+(h%9)/100+.03*n-(renew&&t==='loyal'?.04:0)));
  if(renew)salaire=Math.max(salaire,pas10(actuel*1.04));
  salaire=Math.max(10,salaire);
  const saisons=borne(prio==='duree'?d.max:t==='ambitieux'?1+(h>>>3)%2:R.saisons,d.min,d.max);
  const clauses=t==='ambitieux'?((h>>>5)&1?['maintien','relegation']:['maintien']):t==='exigeant'?['formation']:[];
  const demande={salaire,saisons,prime:pas100(salaire*R.prime*(prio==='prime'?2:1)),clauses};
  return {renew,temperament:t,priorite:prio,rivaux:n,bareme:base,actuel,demande,saisonsMin:d.min,saisonsMax:d.max,
   bornes:{salaire:{min:Math.max(10,pas10(base*.6)),max:Math.max(pas10(base*3),pas10(salaire*1.5)),pas:base<2000?10:50},
    prime:{min:0,max:pas100(salaire*30),pas:100}}};
 }
 // Ce que pèse une offre à ses yeux, mesurée contre sa demande d'ouverture `a0`.
 function poids(o,a0,prio){
  let v=o.salaire+o.prime/((prio==='prime'?20:40)*o.saisons)-Math.abs(o.saisons-a0.saisons)*a0.salaire*(prio==='duree'?.07:.03);
  const bonus={formation:[.03,.06],maintien:[.02,.05],relegation:[.015,.04]};
  for(const c of o.clauses)v+=bonus[c][a0.clauses.includes(c)?1:0]*a0.salaire;
  if(prio==='salaire')v-=Math.max(0,a0.salaire-o.salaire)*.4;
  return v;
 }
 const couvre=(o,a)=>o.salaire>=a.salaire&&o.prime>=a.prime&&o.saisons===a.saisons&&a.clauses.every(c=>o.clauses.includes(c));
 // Réponse à la `n`-ième offre : accord, contre-offre ou rupture. Fonction pure (graine, saison, membre, offres).
 function repondre(cle,profile,a0,a,offre,n,humeur){
  const R=PROFILS[profile.temperament],h=hache('reponse:'+cle),prio=profile.priorite;
  const rapport=poids(offre,a0,prio)/Math.max(1,poids(a0,a0,prio));
  const seuil=R.seuil+((h>>>5)%5-2)/100-(n-1)*R.usure+(humeur<=1?.015:0)-(profile.renew&&profile.temperament==='loyal'?.025:0);
  if(couvre(offre,a)||rapport>=seuil)return {issue:'accord',humeur};
  const nouvelle=humeur-(rapport<.7?2:rapport<.83?1:0);
  if(nouvelle<=0||n>=MAX_OFFRES)return {issue:'rupture',humeur:Math.max(0,nouvelle)};
  const pas=borne(R.pas+(hache('pas:'+cle+':'+n)%11-5)/100,.1,.7);
  const plancher=Math.min(a.salaire,pas10(a0.salaire*seuil));
  const salaire=borne(pas10(a.salaire-Math.max(0,a.salaire-offre.salaire)*pas),plancher,a.salaire);
  const prime=pas100(a.prime-Math.max(0,a.prime-offre.prime)*pas);
  const saisons=offre.saisons!==a.saisons&&prio!=='duree'&&n>=2?offre.saisons:a.saisons;
  const clauses=profile.temperament==='pose'&&n>=3?a.clauses.filter(c=>offre.clauses.includes(c)):[...a.clauses];
  return {issue:'contre',humeur:nouvelle,contre:{salaire,saisons,prime,clauses}};
 }
 // « Proche » ou « loin » : l'écart entre ta dernière offre et ce qu'il demande aujourd'hui (jamais sa limite).
 function accord(dossier,prio){
  const lui=[...dossier.fil].reverse().find(e=>e.qui==='lui'&&e.type!=='rupture'),toi=[...dossier.fil].reverse().find(e=>e.type==='offre');
  if(!lui||!toi)return '';
  const a0=dossier.fil[0],r=poids(toi,a0,prio)/Math.max(1,poids(lui,a0,prio));
  return r>=.95?'proche':r>=.85?'moyen':'loin';
 }
 const coutSignature=o=>o.prime+(o.clauses.includes('formation')?COUT.formation*o.salaire:0);
 // La trésorerie couvre la prime, la formation, la réserve et huit paies de tous les contrats du club.
 function finançable(s,staffId,offre){
  const v=emploi().provision(s,staffId,parPaie(s,offre.salaire),s.season+offre.saisons-1);
  return s.clubs[s.club].cash-coutSignature(offre)>=v.total;
 }
 function clubRival(s,p){
  const base=s.clubs[s.club].base??65;
  const proches=s.clubs.map(c=>({id:c.id,ecart:Math.abs((c.base??65)-base)})).filter(c=>c.id!==s.club)
   .sort((a,b)=>a.ecart-b.ecart||a.id-b.id).slice(0,6);
  return proches.length?proches[hache('rival:'+graine(s)+':'+s.season+':'+p.id)%proches.length].id:null;
 }
 // Prolongation qui ne coûte pas plus que ce que le club paie déjà pour lui.
 const sansSurcout=(profile,o)=>profile.renew&&o.salaire<=profile.actuel&&o.prime===0&&!o.clauses.length;
 // Sa demande du moment est hors de portée : il reste au coût actuel si le club le propose.
 const reconductible=(s,staffId,profile,a)=>profile.renew&&!finançable(s,staffId,a);
 function ligne(s,qui,type,o){return {qui,type,week:week(s),...termes(o)};}
 function rompre(s,p,dossier,profile,qui){
  const derniere=[...dossier.fil].reverse().find(e=>e.type!=='rupture');
  dossier.fil.push(ligne(s,qui,'rupture',derniere));dossier.statut='rompu';
  if(!profile.renew&&profile.rivaux>0){const club=clubRival(s,p);if(club!==null&&CDStaffCareer.signerAilleurs(s,p.id,club))dossier.rival=club;}
 }
 function conclure(s,p,dossier,profile,offre){
  const salary=parPaie(s,offre.salaire),renew=profile.renew;
  if(sansSurcout(profile,offre)&&offre.salaire===profile.actuel&&!emploi().remunere(s,p.id))CDStaffCareer.execute('staff_renew',{context:context(s),confirmed:true,staffId:p.id,years:offre.saisons});
  else emploi().signer(s,{staffId:p.id,renew,years:offre.saisons,salary,nego:{prime:offre.prime,clauses:[...offre.clauses],hebdo:offre.salaire}});
  if(offre.prime)ledgerEntry('Prime de signature staff : '+p.name,-offre.prime);
  const membre=people(s).find(q=>q.id===p.id);
  if(offre.clauses.includes('formation')){ledgerEntry('Formation du staff : '+p.name,-COUT.formation*offre.salaire);membre.level=Math.min(85,membre.level+gainFormation(s,membre));}
  dossier.fil.push(ligne(s,'lui','accord',offre));dossier.statut='accord';
 }
 function execute(command,payload){
  const s=etat();check(s&&['staff_nego_offre','staff_nego_rompre'].includes(command),'commande inconnue');
  const champs=command==='staff_nego_offre'?['salaire','saisons','prime','clauses']:[];
  check(shape(payload,['confirmed','context','staffId',...champs])&&payload.confirmed===true&&shape(payload.context,['season','week','club']),'paramètres invalides');
  check(Object.keys(context(s)).every(k=>payload.context[k]===context(s)[k]),'contexte périmé');
  check(ouvert(s),'gestion en saison régulière hors match');check(id(payload.staffId),'identifiant invalide');
  const p=people(s).find(q=>q.id===payload.staffId);check(p,'profil indisponible');
  const profile=profil(s,p);check(profile,'discussion impossible avec ce membre');
  const prior=dossierDe(s,p.id);check(!prior||prior.statut==='ouvert','discussion close pour cette saison');
  const dossier=prior?copy(prior):{staffId:p.id,club:s.club,season:s.season,renew:profile.renew,statut:'ouvert',offres:0,humeur:PROFILS[profile.temperament].humeur,rival:null,fil:[ligne(s,'lui','demande',profile.demande)]};
  const ranger=()=>{
   const st=s.staffNegociation||(s.staffNegociation={version:1,dossiers:[]});
   st.dossiers=st.dossiers.filter(d=>d.season===s.season&&!(d.staffId===p.id&&d.club===s.club)).concat(dossier).slice(-MAX_DOSSIERS);
  };
  let issue='rupture';
  if(command==='staff_nego_rompre')rompre(s,p,dossier,profile,'toi');
  else{
   const {salaire,saisons,prime,clauses}=payload,B=profile.bornes;
   check(int(salaire,B.salaire.min,B.salaire.max),'salaire hors des bornes');check(int(prime,B.prime.min,B.prime.max),'prime hors des bornes');
   check(int(saisons,profile.saisonsMin,profile.saisonsMax),'durée incompatible');
   check(Array.isArray(clauses)&&clauses.every(c=>CLAUSES.includes(c))&&new Set(clauses).size===clauses.length,'clause inconnue');
   const offre={salaire,saisons,prime,clauses:CLAUSES.filter(c=>clauses.includes(c))};
   const constant=sansSurcout(profile,offre);
   check(constant||finançable(s,p.id,offre),'réserve de 50 000 € et provision de huit paies requises');
   const a0=dossier.fil[0],a=[...dossier.fil].reverse().find(e=>e.qui==='lui');
   const reconduit=constant&&offre.salaire===profile.actuel&&reconductible(s,p.id,profile,a);
   dossier.offres++;
   const r=reconduit?{issue:'accord',humeur:dossier.humeur}:repondre(graine(s)+':'+s.season+':'+p.id,profile,a0,a,offre,dossier.offres,dossier.humeur);
   dossier.humeur=r.humeur;issue=r.issue;dossier.fil.push(ligne(s,'toi','offre',offre));
   if(r.issue==='accord')conclure(s,p,dossier,profile,offre);
   else if(r.issue==='rupture')rompre(s,p,dossier,profile,'lui');
   else dossier.fil.push(ligne(s,'lui','contre',r.contre));
  }
  ranger();validate(s);
  return {staffNegociationAction:{command,staffId:p.id,issue}};
 }
 // Fin de saison : primes de maintien payées, départs par clause de relégation.
 function cloture(s,{club,completed,relegue}){
  for(const c of [...(s.staffEmployment?.contracts||[])]){
   if(c.clubId!==club||!c.nego||c.startSeason>completed||c.endSeason<completed)continue;
   const p=people(s).find(q=>q.id===c.staffId&&q.clubId===club);if(!p)continue;
   if(!relegue&&c.nego.clauses.includes('maintien')){
    const montant=COUT.maintien*c.nego.hebdo;
    if(s.club===club)ledgerEntry('Prime de maintien staff : '+p.name,-montant);else s.clubs[club].cash-=montant;
   }
   if(relegue&&c.nego.clauses.includes('relegation')&&c.endSeason>completed){
    CDStaffCareer.liberer(s,c.staffId);s.staffEmployment.contracts=s.staffEmployment.contracts.filter(q=>q!==c);
   }
  }
 }
 const echelle=(s,club)=>nativeStaffWageBudget.echelleStaff(CDWorldCareer.leagueId(s,club));
 function installHooks(){
  if(typeof advanceSeason!=='function'||advanceSeason.__staffNegociation)return true;
  const prior=advanceSeason,wrapped=function(){
   const s=etat(),completed=s?.season,club=s?.club;
   const concerne=!!s?.worldMode&&s.staffEmployment?.contracts.some(c=>c.clubId===club&&c.nego?.clauses.some(x=>x!=='formation'));
   const avant=concerne?echelle(s,club):0;
   const result=prior.apply(this,arguments);
   if(concerne&&etat()===s&&s.season===completed+1)cloture(s,{club,completed,relegue:echelle(s,club)<avant});
   return result;
  };
  Object.assign(wrapped,prior);wrapped.__staffNegociation=true;advanceSeason=wrapped;return true;
 }
 // Avis du staff en poste : l'adjoint juge le niveau, le médecin les métiers du corps, le team manager le prix. Leur
 // lecture du niveau est d'autant plus floue qu'ils sont faibles.
 function conseillers(s){
  const nous=people(s).filter(p=>p.clubId===s.club).sort((a,b)=>b.level-a.level||(a.id<b.id?-1:1));
  const label=p=>String(p.roleLabel||'').toLowerCase();
  return [['adjoint',nous.find(p=>p.role==='assistant')||nous.find(p=>p.role==='coach')],
   ['medecin',nous.find(p=>p.role==='medical'&&/m[ée]decin|doctor/.test(label(p)))||nous.find(p=>p.role==='medical')],
   ['intendance',nous.find(p=>/team manager|manager/.test(label(p))&&p.role==='support')||nous.find(p=>p.role==='support')]]
   .filter(([,p])=>p).map(([cle,p])=>({cle,personne:p}));
 }
 function avis(s,conseiller,p,profile,meilleurs){
  const c=conseiller.personne;if(c.id===p.id)return 'sans_avis';
  if(conseiller.cle==='intendance')return profile.demande.salaire>profile.bareme*1.2?'trop_cher':profile.demande.salaire<profile.bareme*1.1?'bon_prix':'sans_avis';
  if(conseiller.cle==='medecin'&&p.role!=='medical'&&p.role!=='fitness')return 'sans_avis';
  const lv=(typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(c,'jugeStaff',s):c.level),base=lv>=75?2:lv>=60?4:7,flou=s.attributsManager?nativeSystems.domain('attributsManager').avisStaff(s,base):base,lu=p.level+hache('avis:'+graine(s)+':'+s.season+':'+c.id+':'+p.id)%(2*flou+1)-flou;
  const best=meilleurs.get(p.role+'|'+(profile.renew?p.id:''));
  return best===undefined||lu>=best+3?'bon_choix':lu<=best-6?'moins_bon':'sans_avis';
 }
 function project(){
  const s=etat();if(!s||!actif(s)||!Array.isArray(s.clubs))return {available:false};
  if(!ouvert(s))return {available:false,context:context(s)};
  const equipe=conseillers(s),tous=people(s),nous=tous.filter(p=>p.clubId===s.club);
  const meilleurs=new Map();
  const noter=(cle,v)=>{if(v!==undefined)meilleurs.set(cle,v);};
  for(const role of new Set(tous.map(p=>p.role))){
   const rang=nous.filter(p=>p.role===role).map(p=>p.level).sort((a,b)=>b-a);
   noter(role+'|',rang[0]);
   for(const p of nous.filter(p=>p.role===role))noter(role+'|'+p.id,nous.filter(q=>q.role===role&&q.id!==p.id).map(q=>q.level).sort((a,b)=>b-a)[0]);
  }
  const membres={};
  for(const p of tous){
   if(p.clubId!==null&&p.clubId!==s.club)continue;
   const profile=profil(s,p),dossier=dossierDe(s,p.id);
   if(!profile&&!dossier)continue;
   // Un candidat parti chez un autre club après une rupture garde son dossier, sans profil à négocier.
   const base=profile||{};
   const contrat=s.staffEmployment?.contracts.find(c=>c.staffId===p.id&&c.clubId===s.club);
   membres[p.id]={...base,...(profile?{priorite:dossier&&dossier.offres>0?profile.priorite:'',avis:equipe.map(c=>avis(s,c,p,profile,meilleurs)),
    provisionAutres:emploi().provision(s,p.id).autres,aContrat:!!contrat,
    ...(reconductible(s,p.id,profile,[...(dossier?.fil||[])].reverse().find(e=>e.qui==='lui'&&e.type!=='rupture')||profile.demande)?{reconduction:true}:{})}:{})};
  }
  const dossiers={};
  for(const d of s.staffNegociation?.dossiers||[]){
   if(d.club!==s.club||d.season!==s.season)continue;
   const p=tous.find(q=>q.id===d.staffId);
   dossiers[d.staffId]={statut:d.statut,renew:d.renew,offres:d.offres,humeur:d.humeur,rival:d.rival,fil:copy(d.fil),accord:p?accord(d,priorite(s,p)):''};
   if(!membres[d.staffId]&&p)membres[d.staffId]={temperament:temperament(s,p),rivaux:rivaux(s,p)};
  }
  return {available:true,context:context(s),offresMax:MAX_OFFRES,paiesParSaison:paies(s),paiesRestantes:emploi().provision(s,'',0,s.season).paies,
   tresorerie:s.clubs[s.club].cash,reserve:emploi().provision(s,'').reserve,couts:{...COUT},gainFormation:GAIN_FORMATION,
   conseillers:equipe.map(c=>({cle:c.cle,staffId:c.personne.id})),membres,dossiers};
 }
 function validate(s){
  if(!s||s.staffNegociation===undefined)return true;
  const st=s.staffNegociation;check(shape(st,['version','dossiers'])&&st.version===1&&Array.isArray(st.dossiers)&&st.dossiers.length<=MAX_DOSSIERS,'état invalide');
  const vus=new Set();
  for(const d of st.dossiers){
   check(shape(d,['staffId','club','season','renew','statut','offres','humeur','rival','fil'])&&id(d.staffId)&&int(d.club,0,s.clubs.length-1)&&int(d.season,1,s.season)&&typeof d.renew==='boolean'
    &&['ouvert','accord','rompu'].includes(d.statut)&&int(d.offres,0,MAX_OFFRES)&&int(d.humeur,0,3)&&(d.rival===null||int(d.rival,0,s.clubs.length-1)),'dossier invalide');
   const cle=d.club+':'+d.season+':'+d.staffId;check(!vus.has(cle),'dossier en double');vus.add(cle);
   check(Array.isArray(d.fil)&&d.fil.length>=1&&d.fil.length<=2*MAX_OFFRES+3,'fil invalide');
   for(const e of d.fil)check(shape(e,['qui','type','week','salaire','saisons','prime','clauses'])&&['lui','toi'].includes(e.qui)&&['demande','offre','contre','accord','rupture'].includes(e.type)
    &&int(e.week,0,100)&&int(e.salaire,0,100000000)&&int(e.saisons,1,3)&&int(e.prime,0,100000000)&&Array.isArray(e.clauses)&&e.clauses.every(c=>CLAUSES.includes(c)),'ligne du fil invalide');
  }
  return true;
 }
 return {execute,project,validate,installHooks,repondre,cloture,profil,poids};
}
module.exports={files,commands,factory};
