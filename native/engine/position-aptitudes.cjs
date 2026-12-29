'use strict';
// Inject once, after explicit Nationale/Japan qualification hooks. This is a
// fictional sporting model, not a source of first-row training qualifications.
module.exports=function positionAptitudes(){
 const baseSlot=slotEligible,baseBench=benchEligible,baseNote=roleNote;
 const cover=[2,1,3,4,6,9,10,11],adjacent=[[],[],[3],[2],[5,6],[4,8,7],[7,8],[6,8,5],[6,5,7]];
 const critical=[['scrum','power'],['lineout','scrum'],['lineout','tackle'],['tackle','stamina'],['pass','mental'],['pass','kick'],['speed'],['pass','tackle'],['kick','speed']];
 const cache=new Map(),playerCache=new WeakMap(),keys=Object.keys(ATTR);
 // Quota du club (JIFF : joueurs formés en France ; EQP en Premiership : joueurs sélectionnables pour l'Angleterre),
 // lu dans CDJiff : {target, yes(p)} ou null quand le club n'est soumis à aucun quota.
 function quotaOf(team){
  if(typeof CDJiff==='undefined'||!CDJiff.qualifierFor||typeof S==='undefined'||S?.jiff?.version!==1||team.id===undefined)return null;
  return CDJiff.qualifierFor(S,team.id);
 }
 const compareId=(a,b)=>String(a.id)<String(b.id)?-1:String(a.id)>String(b.id)?1:0;
 function positionNumber(slot){return slot<15?slot+1:cover[slot-15]??null;}
 // Clé des qualifications du joueur. Quand ses deux listes ont exactement les mêmes éléments que lors du dernier calcul
 // (donc la même jointure) et la même version de notes, la clé mémorisée est reprise sans réassembler de chaînes.
 const sameItems=(copy,list)=>{
  if(list===undefined||list===null)return copy===list;
  if(!Array.isArray(list)||!Array.isArray(copy)||copy.length!==list.length)return false;
  for(let i=0;i<list.length;i++)if(copy[i]!==list[i])return false;
  return true;
 };
 function qualifiers(p,cached){
  const a=p.nationaleQualifications,b=p.worldProfile?.position?.qualifications,v=p.worldRatingsVersion;
  if(cached&&cached.qv===v&&sameItems(cached.qa,a)&&sameItems(cached.qb,b))return cached.qualifierKey;
  return [a?.join('|'),b?.join('|'),v].join(';');
 }
 // Familiarité au poste (familiarite-poste.cjs, installée par nativeSystems : CDFamiliarite). Sans elle (harnais
 // isolé), les niveaux de départ déduits des postes s'appliquent, avec les mêmes efficacités.
 const FAMILIARITY_MULT=[.60,.76,.88,.96,1],FAMILIARITY_START=[2,7,12,16,20];
 const familiarity=()=>typeof CDFamiliarite!=='undefined'&&CDFamiliarite?CDFamiliarite:null;
 const familiarityKey=p=>{const r=p?.familiarite;return r&&typeof r.d==='string'?r.k||r.d:'';};
 function familiarityLevels(p,structure){const c=familiarity();return c?c.niveaux(p,structure):structure.slice();}
 function familiarityValues(p,structure){const c=familiarity();return c?c.valeurs(p,structure):structure.map(s=>s<0?0:FAMILIARITY_START[s]);}
 function familiarityMultipliers(){const c=familiarity();return c?c.RULES.MULT:FAMILIARITY_MULT;}
 function derive(p){
  if(!p)return {primaryPosition:null,primaryPositions:[],secondaryPositions:[],positionRatings:{},qualifiedFrontRowPositions:[],_familyNotes:[],_structure:Array(15).fill(-1),_levels:Array(15).fill(-1)};
  const cached=playerCache.get(p),qualifierKey=qualifiers(p,cached);
  const famK=familiarityKey(p);
  if(cached&&cached.id===p.id&&cached.name===p.name&&cached.rating===p.rating&&cached.skillBase===p.skillBase&&cached.pos===p.pos&&cached.fam===p.fam&&cached.qualifierKey===qualifierKey&&cached.famK===famK){
   // Boucle simple (et non keys.every avec fermeture) : derive est appelée des milliers de fois par feuille.
   const sk=p.skills,spec=p.dev?.specialization?.version===1?p.dev.specialization.bonuses:null;let same=true;for(let i=0;i<keys.length;i++){const k=keys[i];if(cached.skills[i]!==sk?.[k]||cached.bonuses[i]!==(spec?(spec[k]||0):0)){same=false;break;}}
   if(same)return cached.result;
  }
  // Listes de qualifications telles qu'elles ont donné qualifierKey (relevées avant tout calcul).
  const qa=p.nationaleQualifications,qb=p.worldProfile?.position?.qualifications,qualifierSource={qa:Array.isArray(qa)?qa.slice():qa,qb:Array.isArray(qb)?qb.slice():qb,qv:p.worldRatingsVersion};
  // Legacy missing skills are deterministically generated on a detached object.
  const q=p.skills?p:{...p};ensureSkills(q);
  // Qualités durables seulement (même expression que roleNote) : ni l'état du moment en match (pilotageSkillMod,
  // causerie, cri), ni la mémoire du pas de match (memoSkill). Sinon le résultat mis en cache, et la mémoire du match
  // remplie au passage, dépendaient du moment du premier calcul : un rejeu depuis une sauvegarde (objets joueurs neufs,
  // cache vide) ne redonnait pas le même match.
  const quality=k=>clamp(q.skills[k]+q.rating-q.skillBase+focusedBonus(q,k),15,99);
  const qualities=keys.map(quality);
  const front=[0,1,2].filter(i=>baseSlot(p,i)).map(i=>i+1);
  const key=[p.id,p.pos,p.fam,p.rating,p.skillBase,...qualities,...front].join('|');
  // Base des postes (qualités et qualifications seulement) : postes principaux, notes de rôle par famille et structure
  // de départ de la familiarité ; mise en cache par qualités. Les notes au poste dépendent en plus des niveaux de
  // familiarité du joueur (familiarite-poste.cjs), d'où un second cache par niveaux.
  let base=cache.get(key);
  if(!base){
   const found=POS.indexOf(p.pos),primary=found>=0?found+1:FAMILIES.indexOf(p.fam)+1;
   // A main role can cover two shirts. These are not secondary roles;
   // prop sides still come exclusively from existing front-row qualifications.
   const primaryPositions=primary===1||primary===3?front.filter(n=>n===1||n===3):
    [[4,5],[6,7],[11,14],[12,13]].find(numbers=>numbers.includes(primary))??[primary];
   const main=baseNote(q),familyNotes=Array.from({length:9},(_,f)=>baseNote(q,f)),raw=FAMILIES.map(f=>familyNotes[f]);
   const candidates=(adjacent[p.fam]||[]).filter(f=>{
    const value=familyNotes[f];return value>=Math.max(55,main*.90)&&critical[f].every(k=>quality(k)>=Math.max(50,main*.72));
   }).sort((a,b)=>familyNotes[b]-familyNotes[a]||(adjacent[p.fam].indexOf(a)-adjacent[p.fam].indexOf(b)));
   const mastered=candidates[0];
   // Structure de départ (niveaux de familiarité 0 Inadapté … 4 Naturel ; -1 : 1re ligne non qualifiée, bloquée) :
   // Naturel au poste principal, Confirmé dans sa famille, dans la famille voisine maîtrisée ou en 1re ligne qualifiée,
   // Correct en famille voisine, Dépanne dans sa ligne (avants ou trois-quarts), Inadapté dans l'autre ligne.
   const structure=[];
   for(let i=0;i<15;i++){
    const f=FAMILIES[i],n=i+1;
    if(i<3)structure.push(front.includes(n)?(primaryPositions.includes(n)?4:3):-1);
    else if(primaryPositions.includes(n))structure.push(4);
    else if(f===p.fam||f===mastered)structure.push(3);
    else structure.push((adjacent[p.fam]||[]).includes(f)?2:(p.fam<=3)===(f<=3)?1:0);
   }
   base={primary,primaryPositions,main,familyNotes,raw,front,structure,rated:new Map()};
   if(cache.size>=32768)cache.delete(cache.keys().next().value);cache.set(key,base);
  }
  // Niveaux effectifs (familiarité enregistrée) puis notes au poste : note de rôle du poste, plafonnée à sa note au
  // poste principal (des qualités atypiques ne font pas d'un pilier un arrière de premier plan), × efficacité du niveau
  // (100 / 96 / 88 / 76 / 60 %) ; 0 en 1re ligne non qualifiée.
  const levels=familiarityLevels(p,base.structure),levelKey=levels.join(',');
  let result=base.rated.get(levelKey);
  if(!result){
   const mult=familiarityMultipliers(),ratings={},secondary=[];
   for(let i=0;i<15;i++){
    const l=levels[i];
    ratings[i+1]=l<0?0:l===4&&FAMILIES[i]===p.fam?base.main:Math.max(1,Math.round(Math.min(base.raw[i],base.main)*mult[l]));
    if(!base.primaryPositions.includes(i+1)&&l>=3)secondary.push(i+1);
   }
   secondary.sort((a,b)=>ratings[b]-ratings[a]||a-b);
   result={primaryPosition:base.primary,primaryPositions:base.primaryPositions,secondaryPositions:secondary,positionRatings:ratings,qualifiedFrontRowPositions:base.front,_familyNotes:base.familyNotes,_structure:base.structure,_levels:levels};
   if(base.rated.size>=64)base.rated.delete(base.rated.keys().next().value);base.rated.set(levelKey,result);
  }
  playerCache.set(p,{id:p.id,name:p.name,rating:p.rating,skillBase:p.skillBase,pos:p.pos,fam:p.fam,qualifierKey,famK,...qualifierSource,skills:keys.map(k=>p.skills?.[k]),bonuses:keys.map(k=>focusedBonus(p,k)),result});
  return result;
 }
 function project(p){
  const {_familyNotes,_structure,_levels,...result}=derive(p);
  // Familiarité au poste envoyée à l'écran (15 maillots) : valeur 0-20 et niveau 0 Inadapté … 4 Naturel.
  return {...result,primaryPositions:result.primaryPositions.slice(),secondaryPositions:result.secondaryPositions.slice(),positionRatings:{...result.positionRatings},qualifiedFrontRowPositions:result.qualifiedFrontRowPositions.slice(),
   positionFamiliarity:familiarityValues(p,_structure),positionFamiliarityLevels:_levels.map(l=>Math.max(0,l)),
   // Poste à apprendre choisi sur la fiche (« Apprendre un poste ») ; null sans cible.
   positionLearning:Number.isInteger(p?.familiarite?.c)?p.familiarite.c:null};
 }

 function rating(p,slot){return derive(p).positionRatings[positionNumber(slot)]??0;}
 // Mémoire d'un pas de match, ou de tout un match de l'ordinateur (advanceRugby, voir installHooks) : pendant le jeu,
 // ni les qualités, ni la note, ni le poste, ni la spécialisation d'un joueur ne changent (seule sa condition baisse ;
 // la progression vient après le coup de sifflet final). Efficacité au poste et qualité brute (avant forme) y sont donc
 // calculées une fois par joueur et par poste ou qualité, puis relues. Hors d'un match : calcul direct.
 let stepMemo=null,memoSkillBase=null,memoRoleBase=null;const viewOf=new WeakMap();
 const newMemo=()=>({efficiency:new Map(),skill:new Map(),role:new Map(),views:new Map()});
 const memoRow=(map,p)=>{let row=map.get(p);if(!row){row=Object.create(null);map.set(p,row);}return row;};
 // skill et roleNote (dist/rugby.js) ne sont remplacées que le temps d'une mémoire (withMemo) : aucun coût ailleurs.
 // Même expression que skill : qualité bornée relue, puis forme du moment (condition) appliquée.
 // Une vue au poste (slotView, jamais modifiée) partage la ligne de son joueur : qualités, note, base et spécialisation
 // sont lues sur le joueur (prototype) ; seule la famille diffère, et ni skill ni roleNote (famille explicite) ne la lisent
 // quand les qualités existent (sinon ensureSkills les créerait sur la vue, d'après sa famille : ligne propre).
 const memoKey=p=>p.skills&&viewOf.get(p)||p;
 function memoSkill(p,k,fit=false){
  if(!p)return memoSkillBase(p,k,fit);
  const row=memoRow(stepMemo.skill,memoKey(p));let n=row[k];
  if(n===undefined){n=memoSkillBase(p,k,false);row[k]=n;}
  // Fatigue des phases arrêtées (fit==='arrete', voir fitArrete) : même pondération que skill.
  if(!fit)return n;const perte=.5-p.condition*.005,w=fit==='arrete'?FATIGUE_ARRETE[k]:undefined;return n*(1-(w===undefined?1:w)*perte);
 }
 // Note de rôle : indépendante de la condition.
 function memoRole(p,f=p?.fam){
  if(!p)return memoRoleBase(p,f);
  const row=memoRow(stepMemo.role,memoKey(p));let n=row[f];
  if(n===undefined){n=memoRoleBase(p,f);row[f]=n;}
  return n;
 }
 function withMemo(memo,fn){
  const skill0=skill,role0=roleNote;
  stepMemo=memo;memoSkillBase=skill0;memoRoleBase=role0;skill=memoSkill;roleNote=memoRole;
  try{return fn();}finally{skill=skill0;roleNote=role0;stepMemo=memoSkillBase=memoRoleBase=null;}
 }
 const note=(p,f=p?.fam)=>stepMemo?memoRole(p,f):baseNote(p,f);
 // Joueur vu au poste du maillot (prototype = le joueur, seule la famille est propre), réutilisé dans une mémoire.
 function slotView(p,slot){
  if(!stepMemo)return Object.assign(Object.create(p),{fam:FAMILIES[slot]});
  const row=memoRow(stepMemo.views,p);let v=row[slot];
  if(v===undefined){v=Object.assign(Object.create(p),{fam:FAMILIES[slot]});row[slot]=v;viewOf.set(v,p);}
  return v;
 }
 function efficiencyNow(p,slot){const f=FAMILIES[positionNumber(slot)-1],data=derive(p);return Math.min(1,data.positionRatings[positionNumber(slot)]/Math.max(1,data._familyNotes[f]));}
 function efficiency(p,slot){
  if(!stepMemo||!p)return efficiencyNow(p,slot);
  const row=memoRow(stepMemo.efficiency,p);let v=row[slot];
  if(v===undefined){v=efficiencyNow(p,slot);row[slot]=v;}
  return v;
 }
 function contextualSkill(p,key,slot,fit=true){return skill(p,key,fit)*efficiency(p,slot);}
 let reservations=null,installed=false;
 function eligible(p,slot){
  if(!p)return false;
  if(reservations?.has(p.id)&&reservations.get(p.id)!==slot)return false;
  const n=positionNumber(slot);
  return n<=3?(slot<15?baseSlot(p,slot):baseBench(p,slot-15)):true;
 }
 // Reserve a complete matching of the six designated front-row shirts before
 // greedy selection can use one of those specialists as an emergency back.
 function availablePool(team){
  let pool=team.players.filter(clubMatchEligible);
  if(typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)){
   const amical=typeof CDReprise!=='undefined'?CDReprise.rencontre(S):null;
   const fixture=amical&&(amical.homeId===team.id||amical.awayId===team.id)?amical:CDWorldCareer.fixtures(S).find(f=>f.homeId===team.id||f.awayId===team.id);if(fixture)pool=pool.filter(p=>!CDWorldCareer.clubReleaseOn(S,p.id,fixture.date));
  }
  if(typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub(S,team.id)){
   const registered=CDWorldJapanQuota.registrationIds(S,team);pool=pool.filter(p=>registered.has(p.id));
  }
  return pool;
 }
 // Réparation de la feuille du manager. Les seuls postes à admissibilité stricte sont les six de première ligne.
 function comblerFeuille(team,lineup,bench){
  const front=[0,1,2,15,16,17],ordre=[...front,...Array.from({length:23},(_,i)=>i).filter(i=>!front.includes(i))];
  const avant=Array.from({length:23},(_,i)=>(i<15?lineup[i]:bench[i-15])??null);
  const pool=availablePool(team).filter(p=>!(p.suspension>0)),byId=new Map(pool.map(p=>[p.id,p]));
  const japon=typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub(S,team.id)?CDWorldJapanQuota:null;
  const classes=new Map(japon?pool.map(p=>[p.id,japon.classified(S,p)]):[]);
  const autorise=sheet=>!japon||japon.partialSheet(sheet.slice(0,15).filter(Boolean).map(id=>classes.get(id)),
   sheet.slice(15).filter(Boolean).map(id=>classes.get(id)));
  const conserves=new Set(),base=avant.map((id,slot)=>{
   if(conserves.has(id)||!eligible(byId.get(id),slot))return null;
   conserves.add(id);return id;
  });
  const resultat=(sheet,message='')=>({lineup:sheet.slice(0,15),bench:sheet.slice(15),
   changes:sheet.flatMap((id,slot)=>{
    if(id===avant[slot])return [];
    const from=id===null?-1:avant.indexOf(id);
    return [{slot,playerId:id,from:from<0?null:from}];
   }),vides:sheet.flatMap((id,slot)=>id===null?[slot]:[]),message});
  const quotaCorrige=!autorise(base);
  if(!quotaCorrige&&base.every(Boolean))return resultat(base);

  const quota=quotaOf(team),qualifie=new Set(quota?team.players.filter(p=>quota.yes(p)).map(p=>p.id):[]);
  const cible=avant.some(Boolean)?new Set(avant.filter(id=>qualifie.has(id))).size:quota?.target??0;
  const formeMin=typeof STAFF_JUDGEMENT!=='undefined'?STAFF_JUDGEMENT.composition.avis.formeMin:70;
  const fatigues=new Set(pool.filter(p=>p.condition<formeMin).map(p=>p.id));
  const qDisponibles=pool.filter(p=>qualifie.has(p.id)).length;
  const judges=perceptionFor(team),options=new Map(),types=new Map();
  for(const p of pool){
   // Deux joueurs libres de même type sont interchangeables pour la faisabilité des places restantes.
   const type=[...front.map(k=>+eligible(p,k)),classes.get(p.id)?.category,+qualifie.has(p.id),
    fatigues.has(p.id)?base.indexOf(p.id):null].join(':');
   types.set(p.id,type);
  }
  function candidats(k){
   if(!options.has(k)){
    const liste=pool.filter(p=>eligible(p,k)).map(p=>({p,note:typeof staffSlotNote==='function'
     ?staffSlotNote(judges,p.skills?p:{...p},positionNumber(k)-1):rating(p,k)}));
    options.set(k,liste.sort((a,b)=>b.note-a.note||compareId(a.p,b.p)).map(x=>x.p.id));
   }
   return options.get(k);
  }
  function chercher(depart,but,minQualifies,maxFatigues,vacance=null){
   if(!autorise(depart))return null;
   const sheet=depart.slice(),pris=new Set(sheet.filter(Boolean)),echecs=new Set();
   const nbQualifies=[...pris].filter(id=>qualifie.has(id)).length;
   const libresFatigues=[...fatigues].filter(id=>!pris.has(id)&&!base.includes(id)).length;
   if(pool.length<but||pool.length-libresFatigues+maxFatigues<but||
    Math.min(qDisponibles,nbQualifies+but-pris.size)<minQualifies)return null;
   function remplir(ouverts,nbQ,nbFatigues){
    if(pris.size===but&&(vacance===null||!sheet[vacance]))return nbQ>=minQualifies;
    if(!ouverts.length||pris.size+ouverts.length<but||nbQ+but-pris.size<minQualifies)return false;
    const [k,...reste]=ouverts;
    if(k===vacance)return remplir(reste,nbQ,nbFatigues);
    const monte=k<15&&!base[k];
    const donneurs=sheet.slice(15).map((id,i)=>id&&id===depart[i+15]?id:null);
    // Pour la suite, seules comptent les places libres, le banc encore mobilisable et les quantités par type.
    const comptes=new Map();
    for(let i=0;i<23;i++)if(sheet[i]){
     const t=types.get(sheet[i])+(japon&&i<15?'/XV':'');comptes.set(t,(comptes.get(t)||0)+1);
    }
    const cle=JSON.stringify([ouverts,donneurs,[...comptes].sort(),nbFatigues]);
    if(echecs.has(cle))return false;
    for(const fatigue of [false,true])for(const promotion of [true,false]){
     if(promotion?!monte:pris.size===but)continue;
     const vus=new Set();
     for(const id of candidats(k)){
      const fatigueEntrant=fatigues.has(id)&&id!==base[k];
      if(fatigueEntrant!==fatigue||nbFatigues+Number(fatigue)>maxFatigues)continue;
      const source=promotion?donneurs.indexOf(id)+15:-1;
      if(promotion?source<15:pris.has(id))continue;
      const type=types.get(id);
      if(!promotion&&vus.has(type))continue;
      vus.add(type);
      sheet[k]=id;
      if(promotion)sheet[source]=null;else pris.add(id);
      const suite=promotion?ordre.filter(i=>i===source||reste.includes(i)):reste;
      if(autorise(sheet)&&remplir(suite,nbQ+Number(!promotion&&qualifie.has(id)),nbFatigues+Number(fatigue)))return true;
      sheet[k]=null;
      if(promotion)sheet[source]=id;else pris.delete(id);
     }
    }
    if(remplir(reste,nbQ,nbFatigues))return true;
    echecs.add(cle);return false;
   }
   return remplir(ordre.filter(k=>!depart[k]),nbQualifies,0)?sheet:null;
  }
  function meilleure(depart,but,vacance=null){
   // Même effectif sur la feuille : d'abord le moins d'entrants entamés, puis la marge JIFF / EQP.
   let trouve=chercher(depart,but,0,0,vacance),limite=0;
   if(!trouve){
    trouve=chercher(depart,but,0,fatigues.size,vacance);
    if(!trouve)return null;
    limite=trouve.filter((id,k)=>fatigues.has(id)&&id!==base[k]).length;
    for(let n=1;n<limite;n++){
     const frais=chercher(depart,but,0,n,vacance);
     if(frais){trouve=frais;limite=n;}
    }
   }
   const n=trouve.filter(id=>qualifie.has(id)).length;
   const max=Math.min(cible,qDisponibles);
   for(let q=max;q>n;q--){const retenus=chercher(depart,but,q,limite,vacance);if(retenus)return retenus;}
   return trouve;
  }
  const message=japon?'L’adjoint a ajusté la feuille pour respecter le règlement.'
   :'L’adjoint a ajusté la première ligne pour respecter le règlement.';
  const mobiles=ordre.filter(k=>base[k]&&(japon||front.some(i=>eligible(byId.get(base[k]),i))));
  const depart=base.slice();
  function liberer(debut,n,essai){
   if(n===0)return essai(depart);
   for(let i=debut;i<=mobiles.length-n;i++){
    const k=mobiles[i];depart[k]=null;
    const feuille=liberer(i+1,n-1,essai);depart[k]=base[k];
    if(feuille)return feuille;
   }
   return null;
  }
  // Ne libérer des postes déjà valides que si la feuille peut être complétée. Essayer par nombre croissant
  // de places libérées garantit le minimum, sans demander à la composition automatique de refaire la feuille.
  const frontPossible=pool.length>=23&&assignFront(new Map(front.map(k=>[k,pool.filter(p=>eligible(p,k))])),front).size===front.length;
  if(frontPossible){
   const simple=meilleure(base,23);
   if(simple)return resultat(simple);
   if(chercher(Array(23).fill(null),23,0,fatigues.size))for(let n=1;n<=mobiles.length;n++){
    const feuille=liberer(0,n,places=>meilleure(places,23));
    if(feuille)return resultat(feuille,message);
   }
  }
  // En Nationale, la même règle qu'au coup d'envoi peut autoriser le banc à sept après une promotion.
  if(pool.length>=22&&typeof CDNationaleReducedBench!=='undefined'&&CDNationaleReducedBench&&team.id===S?.club
   &&(CDWorldCareer.userFixture(S)?.competitionId==='nationale'||CDWorldCareer.leagueId(S,S.club)==='nationale'&&typeof CDReprise!=='undefined'&&!!CDReprise.rencontre(S))){
   const a22=places=>{
    for(const k of [16,17]){
     const feuille=meilleure(places,22,k);
     if(feuille&&CDNationaleReducedBench.vacancy({...S,lineup:feuille.slice(0,15),reserves:feuille.slice(15)}))return feuille;
    }
    return null;
   };
   const simple=a22(base);
   if(simple)return resultat(simple);
   if(a22(Array(23).fill(null)))for(let n=1;n<=mobiles.length;n++){
    const feuille=liberer(0,n,a22);
    if(feuille)return resultat(feuille,message);
   }
  }
  // Si les places en l'état enfreignent déjà les quotas, retirer le minimum nécessaire pour laisser une feuille éditable.
  let partielle=base;
  if(quotaCorrige)for(let n=1;n<=mobiles.length;n++){
   const legale=liberer(0,n,places=>autorise(places)?places.slice():null);
   if(legale){partielle=legale;break;}
  }
  const occupes=partielle.filter(Boolean).length;
  for(let n=Math.min(22,pool.length);n>occupes;n--){
   const feuille=meilleure(partielle,n);
   if(feuille)return resultat(feuille,quotaCorrige?message:'');
  }
  return resultat(partielle,quotaCorrige?message:'');
 }
 // Les six maillots de première ligne sont attribués par ordre de priorité (n°1, 2, 3 puis les
 // trois places de banc), chacun au meilleur joueur qui laisse un jumelage complet possible aux
 // places suivantes. Un joueur n'est donc jamais déplacé du XV vers le banc pour servir une place
 // de banc : le meilleur pilier gauche, talonneur ou pilier droit dispo ouvre le match.
 // Jugement du staff (match-actions.js, lot 3) : pour la feuille du club du manager, la perception du staff
 // (erreur et penchant, déjà pondérés par la condition) s'ajoute aux notes de l'attribution des postes, sinon
 // l'attribution optimale (première ligne, postes 4 à 15, banc) effaçait ses erreurs. Clubs de l'IA : rien.
 let perception=null;
 function perceptionFor(team){try{return typeof staffSheetJudges==='function'&&typeof perceivedParts==='function'?staffSheetJudges(team):null;}catch(e){return null;}}
 function perceived(p,f){if(!perception)return 0;const x=perceivedParts(perception,p,f);return x.erreur+x.penchant;}
 function reserveFront(team,preferred,bench){
  const prefs=Array.from({length:23},(_,i)=>i<15?preferred[i]:bench[i-15]),frontSlots=[0,1,2,15,16,17];
  const pool=availablePool(team);
  const fixedOther=new Set(prefs.filter((id,i)=>id&&!frontSlots.includes(i)));
  // Même pondération par la condition que fitScore : un pilier épuisé ne passe pas devant un pilier frais.
  const notes=new Map(),weighted=p=>{let w=notes.get(p);if(w===undefined){w=baseNote(p)*(.5+p.condition*.005)+perceived(p,p.fam);notes.set(p,w);}return w;};
  const options=new Map(frontSlots.map(slot=>[slot,pool.filter(p=>!fixedOther.has(p.id)&&(slot<15?baseSlot(p,slot):baseBench(p,slot-15)))
   .sort((a,b)=>Number(b.id===prefs[slot])-Number(a.id===prefs[slot])||weighted(b)-weighted(a)||compareId(a,b))]));
  return new Map([...assignFront(options,frontSlots)].map(([slot,id])=>[id,slot]));
 }
 function assignFront(options,frontSlots){
  const assigned=new Map();
  // Taille du plus grand jumelage places/joueurs sur ces places, sans les joueurs déjà retenus.
  function maxMatch(slots,used){
   const owner=new Map();
   function place(slot,seen){
    for(const p of options.get(slot)){
     if(used.has(p.id)||seen.has(p.id))continue;seen.add(p.id);
     if(!owner.has(p.id)||place(owner.get(p.id),seen)){owner.set(p.id,slot);return true;}
    }return false;
   }
   let size=0;for(const slot of slots)if(place(slot,new Set()))size++;return size;
  }
  const used=new Set();
  frontSlots.forEach((slot,index)=>{
   const rest=frontSlots.slice(index+1),best=maxMatch(frontSlots.slice(index),used);
   for(const p of options.get(slot)){
    if(used.has(p.id))continue;
    used.add(p.id);
    if(1+maxMatch(rest,used)===best){assigned.set(slot,p.id);return;}
    used.delete(p.id);
   }
  });
  return assigned;
 }
 function installHooks(){
  if(installed)return;installed=true;
  const oldBuild=buildSheet,oldManager=managerSheet,oldStrategic=strategicPlayerScore;
  // Pas de match avec mémoire (voir stepMemo) ; un pas imbriqué garde la mémoire du pas qui l'englobe.
  if(typeof advanceRugby==='function'){
   const oldAdvance=advanceRugby;
   // Rencontre de l'ordinateur (userSide −1, simulée d'un seul tenant) : la mémoire dure tout le match, rien ne
   // s'exécutant entre deux pas ; elle est abandonnée au coup de sifflet final (progression appliquée ensuite).
   const matchMemos=new WeakMap();
   advanceRugby=function(l){
    if(stepMemo)return oldAdvance.apply(this,arguments);
    const whole=!!l&&typeof l==='object'&&l.userSide===-1,memo=whole&&matchMemos.get(l)||newMemo(),self=this,args=arguments;
    try{return withMemo(memo,()=>oldAdvance.apply(self,args));}
    finally{if(whole){if(l.finished)matchMemos.delete(l);else matchMemos.set(l,memo);}}
   };
   Object.assign(advanceRugby,oldAdvance);
  }
  // Composition des équipes d'une rencontre de l'ordinateur (createRugbyMatch automatisé : feuilles, choix du
  // manager) : mêmes garanties, la mémoire vit le temps de la création. Les recrues et prêts éventuels sont de
  // nouveaux joueurs (ou des joueurs déplacés sans changer de qualités) : ils ont leur propre ligne.
  if(typeof createRugbyMatch==='function'){
   const oldCreate=createRugbyMatch;
   createRugbyMatch=function(pair,legacy,automated){
    if(stepMemo||automated!==true)return oldCreate.apply(this,arguments);
    const self=this,args=arguments;return withMemo(newMemo(),()=>oldCreate.apply(self,args));
   };
   Object.assign(createRugbyMatch,oldCreate);
  }
  slotEligible=(p,slot)=>eligible(p,slot);benchEligible=(p,slot)=>eligible(p,slot+15);
  fitScore=(p,f=p.fam)=>{
   const n=FAMILIES.indexOf(f);return (f===p.fam?note(p):rating(p,n))*(.5+p.condition*.005);
  };
  // Joueur vu au poste du maillot : vue légère (prototype = le joueur, seule la famille est propre) au lieu d'une copie
  // complète à chaque note ; oldStrategic ne fait que lire (comme unit et sheetAverage ci-dessous).
  strategicPlayerScore=(p,slot,...args)=>oldStrategic(slotView(p,slot),slot,...args)*efficiency(p,slot);
  function improveBench(team,sheet,preferred=[]){
   const used=new Set(sheet.lineup.filter(Boolean)),wanted=[],pool=availablePool(team);
   for(let i=0;i<8;i++){
    const slot=i+15;
    let p=pool.find(p=>p.id===preferred[i]&&!p.injury&&!used.has(p.id)&&eligible(p,slot));
    if(!p&&i<3)p=pool.find(p=>p.id===sheet.bench[i]);
    if(!p){
     // Meilleur candidat (note au poste pondérée, puis identifiant) : un seul passage, notes calculées une fois.
     let bestValue=-Infinity;
     for(const q of pool){
      if(q.injury||used.has(q.id)||!eligible(q,slot))continue;
      const value=rating(q,slot)*(.5+q.condition*.005)+perceived(q,q.fam);
      if(!p||value>bestValue||value===bestValue&&compareId(q,p)<0){p=q;bestValue=value;}
     }
    }
    wanted.push(p?.id??null);if(p)used.add(p.id);
   }
   // Existing registration/quota hooks remain the final authority.
   return oldBuild(team,sheet.lineup,wanted);
  }
  // Attribution optimale des postes 4 à 15 : la boucle d'origine remplit les maillots dans l'ordre et
  // peut priver un poste de son spécialiste (un arrière pris à l'aile, un ouvreur au centre, un
  // troisième ligne à l'ouverture). On maximise ici la somme des notes au poste, pondérées par la
  // condition (algorithme hongrois, déterministe), sur les joueurs valides du groupe.
  function optimiseBack(team,sheet){
   const slots=[];for(let i=3;i<15;i++)slots.push(i);
   const fixed=new Set([...sheet.lineup.slice(0,3),...sheet.bench.slice(0,3)].filter(Boolean));
   // Admissibilité et notes calculées une seule fois par joueur (même résultat que eligible/rating par case).
   const candidates=[];
   for(const p of availablePool(team)){
    if(fixed.has(p.id))continue;
    const ok=slots.map(i=>eligible(p,i));
    if(ok.some(Boolean)){const notes=derive(p).positionRatings,weight=.5+p.condition*.005;candidates.push({p,ok,value:slots.map(i=>-((notes[positionNumber(i)]??0)*weight+perceived(p,FAMILIES[i])))});}
   }
   candidates.sort((a,b)=>compareId(a.p,b.p));
   const cols=candidates.map(c=>c.p);
   if(cols.length<slots.length)return sheet;
   const n=slots.length,m=cols.length,BIG=1e6;
   const cost=slots.map((i,r)=>candidates.map(c=>c.ok[r]?c.value[r]:BIG));
   // Hongrois rectangulaire (n lignes <= m colonnes), lignes et colonnes numérotées à partir de 1.
   const u=new Array(n+1).fill(0),v=new Array(m+1).fill(0),way=new Array(m+1).fill(0),match=new Array(m+1).fill(0);
   for(let i=1;i<=n;i++){
    match[0]=i;let j0=0;const minv=new Array(m+1).fill(Infinity),used=new Array(m+1).fill(false);
    do{
     used[j0]=true;const i0=match[j0];let delta=Infinity,j1=0;
     for(let j=1;j<=m;j++)if(!used[j]){
      const cur=cost[i0-1][j-1]-u[i0]-v[j];
      if(cur<minv[j]){minv[j]=cur;way[j]=j0;}
      if(minv[j]<delta){delta=minv[j];j1=j;}
     }
     for(let j=0;j<=m;j++){if(used[j]){u[match[j]]+=delta;v[j]-=delta;}else minv[j]-=delta;}
     j0=j1;
    }while(match[j0]!==0);
    do{const j1=way[j0];match[j0]=match[j1];j0=j1;}while(j0);
   }
   const lineup=sheet.lineup.slice();
   for(let j=1;j<=m;j++)if(match[j]&&cost[match[j]-1][j-1]<BIG)lineup[slots[match[j]-1]]=cols[j-1].id;
   if(new Set(lineup.filter(Boolean)).size!==lineup.filter(Boolean).length)return sheet;
   return {...sheet,lineup};
  }
  // Règle de quota (JIFF ou EQP : `target` qualifiés sur les 23) intégrée à l'attribution : on
  // remplace un non-JIFF par un JIFF disponible en minimisant la perte de note au poste (banc
  // pondéré à moitié, donc sacrifié en premier), jamais en dessous de 40 au poste tant qu'une
  // autre option existe. Cas limite : sans JIFF jouable au poste, le quota prime (meilleure option).
  // Club du joueur : nombre à aligner et coût accepté viennent de CDJiff.objectifStaff (marque `quotaFeuille`).
  function jiffFit(team,sheet){
   const quota=quotaOf(team);if(!quota)return sheet;
   const pool=availablePool(team),byId=new Map(team.players.map(p=>[p.id,p]));
   const depart=sheet.lineup.concat(sheet.bench);
   const value=(p,k)=>rating(p,k)*(.5+p.condition*.005);
   const jiffs=pool.filter(p=>quota.yes(p)).sort(compareId);
   // `cible` qualifiés au moins ; `limite` : coût maximal d'un échange au-delà de `oblige` (feuille du staff, jiff.cjs).
   const remplir=(cible,oblige=cible,limite=Infinity)=>{
    const slots=depart.slice(),used=new Set(slots.filter(Boolean));
    let count=slots.filter(id=>id&&quota.yes(byId.get(id))).length,filled=0;
    while(count<cible){
     let best=null;
     for(let k=0;k<slots.length;k++){
      const cur=byId.get(slots[k]);if(!cur||quota.yes(cur))continue;
      for(const p of jiffs){
       if(used.has(p.id)||!eligible(p,k))continue;
       const loss=(value(cur,k)-value(p,k))*(k>=15?.5:1)+(rating(p,k)<40?1000:0);
       if(!best||loss<best.loss-1e-9)best={k,p,loss};
      }
     }
     if(!best||count>=oblige&&best.loss>limite)break;
     used.delete(slots[best.k]);used.add(best.p.id);slots[best.k]=best.p.id;count++;filled++;
    }
    // Retouche seulement quand le remplissage glouton a remplacé quelqu'un : sinon la feuille sort déjà de l'attribution optimale.
    if(filled)quotaPolish(slots,pool,byId,Number.isFinite(limite)?{...quota,target:count}:quota,used);
    return {slots,count};
   };
   const rendre=slots=>({...sheet,lineup:slots.slice(0,15),bench:slots.slice(15)});
   // Club du joueur : le staff suit la moyenne de la saison, sans affaiblir nettement le XV. Sinon, l'exigé à chaque match.
   const but=CDJiff.objectifStaff?.(S,team);
   if(!but)return rendre(remplir(quota.target).slots);
   const niveau=slots=>{let n=0;for(let k=0;k<15;k++){const p=byId.get(slots[k]);if(p)n+=value(p,k);}return n/15;};
   const libre=niveau(depart);let essai=remplir(but.confort,but.oblige,but.echange);
   while(essai.count>0&&libre-niveau(essai.slots)>but.niveau){
    const moins=remplir(essai.count-1,essai.count-1,but.echange);
    if(moins.count>=essai.count)break;
    essai=moins;
   }
   return rendre(essai.slots);
  }
  // Après le remplissage glouton du quota, la feuille peut garder un mauvais échange : un qualifié faible au XV
  // et un qualifié fort au banc, ou un non-qualifié de 80 hors du groupe alors qu'un autre non-qualifié pouvait
  // céder sa place à un qualifié presque aussi bon (relevé du 20/11/2026 après le barème V3 : Newcastle titularisait
  // un ailier de 57 avec un ailier qualifié de 74 au banc). On améliore donc la feuille par petits mouvements qui ne
  // font jamais baisser le nombre de qualifiés retenus : échange de deux places, entrée d'un joueur libre, ou paire
  // d'entrées dont le solde de qualifiés est nul. Première ligne (n°1 à 3 et trois places de banc) intouchée.
  function quotaPolish(slots,pool,byId,quota,used){
   const open=[];for(let k=3;k<slots.length;k++)if(k<15||k>=18)open.push(k);
   const K=open.length,P=pool.filter(p=>!p.injury).sort(compareId),N=P.length,index=new Map(P.map((p,i)=>[p.id,i]));
   // Valeurs et admissibilités par joueur et par place, calculées à la demande une seule fois (tableaux plats).
   const V=new Float64Array(N*K).fill(NaN),OK=new Int8Array(N*K).fill(-1),Q=P.map(p=>quota.yes(p)?1:0);
   const value=(i,a)=>{const x=i*K+a;let v=V[x];if(v!==v){const p=P[i],k=open[a],r=rating(p,k);v=(r*(.5+p.condition*.005)+perceived(p,k<15?FAMILIES[k]:p.fam)-(r<40?1000:0))*(k>=15?.5:1);V[x]=v;}return v;};
   const ok=(i,a)=>{const x=i*K+a;if(OK[x]<0)OK[x]=eligible(P[i],open[a])?1:0;return OK[x]===1;};
   const at=open.map(k=>index.has(slots[k])?index.get(slots[k]):-1),taken=new Uint8Array(N);
   P.forEach((p,i)=>{if(used.has(p.id))taken[i]=1;});
   let count=slots.filter(id=>id&&quota.yes(byId.get(id))).length;
   // Plancher : le nombre de qualifiés déjà retenu (jamais moins que le quota) ; la retouche ne rogne pas la marge.
   const floor=Math.max(quota.target,count);
   for(let round=0;round<40;round++){
    let best=null,bestGain=1e-9;const minus=[],plus=[];
    for(let a=0;a<K;a++){
     const c=at[a];if(c<0)continue;const vc=value(c,a);
     for(let b=a+1;b<K;b++){
      const o=at[b];if(o<0||!ok(c,b)||!ok(o,a))continue;
      const gain=value(o,a)+value(c,b)-vc-value(o,b);
      if(gain>bestGain){bestGain=gain;best={kind:'swap',a,b};}
     }
     for(let i=0;i<N;i++){
      if(taken[i]||!ok(i,a))continue;
      const dq=Q[i]-Q[c],gain=value(i,a)-vc;
      if(dq>0)plus.push({a,i,dq,gain});
      if(dq>=0||count+dq>=floor){if(gain>bestGain){bestGain=gain;best={kind:'in',a,i,dq};}}
      else if(gain>1e-9)minus.push({a,i,dq,gain});
     }
    }
    // Paire d'entrées à solde nul : un non-qualifié gagne une place, un qualifié en prend une autre.
    minus.sort((x,y)=>y.gain-x.gain);
    for(const m of minus.slice(0,8))for(const n of plus){
     if(n.a===m.a||n.i===m.i)continue;const gain=m.gain+n.gain;
     if(gain>bestGain){bestGain=gain;best={kind:'pair',m,n};}
    }
    if(!best)break;
    const enter=m=>{const k=open[m.a],out=at[m.a];if(out>=0)taken[out]=0;used.delete(slots[k]);taken[m.i]=1;used.add(P[m.i].id);slots[k]=P[m.i].id;at[m.a]=m.i;count+=m.dq;};
    if(best.kind==='swap'){const k=open[best.a],j=open[best.b],t=slots[k];slots[k]=slots[j];slots[j]=t;const u=at[best.a];at[best.a]=at[best.b];at[best.b]=u;}
    else if(best.kind==='in')enter(best);
    else{enter(best.m);enter(best.n);}
   }
  }
  function reservedBuild(fn,team,preferred=[],bench=[],...args){
   if(reservations)return fn(team,preferred,bench,...args);
   perception=perceptionFor(team);reservations=reserveFront(team,preferred,bench);
   try{
    let sheet=fn(team,preferred,bench,...args);
    // Une feuille choisie à la main (postes préférés) n'est jamais réattribuée.
    if(!preferred.some(Boolean)&&!bench.some(Boolean)){
     sheet=optimiseBack(team,sheet);
    }
    sheet=improveBench(team,sheet,bench);
    // Règle JIFF : appliquée en dernier, sur la feuille définitive, en tenant compte des postes.
    return !preferred.some(Boolean)&&!bench.some(Boolean)?jiffFit(team,sheet):sheet;
   }finally{reservations=null;perception=null;}
  }
  buildSheet=(team,preferred=[],bench=[])=>reservedBuild(oldBuild,team,preferred,bench);
  managerSheet=(team,...args)=>{
   if(reservations)return oldManager(team,...args);
   perception=perceptionFor(team);reservations=reserveFront(team,[],[]);try{return jiffFit(team,improveBench(team,oldManager(team,...args)));}finally{reservations=null;perception=null;}
  };
  unit=(live,side,key,filter)=>{
   // Une seule passe sans objets intermédiaires (appelée des dizaines de fois par action) : mêmes joueurs retenus,
   // mêmes valeurs dans le même ordre, donc la même moyenne. Filtre et note ne modifient pas les joueurs (ni la vue au
   // poste, reprise de la mémoire du match quand elle existe).
   const on=live.sheets[side].on,players=activePlayers(live,side),values=[],fit=fitArrete(live); // fatigue des phases arrêtées (dist/matchflow.js)
   for(const p of players){const slot=on.indexOf(p.id);if(filter&&!filter(slotView(p,slot)))continue;values.push(contextualSkill(p,key,slot,fit));}
   return values.length?mean(values):25;
  };
  sheetAverage=(team,ids,key,filter=()=>true)=>{
   const list=ids.map((id,slot)=>({p:team.players.find(p=>p.id===id),slot})).filter(({p,slot})=>p&&filter(Object.assign(Object.create(p),{fam:FAMILIES[slot]})));
   return list.length?mean(list.map(({p,slot})=>contextualSkill(p,key,slot))):25;
  };
  dossierMetrics=(team,ids)=>{
   const players=ids.map(id=>team.players.find(p=>p.id===id)).filter(Boolean);
   const domains=Object.fromEntries(DOSSIER_DOMAINS.map(d=>{
    const has=ids.some((id,slot)=>id&&team.players.some(p=>p.id===id)&&d.families.includes(FAMILIES[slot]));
    return [d.key,has?mean(d.skills.map(key=>sheetAverage(team,ids,key,p=>d.families.includes(p.fam)))):0];
   }));
   return {...domains,fitness:mean(players.map(p=>p.condition)),tackle:players.length?sheetAverage(team,ids,'tackle'):0,speed:players.length?sheetAverage(team,ids,'speed'):0};
  };
 }
 // Spécialiste d'un maillot : familiarité Confirmé ou Naturel (pastille « Au poste ») ; en dessous, un dépanneur.
 function specialiste(p,slot){return derive(p)._levels[positionNumber(slot)-1]>=3;}
 // Feuille (23 places) obtenue en titularisant `id` au maillot `slot`, comme set_lineup, si set_lineup l'accepte et la
 // laisse complète ; sinon null. Un remplaçant du banc laisse sa place au titulaire sorti (qui doit pouvoir la
 // prendre) ; quotas League One vérifiés sur la feuille obtenue.
 function placer(team,sheet,slot,id){
  const sortant=team.players.find(p=>p.id===sheet[slot]),from=sheet.indexOf(id),next=sheet.slice();
  next[slot]=id;
  if(from>=15){if(!eligible(sortant,from))return null;next[from]=sortant.id;}
  if(typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub(S,team.id)&&!CDWorldJapanQuota.nominations(S,team,next.slice(0,15),next.slice(15)))return null;
  return next;
 }
 // Règle JIFF / EQP d'une retouche : la feuille `apres` ne passe pas sous min(qualifiés de la feuille `avant`, cible).
 function quotaTenu(team,avant,apres){
  const qd=quotaOf(team);if(!qd)return true;
  const byId=new Map(team.players.map(p=>[p.id,p])),qualifies=sheet=>sheet.filter(x=>x&&byId.has(x)&&qd.yes(byId.get(x))).length;
  return qualifies(apres)>=Math.min(qualifies(avant),qd.target);
 }
 // Un seul échange légal (feuille obtenue, sinon null) : la même règle pour l'avis du staff (match-actions.js) que pour
 // le conseil de fatigue.
 function echange(team,sheet,slot,id){
  const next=placer(team,sheet,slot,id);
  return next&&quotaTenu(team,sheet,next)?next:null;
 }
 // Protocole des Bleus : un joueur qui doit souffler ce week-end n'est jamais proposé (doublons.cjs).
 function reposBleus(){
  const doublons=typeof nativeSystems!=='undefined'?nativeSystems.domain('doublons'):null;
  return new Set((doublons?.project().players||[]).filter(p=>p.mustRest).map(p=>p.id));
 }
 // Nombre de changements que « Suivre le conseil » applique (FATIGUE_CHANGEMENTS_MAX de gabi_avis.gd).
 const FATIGUE_APPLIQUES=6;
 // Alerte de fatigue de Gabi : titulaires de la feuille sous `seuil` % de condition et, pour chacun, un
 // remplaçant frais (décision du 02/12/2026, « spécialiste frais ») : un spécialiste du maillot, même hors des
 // 23, et un dépanneur seulement faute de mieux ; entre deux joueurs de même classe, la note du staff
 // (staffSlotNote, celle de son avis sur la feuille). Joueurs disponibles (blessés, libérés en sélection
 // nationale, repos obligatoire des Bleus, inscrits League One), admissibilité au maillot, au moins 40 de note
 // au poste. La feuille reste légale (voir echange).
 function fatigueAdvice(team,lineup,bench,seuil=70){
  if(!team||!Array.isArray(lineup)||!Array.isArray(bench))return null;
  const byId=new Map(team.players.map(p=>[p.id,p]));
  const tired=[];
  for(let k=0;k<15;k++){const p=byId.get(lineup[k]);if(p&&!p.injury&&p.condition<seuil)tired.push({slot:k,p});}
  if(!tired.length)return null;
  tired.sort((a,b)=>a.p.condition-b.p.condition||a.slot-b.slot);
  const pool=availablePool(team),inXV=new Set(lineup.filter(Boolean));
  const frais=typeof STAFF_JUDGEMENT!=='undefined'?STAFF_JUDGEMENT.composition.avis.frais:75;
  const judges=typeof staffSheetJudges==='function'?staffSheetJudges(team):null;
  const note=(p,k)=>typeof staffSlotNote==='function'?staffSlotNote(judges,p,k):rating(p,k)*(.5+p.condition*.005);
  const repos=reposBleus();
  // Candidats de chaque maillot fatigué : spécialistes d'abord, puis la note du staff.
  const candidats=tired.map(({slot,p:sortant})=>pool
   .filter(q=>!inXV.has(q.id)&&!repos.has(q.id)&&q.condition>=frais&&q.condition>=sortant.condition+10&&eligible(q,slot)&&rating(q,slot)>=40)
   .map(q=>({q,spec:specialiste(q,slot),v:note(q,slot)}))
   .sort((a,b)=>Number(b.spec)-Number(a.spec)||b.v-a.v||compareId(a.q,b.q)));
  const choix=tired.map(()=>null);
  // Légal si chaque échange, enchaîné dans l'ordre comme « Suivre le conseil », est accepté, et si la règle JIFF / EQP
  // tient sur la feuille obtenue, y compris quand Gabi n'applique que les six premiers (gabi_avis.gd).
  const depart=lineup.concat(bench);
  const legal=list=>{
   let sheet=depart,faits=0;
   return list.every((c,i)=>{
    if(!c)return true;
    sheet=placer(team,sheet,tired[i].slot,c.q.id);
    return sheet!==null&&(++faits!==FATIGUE_APPLIQUES||quotaTenu(team,depart,sheet));
   })&&quotaTenu(team,depart,sheet);
  };
  // Du plus fatigué au moins fatigué, puis reprise : un échange refusé par le quota peut devenir légal après les suivants
  // (chaque maillot ne fait que monter dans sa liste, la boucle s'arrête).
  for(let encore=true;encore;){
   encore=false;
   for(let i=0;i<tired.length;i++)for(const c of candidats[i]){
    if(c===choix[i])break;
    if(choix.some(x=>x&&x.q.id===c.q.id))continue;
    const essai=choix.slice();essai[i]=c;
    if(!legal(essai))continue;
    choix[i]=c;encore=true;break;
   }
  }
  const changes=[],unresolved=[];
  tired.forEach(({slot,p:sortant},i)=>{
   const c=choix[i];if(!c){unresolved.push(sortant.id);return;}
   changes.push({slot,playerId:c.q.id,sortant:sortant.id,condition:Math.floor(sortant.condition),entrantCondition:Math.round(c.q.condition),rating:Math.round(rating(c.q,slot)),sortantRating:Math.round(rating(sortant,slot)),fromBench:bench.includes(c.q.id)});
  });
  return {threshold:seuil,count:tired.length,starters:tired.map(({slot,p})=>({slot,playerId:p.id,condition:Math.floor(p.condition)})),changes,unresolved};
 }
 // Maillots que le manager vient de reposer (set_lineup : un titulaire sous 70 % remplacé par un joueur frais, ce que
 // fait « Suivre le conseil ») : jusqu'à ce match, l'alerte de quota ne les conteste pas. Clubs sous quota seulement.
 function prochainMatch(team){const st=quotaOf(team)&&CDJiff.standing?CDJiff.standing(S,team.id):null;return st?.nextDate?S.season+':'+st.nextDate:null;}
 function noterRepos(team,slot,sortantId,entrantId){
  const match=slot<15&&typeof STAFF_JUDGEMENT!=='undefined'?prochainMatch(team):null;if(!match)return;
  const A=STAFF_JUDGEMENT.composition.avis,sortant=team.players.find(p=>p.id===sortantId),entrant=team.players.find(p=>p.id===entrantId);
  if(!sortant||!entrant||sortant.injury||sortant.condition>=A.formeMin||entrant.condition<A.frais)return;
  S.reposFatigue={match,maillots:{...(S.reposFatigue?.match===match?S.reposFatigue.maillots:null),[slot]:entrantId}};
 }
 // La mémoire se vide (champ retiré de la sauvegarde) dès que son match est joué ou n'est plus le prochain : direct
 // terminé, semaine avancée, nouvelle saison, champ périmé d'une sauvegarde. Appelé après chaque commande (worker.cjs).
 function oublierRepos(){
  if(typeof S==='undefined'||!S||S.reposFatigue===undefined)return;
  const match=prochainMatch(club()),joue=S.live?.finished&&match===S.season+':'+CDWorldCareer.userFixture(S)?.date;
  if(!match||joue||S.reposFatigue?.match!==match)delete S.reposFatigue;
 }
 // Alerte de quota de Gabi (JIFF en Top 14 / Pro D2, EQP en Premiership) : la feuille du prochain match de championnat
 // aligne moins de qualifiés (doublon de JIFF convoqués en équipe de France compris) que la trajectoire de moyenne
 // exigée (CDJiff.standing) ; propose pour chaque manque un échange concret (non qualifié sorti, qualifié disponible
 // du même poste entré, perte de note minimale). Chaque échange suit les règles de l'avis du staff (staffSheetRules,
 // match-actions.js) : il ne contredit pas le conseil de fatigue, ne conteste pas un maillot tout juste reposé et ne
 // propose pas un joueur entamé. Aucun échange compatible : l'alerte reste, sans changement. null : rien à signaler.
 function quotaAdvice(team,lineup,bench){
  if(!team||!Array.isArray(lineup)||!Array.isArray(bench)||typeof CDJiff==='undefined'||!CDJiff.standing)return null;
  const qd=quotaOf(team);if(!qd)return null;
  const st=CDJiff.standing(S,team.id);if(!st||!st.nextIsLeague||st.need===null)return null;
  const slots=lineup.concat(bench),byId=new Map(team.players.map(p=>[p.id,p])),onSheet=new Set(slots.filter(Boolean));
  const sheet=slots.filter(id=>id&&qd.yes(byId.get(id))).length,twice=CDJiff.doublon(S,team,st.nextDate,onSheet),current=sheet+twice,missing=st.need-current;
  if(missing<=0)return null;
  const regles=typeof staffSheetRules==='function'?staffSheetRules(team,slots):null,destines=new Set(regles?.prevu.values());
  const reposes=S.reposFatigue?.match===S.season+':'+st.nextDate&&S.reposFatigue.maillots||{};
  // Protocole des Bleus : comme pour le conseil de fatigue, jamais un joueur qui doit souffler ce week-end.
  const bleus=reposBleus();
  const admis=(p,k,y)=>!bleus.has(p.id)&&reposes[k]!==y.id&&!destines.has(y.id)&&(!regles||regles.admis(p,y,k));
  const changes=CDJiff.advise(S,team.id,slots,{pool:availablePool(team),rating,eligible,admis,missing:Math.min(missing,4)});
  return {kind:st.kind,label:st.label,target:st.target,need:st.need,current,sheet,doublon:twice,average:st.average,sheets:st.sheets,remaining:st.remaining,outOfReach:st.outOfReach,missing,changes};
 }
 // Structure de départ de la familiarité (15 niveaux, -1 : 1re ligne non qualifiée), lue par familiarite-poste.cjs.
 function structure(p){return derive(p)._structure.slice();}
 return Object.freeze({project,structure,positionNumber,rating,efficiency,contextualSkill,installHooks,fatigueAdvice,specialiste,echange,noterRepos,oublierRepos,quotaAdvice,assignFront,comblerFeuille});
};
