'use strict';
// Imprévus rares du club joué (cadrage du 07/12/2026, prompts/CADRAGE-imprevus-20261207.md) : terrain gelé, car
// bloqué, polémique d'arbitrage. Règles et tirages seulement (lots 1 à 3 du cadrage) : la carrière, l'arrêt du temps,
// les effets et la fenêtre sont branchés par imprevus-carriere.cjs.
//
// Marqueur : rien ne se passe sans `s.imprevusVersion === 1`, posé à la création d'une carrière du joueur.
// Les carrières commencées avant se rejouent donc à l'identique ; le bloc d'état `s.imprevus` n'existe que
// dans une carrière marquée, après un premier imprévu.
//
// Tirages sans aléa du moteur (empreinte de la carrière, de la saison, de la rencontre), comme incidents-match.cjs :
// le flux Math.random ne change pas. Valeurs de jeu en un seul endroit : imprevus.json (hypothèses signalées).
//
// Règles retenues (recommandations du cadrage) : pas de vrai report, pas de forfait, pas d'interdiction de banc ;
// le match se joue toujours le même jour. Gel et car : clubs des ligues françaises seulement ; ailleurs, polémique seule.
//
// Dossier : alerte → décision (3 ou 4 choix, avis du staff, jamais l'effet exact) → verdict → facture.
// Les effets chiffrés (`resultat`) sont gardés pour le moteur et ne sortent jamais de `vue`.
const R=require('./imprevus.json');
const TYPES=Object.freeze(['gel','car','polemique']);
const ETATS=Object.freeze(['alerte','decide','verdict','clos']);
const ETAPES=Object.freeze(['alerte','decision','verdict','facture']);
const DATE=/^\d{4}-\d{2}-\d{2}$/;

function mix(text){let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;h=Math.imul(h,0xc2b2ae35)>>>0;h^=h>>>16;return h>>>0;}
const careerSalt=s=>String(s?.careerVariation?.seed??s?.leagueDetail?.salt??s?.commonDatabase?.id??'cd');
const draw=(s,key)=>mix('imprevu|'+careerSalt(s)+'|'+key)/4294967296;
const addDays=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
const daysBetween=(a,b)=>Math.round((Date.parse(b+'T00:00:00Z')-Date.parse(a+'T00:00:00Z'))/86400000);
const pick=(list,u)=>list[Math.min(list.length-1,Math.floor(u*list.length))];
const check=(ok,message)=>{if(!ok)throw Error(message);};

const actif=s=>!!s&&s.imprevusVersion===1;
// Club joué dans une ligue française (règles françaises : gel, car, commission de discipline).
const france=s=>R.liguesFrance.some(id=>{const m=s?.worldMode?.leagues?.[id]?.members;return Array.isArray(m)&&m.includes(s.club);});
const dossiers=s=>s?.imprevus?.dossiers??[];
const trouver=(s,id)=>dossiers(s).find(d=>d.id===id)||null;
const options=type=>Object.keys(R[type].choix);

// Rencontres du club joué de la saison qui peuvent porter un imprévu (championnat, hors dernière journée).
function rencontresClub(s){
 const all=Array.isArray(s?.worldMode?.fixtures)?s.worldMode.fixtures:[];
 return all.filter(f=>f&&(f.homeId===s.club||f.awayId===s.club)&&R.plafonds.phases.includes(f.phase)&&R.liguesFrance.includes(f.competitionId)&&!derniereJournee(s,f));
}
function derniereJournee(s,f,ctx={}){
 if(ctx.derniereJournee===true)return true;
 const all=Array.isArray(s?.worldMode?.fixtures)?s.worldMode.fixtures:[];
 const rounds=all.filter(x=>x&&x.competitionId===f.competitionId&&x.phase===f.phase&&Number.isInteger(x.round)).map(x=>x.round);
 return rounds.length>0&&Number.isInteger(f.round)&&f.round>=Math.max(...rounds);
}
const moisDe=d=>Number(String(d).slice(5,7));
const domicile=(s,f)=>f.homeId===s.club;
function eligibleRencontre(s,type,f){
 if(type==='gel')return domicile(s,f)&&R.frequences.gel.mois.includes(moisDe(f.date));
 if(type==='car')return !domicile(s,f)&&!f.neutral;
 return true;
}
// Nombre d'occasions de la saison : la fréquence par saison se répartit entre elles.
function occasions(s,type){
 const F=R.frequences[type];
 if(type==='polemique')return F.occasionsParDefaut;
 const n=rencontresClub(s).filter(f=>eligibleRencontre(s,type,f)).length;
 return n>0?n:F.occasionsParDefaut;
}
const probabilite=(s,type)=>Math.min(1,R.frequences[type].parSaison/occasions(s,type));

// Plafonds : 3 par saison au plus, 42 jours entre deux, rien à la dernière journée ni hors championnat.
function peutOuvrir(s,type,ctx,date){
 if(!actif(s))return {ok:false,raison:'inactif'};
 if(!TYPES.includes(type))return {ok:false,raison:'type'};
 const f=ctx?.fixture;
 if(!f||typeof f.id!=='string'||!DATE.test(String(f.date))||!DATE.test(String(date)))return {ok:false,raison:'rencontre'};
 if(f.homeId!==s.club&&f.awayId!==s.club)return {ok:false,raison:'club'};
 if(type!=='polemique'&&!france(s))return {ok:false,raison:'etranger'};
 if(!R.plafonds.phases.includes(f.phase))return {ok:false,raison:'phase'};
 if(R.plafonds.sansDerniereJournee&&derniereJournee(s,f,ctx))return {ok:false,raison:'derniere-journee'};
 if(!eligibleRencontre(s,type,f))return {ok:false,raison:'rencontre'};
 // Fenêtre d'ouverture : la décision doit pouvoir être prise avant le match (gel, car), ou dans les jours qui le suivent.
 const j=daysBetween(f.date,date),[de,a]=fenetre(type);
 if(j<de||j>a)return {ok:false,raison:'date'};
 if(type==='polemique'){
  const P=R.frequences.polemique,ecart=Number(ctx.contre)-Number(ctx.pour);
  if(!(ecart>=1&&ecart<=P.ecartMax))return {ok:false,raison:'score'};
  if(!(Number(ctx.minuteFait)>=P.minuteTardive))return {ok:false,raison:'fait'};
 }
 const id=idDe(s,type,f);
 if(trouver(s,id))return {ok:false,raison:'deja'};
 const saison=dossiers(s).filter(d=>d.saison===s.season);
 if(saison.length>=R.plafonds.parSaison)return {ok:false,raison:'plafond'};
 const dernier=dossiers(s).reduce((a,d)=>!a||d.ouvert>a?d.ouvert:a,null);
 if(dernier&&daysBetween(dernier,date)<R.plafonds.ecartJours)return {ok:false,raison:'ecart'};
 if(dossiers(s).some(d=>d.etat==='alerte'))return {ok:false,raison:'en-cours'};
 return {ok:true,raison:null};
}
const idDe=(s,type,f)=>'imprevu-'+type+'-'+s.season+'-'+f.id;
// Jours d'ouverture permis par rapport au match : gel de J-2 à la veille, car le jour même, polémique les deux jours suivants.
const fenetre=type=>type==='gel'?[-R.gel.alerteJoursAvant,-1]:type==='car'?[0,0]:[1,R.polemique.ouvertureJoursMax];
// Dernier jour de réponse : la veille du match (gel), le jour du match avant le coup d'envoi (car), J+2 (polémique).
const echeanceDe=(type,match,ouvert)=>type==='gel'?addDays(match,-1):type==='car'?match:addDays(ouvert,R.polemique.reponseJours);
const hiver=d=>R.frequences.gel.mois.includes(moisDe(d));

// Avis du staff : une estimation à trois tons, parfois fausse d'un cran ; jamais l'effet chiffré.
function avisDe(s,type,cle,base){
 const tons=R.avis.tons,out={};
 for(const id of options(type)){
  let i=tons.indexOf(base[id]);
  const u=draw(s,'avis|'+cle+'|'+id);
  if(u<R.avis.erreur)i=Math.max(0,Math.min(tons.length-1,i+(u<R.avis.erreur/2?-1:1)));
  out[id]={role:R[type].choix[id].role,ton:tons[i]};
 }
 return out;
}
function avisBase(type,d){
 if(type==='gel')return d.faits.expert==='dur'?{bacher:'reserve',substitution:'favorable',attendre:'defavorable',decaler_heure:'reserve'}:{bacher:'favorable',substitution:'reserve',attendre:'reserve',decaler_heure:'favorable'};
 if(type==='car')return {attendre:'defavorable',detour:'reserve',navettes:'favorable',demander_delai:'favorable'};
 return {se_taire:'reserve',regretter:'favorable',accuser:'defavorable',saisir_prive:'favorable'};
}
// Choix du staff (sans réponse à l'échéance) : le premier avis le plus favorable, dans l'ordre des choix.
function choixStaff(d){
 const tons=R.avis.tons;let best=null;
 for(const id of d.choix)if(!best||tons.indexOf(d.avis[id].ton)>tons.indexOf(d.avis[best].ton))best=id;
 return best;
}

// Ouvre le dossier si les plafonds le permettent (sans tirage : les tests et le tirage passent par ici).
function ouvrir(s,type,ctx,date){
 const p=peutOuvrir(s,type,ctx,date);if(!p.ok)return null;
 const f=ctx.fixture,id=idDe(s,type,f),C=R[type];
 // Causes d'hiver (neige) seulement de décembre à février.
 const causes=C.causes.filter(c=>!(C.causesHiver||[]).includes(c)||hiver(f.date));
 const d={id,type,saison:s.season,fixtureId:f.id,match:f.date,ouvert:date,france:france(s),cause:causes.includes(ctx.cause)?ctx.cause:pick(causes,draw(s,'cause|'+id)),faits:{},
  choix:options(type),avis:{},echeance:echeanceDe(type,f.date,date),etat:'alerte',choisi:null,resultat:null,verdict:null,facture:null,frise:[{etape:'alerte',date}]};
 if(type==='gel'){
  const dur=draw(s,'gravite|'+id)<C.probaDur,juste=draw(s,'expert|'+id)<C.fiabiliteExpert;
  d.faits={domicile:true,expert:(dur===juste)?'dur':'leger'};
 }else if(type==='car'){
  const [a,b]=C.retardBrut;d.faits={domicile:false,annonce:[a,b]};
 }else{
  d.faits={pour:Number(ctx.pour),contre:Number(ctx.contre),minuteFait:Number(ctx.minuteFait),domicile:domicile(s,f)};
 }
 d.avis=avisDe(s,type,id,avisBase(type,d));
 if(!s.imprevus)s.imprevus={dossiers:[]};
 s.imprevus.dossiers.push(d);
 elaguer(s);
 return d;
}
// Tirage par empreinte : au plus un dossier par rencontre et par sorte.
function tirer(s,type,ctx,date){
 if(!peutOuvrir(s,type,ctx,date).ok)return null;
 if(draw(s,'ouverture|'+idDe(s,type,ctx.fixture))>=probabilite(s,type))return null;
 return ouvrir(s,type,ctx,date);
}
function elaguer(s){
 const L=s.imprevus.dossiers;
 while(L.length>R.plafonds.dossiersGardes){const i=L.findIndex(d=>d.etat==='clos');if(i<0)break;L.splice(i,1);}
}

const facturer=lignes=>lignes.filter(l=>l.montant>0);
const arrondi=(x,pas=500)=>Math.round(x/pas)*pas;
function resoudreGel(s,d,choix){
 const C=R.gel,o=C.choix[choix],dur=draw(s,'gravite|'+d.id)<C.probaDur;
 const sauve=!dur||draw(s,'sauve|'+d.id+'|'+choix)<o.sauve;
 let issue=choix==='substitution'?'substitution':sauve?'maintenu':'urgence';
 const lignes=[{poste:choix,montant:o.cout}];
 if(issue==='urgence')lignes.push({poste:'urgence',montant:C.urgence.cout});
 const res={gravite:dur?'dur':'leger',issue,coupEnvoiDecale:issue==='urgence'?C.urgence.coupEnvoiDecale:0,heureDecalee:choix==='decaler_heure'&&issue==='maintenu',
  billetterie:issue==='maintenu'?1:issue==='substitution'?C.billetterieSubstitution:C.urgence.billetterie,avantageDomicile:issue==='maintenu',facture:facturer(lignes)};
 return {res,verdict:d.match,facture:addDays(d.match,C.factureJoursApres)};
}
function resoudreCar(s,d,choix){
 const C=R.car,o=C.choix[choix],[a,b]=C.retardBrut;
 const brut=Math.round(a+(b-a)*draw(s,'retard|'+d.id));
 const gain=o.gain?o.gain*(1-(o.alea||0))+o.gain*(o.alea||0)*2*draw(s,'gain|'+d.id+'|'+choix):0;
 // Jamais de forfait : l'équipe arrive au plus tard au coup d'envoi décalé au maximum.
 const retard=Math.min(C.presenceAvantMinutes+C.decalageMax,Math.max(0,Math.round(brut*(1-gain))));
 const marge=C.presenceAvantMinutes-retard;
 let decale=0;
 if(o.delai)decale=Math.min(C.decalageMax,Math.max(0,Math.ceil((C.echauffementMinutes-marge)/5)*5));
 else if(marge<0)decale=Math.min(C.decalageMax,Math.ceil(-marge/5)*5);
 const dispo=marge+decale,echauffement=dispo>=C.echauffementMinutes?'complet':dispo>=15?'ecourte':'bacle';
 const convocation=!o.delai&&marge<0&&d.france&&draw(s,'convocation|'+d.id)<C.probaConvocation;
 const amende=convocation?C.amende:0;
 const fraicheur=Math.min(C.fraicheurMax,o.fraicheur+Math.floor(retard/30)*C.fraicheurParDemiHeure);
 const res={cause:d.cause,retard,coupEnvoiDecale:decale,echauffement,fraicheur,convocation,amende,facture:facturer([{poste:choix,montant:o.cout},{poste:'amende',montant:amende}])};
 return {res,verdict:convocation?addDays(d.match,C.verdictJoursApres):d.match,facture:convocation?addDays(d.match,C.verdictJoursApres):d.match};
}
function resoudrePolemique(s,d,choix,date){
 const C=R.polemique,o=C.choix[choix];
 const convocation=draw(s,'convocation|'+d.id)<o.convocation;
 const [a,b]=o.amende,amende=convocation&&b>0?arrondi(a+(b-a)*draw(s,'amende|'+d.id)):0;
 const reconnaissance=!!o.reconnaissance&&draw(s,'reconnaissance|'+d.id)<o.reconnaissance;
 const res={vestiaire:o.vestiaire,supporters:o.supporters,presse:o.presse,convocation,amende,reconnaissance,instance:d.france?C.instances.france:C.instances.autre,facture:facturer([{poste:'amende',montant:amende}])};
 const v=addDays(date,C.verdictJoursApres);
 return {res,verdict:v,facture:v};
}

// Décision du manager (ou du staff à l'échéance) : un clic, effets tirés par empreinte, verdict plus tard.
function decider(s,id,choix,date,parStaff=false){
 check(actif(s),'Imprévus inactifs.');
 const d=trouver(s,id);check(!!d,'Imprévu introuvable.');
 check(d.etat==='alerte','Imprévu déjà tranché.');
 check(d.choix.includes(choix),'Choix d’imprévu invalide.');
 check(DATE.test(String(date))&&date>=d.ouvert,'Date de décision invalide.');
 // Le manager répond au plus tard à l'échéance ; ensuite seul le staff tranche (à la date de l'échéance).
 check(parStaff?date===d.echeance:date<=d.echeance,'Échéance de l’imprévu dépassée.');
 const r=d.type==='gel'?resoudreGel(s,d,choix):d.type==='car'?resoudreCar(s,d,choix):resoudrePolemique(s,d,choix,date);
 d.choisi={id:choix,date,parStaff:!!parStaff};
 d.resultat=r.res;d.verdict=r.verdict<date?date:r.verdict;d.facture=r.res.facture.length?(r.facture<d.verdict?d.verdict:r.facture):null;
 d.etat='decide';d.frise.push({etape:'decision',date});
 return d;
}
// Avance le temps : choix du staff à l'échéance dépassée, puis verdict et facture à leur date. Rend les étapes atteintes.
function avancer(s,date){
 if(!actif(s)||!s.imprevus)return [];
 check(DATE.test(String(date)),'Date invalide.');
 const out=[];
 for(const d of s.imprevus.dossiers){
  if(d.etat==='alerte'&&date>d.echeance){decider(s,d.id,choixStaff(d),d.echeance,true);out.push({id:d.id,etape:'decision'});}
  if(d.etat==='decide'&&date>=d.verdict){d.etat=d.facture?'verdict':'clos';d.frise.push({etape:'verdict',date:d.verdict});out.push({id:d.id,etape:'verdict'});}
  if(d.etat==='verdict'&&date>=d.facture){d.etat='clos';d.frise.push({etape:'facture',date:d.facture});out.push({id:d.id,etape:'facture'});}
 }
 return out;
}
// Juste avant le coup d'envoi de la rencontre : un gel ou un car encore sans réponse est tranché par le staff, pour que
// le match se joue avec une décision. Rend les effets à appliquer au match (gel et car de cette rencontre).
function avantCoupEnvoi(s,fixtureId){
 if(!actif(s)||!s.imprevus)return [];
 const out=[];
 for(const d of s.imprevus.dossiers){
  if(d.fixtureId!==fixtureId||d.type==='polemique')continue;
  if(d.etat==='alerte')decider(s,d.id,choixStaff(d),d.echeance,true);
  out.push({id:d.id,type:d.type,effets:effets(s,d.id)});
 }
 return out;
}
// Ce que l'écran pourra montrer : faits, choix et avis, frise atteinte ; verdict et facture une fois connus.
// Jamais d'effet chiffré avant d'agir ; après le verdict, l'issue en mots et la facture.
function vue(s){
 if(!actif(s))return {dossiers:[]};
 return {dossiers:dossiers(s).map(d=>{
  const v={id:d.id,type:d.type,cause:d.cause,match:d.match,etat:d.etat,echeance:d.echeance,faits:{...d.faits},
   choix:d.choix.map(id=>({id,role:d.avis[id].role,ton:d.avis[id].ton,choisi:d.choisi?.id===id})),frise:d.frise.map(x=>({...x}))};
  if(d.etat==='verdict'||d.etat==='clos'){
   const r=d.resultat;
   v.verdict=d.type==='gel'?{issue:r.issue,heureDecalee:r.heureDecalee,coupEnvoiDecale:r.coupEnvoiDecale>0}
    :d.type==='car'?{echauffement:r.echauffement,coupEnvoiDecale:r.coupEnvoiDecale>0,convocation:r.convocation}
    :{instance:r.instance,convocation:r.convocation,reconnaissance:r.reconnaissance};
  }
  if(d.etat==='clos'&&d.facture)v.facture=d.resultat.facture.map(x=>({...x}));
  return v;
 })};
}
// Effets à appliquer par le moteur (lot de branchement) : rien avant la décision.
function effets(s,id){const d=trouver(s,id);return d&&d.resultat?JSON.parse(JSON.stringify(d.resultat)):null;}

const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
const exact=(x,keys)=>obj(x)&&Object.keys(x).length===keys.length&&keys.every(k=>Object.hasOwn(x,k));
const KEYS=['id','type','saison','fixtureId','match','ouvert','france','cause','faits','choix','avis','echeance','etat','choisi','resultat','verdict','facture','frise'];
// Sauvegarde : sans marqueur, aucun bloc ; avec marqueur, dossiers stricts.
function valider(s){
 if(s?.imprevusVersion===undefined){check(s?.imprevus===undefined,'Imprévus sans version.');return true;}
 check(s.imprevusVersion===1,'Version des imprévus inconnue.');
 if(s.imprevus===undefined)return true;
 check(exact(s.imprevus,['dossiers'])&&Array.isArray(s.imprevus.dossiers)&&s.imprevus.dossiers.length<=R.plafonds.dossiersGardes,'Imprévus invalides.');
 const ids=new Set();
 for(const d of s.imprevus.dossiers){
  check(exact(d,KEYS)&&TYPES.includes(d.type)&&typeof d.id==='string'&&!ids.has(d.id)&&Number.isInteger(d.saison)&&typeof d.fixtureId==='string'&&DATE.test(d.match)&&DATE.test(d.ouvert)&&DATE.test(d.echeance)&&typeof d.france==='boolean'&&R[d.type].causes.includes(d.cause)&&obj(d.faits)&&ETATS.includes(d.etat),'Imprévu invalide.');
  ids.add(d.id);
  const ch=options(d.type);
  check(Array.isArray(d.choix)&&d.choix.length>=3&&d.choix.length<=4&&d.choix.every(x=>ch.includes(x))&&exact(d.avis,d.choix)&&d.choix.every(x=>exact(d.avis[x],['role','ton'])&&R.avis.tons.includes(d.avis[x].ton)),'Choix d’imprévu invalide.');
  check(Array.isArray(d.frise)&&d.frise.length>=1&&d.frise.every((x,i)=>exact(x,['etape','date'])&&x.etape===ETAPES[i]&&DATE.test(x.date)),'Frise d’imprévu invalide.');
  if(d.etat==='alerte')check(d.choisi===null&&d.resultat===null&&d.verdict===null&&d.facture===null&&d.frise.length===1,'Imprévu en attente invalide.');
  else{
   check(exact(d.choisi,['id','date','parStaff'])&&d.choix.includes(d.choisi.id)&&DATE.test(d.choisi.date)&&obj(d.resultat)&&Array.isArray(d.resultat.facture)&&DATE.test(d.verdict)&&(d.facture===null||DATE.test(d.facture)),'Imprévu tranché invalide.');
   const n={decide:2,verdict:3,clos:d.facture?4:3}[d.etat];
   check(d.frise.length===n,'Frise d’imprévu incohérente.');
  }
 }
 return true;
}

module.exports=Object.freeze({REGLES:R,TYPES,actif,france,occasions,probabilite,peutOuvrir,ouvrir,tirer,decider,avancer,avantCoupEnvoi,vue,effets,valider,choixStaff,_draw:draw});
