'use strict';
// Recherche ciblée (revue FM27, idée 26 ; option B choisie par Léo le 23/11/2026) : une mission du recruteur sur un
// maillot du XV, payée 5 000 € à l'envoi (commande scout_mission, critères en plus), qui tourne dans la simulation
// puis repropose les profils déjà connus qui collent et de NOUVEAUX joueurs (ils deviennent observés : rapports du
// recruteur lus par player-knowledge.cjs).
// Critères, tous lus par le moteur :
//   maillot (1-15) : joueurs au moins « Correct » à ce poste (familiarité du moteur), note au poste (positionRatings) ;
//   rôle du poste (table ci-dessous, la même que l'écran ui/immersive08/fiche_roles.gd) : classement par la note du
//     rôle (clés × 2, utiles × 1) mêlée à la note au poste (60 / 40) ;
//   note au poste minimum, potentiel minimum, âge minimum et maximum, indemnité maximum, salaire maximum ;
//   priorité : Prioritaire = une semaine de travail au lieu de deux et 3 nouveaux joueurs ; Standard = deux semaines,
//     2 nouveaux ; Continue = tourne en fond : 1 nouveau par cycle de deux semaines, relancée sans frais en fin de file
//     jusqu'à 4 cycles dans la saison ;
//   recruteurs affectés : +1 nouveau joueur par recruteur en plus du premier (+2 au plus).
// Vivier : agents libres et marché (managerPool) ET joueurs sous contrat dans les autres clubs (rachat ou prêt ensuite
// par les écrans existants). Indemnité d'un joueur sous contrat : salaire repris sur la durée de son contrat (même
// règle que le marché entre clubs, plafonnée par calIndemnite) ; salaire demandé : + 5 %.
// Projection clubLife.rechercheCiblee : missions ciblées en cours et joueurs déjà observés (fourchettes du suivi), avec
// les estimations du recruteur (note au poste, note de rôle, potentiel) : centre de la fourchette relevée, jamais la
// valeur exacte. Clés françaises (nom, poste…) : la projection de la connaissance n'y greffe pas sa fiche complète.
// Aucun tirage au sort : tout est déterministe.
//
// Recherche « comme FM » (16/12/2026, maquettes captures/recrutement-clair/tour2 ; marque de journal `rechercheFM`, sans
// elle l'ancienne recherche ci-dessus, rejouée à l'identique). Recherches dans S.rechercheFM, chacune avec `fm` : {envoi, debut,
// retour, recu, resultats:[…]} ; statut 'en-attente' → 'en-cours' → 'done' (hors de la file unique des anciennes missions et
// des observations). Réponse à date fixe (jour de la carrière, avant-saison comprise : Prioritaire 7 jours, Standard 14,
// Continue 14 par cycle) relevée après chaque commande (observer, worker.cjs). Joueurs rattachés à leur recherche, gardés
// après la fin, jamais deux fois (ni d'une recherche à l'autre, ni un joueur déjà rapporté ou observé). Critères en plus :
// origine (toutes, JIFF, Français, étrangers, pays) et type (transfert, libre, prêt, joker médical : règles de
// prets-entrants.cjs et joker-medical.cjs). Commandes recherche_ecarter et recherche_supprimer ; lecture base_joueurs.
const files=Object.freeze([]),commands=Object.freeze(['recherche_ecarter','recherche_supprimer']);
function factory(){
 // Choix provisoires (16/12/2026, à confirmer par Léo), à inverser ici :
 //  parallele : deux recruteurs = deux recherches en même temps (capacité = recruteurs du club, 1 à 4) ; false : une à la
 //   fois, chaque recruteur en plus = un joueur de plus (barème d'avant).
 //  noteEstimee : un joueur trouvé arrive sans être observé (on l'observe ensuite, observe_player) ; tant qu'il ne l'est
 //   pas, aucune note ne sort vers l'écran (décision de Léo du 17/12/2026, comme FM) ; observé, l'estimation du recruteur.
 //   L'estimation gardée dans le résultat ne sert qu'au recruteur (note minimum, son préféré du courrier).
 //   false : il arrive observé (rapport classique dans S.manager.reports, en plus de la recherche).
 const REGLES=Object.freeze({parallele:true,noteEstimee:true,capaciteMax:4,resultatsMax:40,listeMax:24,vusMax:400});
 const ORIGINES=Object.freeze(['toutes','jiff','francais','etrangers']),TYPES=Object.freeze(['transfert','libre','pret','joker']);
 const COUT=5000,PRIORITES=Object.freeze(['prioritaire','standard','continue']);
 const NOUVEAUX=Object.freeze({prioritaire:3,standard:2,continue:1}),SEMAINES=Object.freeze({prioritaire:1,standard:2,continue:2});
 const CYCLES_CONTINUE=4,CONNUS_MAX=3,RECRUTEURS_MAX=5,BONUS_RECRUTEURS=2,LISTE_MAX=600,FAMILIARITE_MIN=2,AGENTS_LIBRES_MAX=60;
 // Famille du moteur de chaque maillot (dist/game.js FAMILIES) et famille de rôles de l'écran.
 const FAMILLES=Object.freeze([0,1,0,2,2,3,3,3,4,5,6,7,7,6,8]);
 const FAMILLE_ROLE=Object.freeze(['pilier','talonneur','pilier','deuxieme','deuxieme','aile','aile','huit','demi','ouvreur','ailier','centre','centre','ailier','arriere']);
 // [id, famille, 4 qualités clés, 4 qualités utiles] : copie de ui/immersive08/fiche_roles.gd (vérifiée par tests/recherche-ciblee.cjs).
 const ROLES=Object.freeze([
  ['pilier-conquerant','pilier',['scrumTechnique','strength','maul','endurance'],['lineoutLift','ruckClearout','tackling','discipline']],
  ['pilier-mobile','pilier',['ballCarry','workRate','tackling','endurance'],['offload','ruckClearout','receiving','acceleration']],
  ['pilier-deblayeur','pilier',['ruckClearout','strength','tackling','workRate'],['jackal','maul','explosiveness','discipline']],
  ['talon-lanceur','talonneur',['lineoutThrow','hooking','scrumTechnique','composure'],['maul','strength','discipline','decisions']],
  ['talon-gratteur','talonneur',['jackal','tackling','ballCarry','workRate'],['acceleration','offload','anticipation','ruckClearout']],
  ['talon-perforateur','talonneur',['ballCarry','strength','explosiveness','offload'],['hooking','lineoutThrow','endurance','evasion']],
  ['deux-sauteur','deuxieme',['lineoutJump','jumping','aerialAbility','decisions'],['lineoutLift','maul','receiving','anticipation']],
  ['deux-pousseur','deuxieme',['scrumTechnique','strength','ruckClearout','maul'],['tackling','endurance','lineoutLift','workRate']],
  ['deux-mobile','deuxieme',['workRate','ballCarry','tackling','endurance'],['offload','passing','acceleration','lineoutJump']],
  ['aile-gratteur','aile',['jackal','tackling','anticipation','workRate'],['positioning','ruckClearout','acceleration','discipline']],
  ['aile-perforateur','aile',['ballCarry','explosiveness','offload','strength'],['lineoutJump','workRate','evasion','endurance']],
  ['aile-plaqueur','aile',['tackling','workRate','endurance','positioning'],['anticipation','strength','ruckClearout','discipline']],
  ['huit-porteur','huit',['ballCarry','strength','offload','explosiveness'],['scrumTechnique','ballHandling','endurance','evasion']],
  ['huit-liant','huit',['ballHandling','decisions','passing','vision'],['teamwork','lineoutJump','receiving','offload']],
  ['huit-meneur','huit',['leadership','decisions','tackling','lineoutJump'],['discipline','composure','workRate','scrumTechnique']],
  ['demi-eclaireur','demi',['acceleration','evasion','anticipation','ballCarry'],['passing','decisions','agility','receiving']],
  ['demi-animateur','demi',['passing','decisions','vision','teamwork'],['kickAccuracy','leadership','composure','ballHandling']],
  ['demi-tacticien','demi',['kickDistance','kickAccuracy','passing','decisions'],['kickChase','composure','vision','positioning']],
  ['ouvreur-stratege','ouvreur',['kickDistance','kickAccuracy','decisions','vision'],['goalAccuracy','composure','positioning','leadership']],
  ['ouvreur-attaquant','ouvreur',['passing','vision','evasion','ballHandling'],['acceleration','decisions','offload','agility']],
  ['ouvreur-buteur','ouvreur',['goalAccuracy','kickAccuracy','composure','kickDistance'],['decisions','discipline','positioning','passing']],
  ['centre-perceur','centre',['ballCarry','strength','evasion','explosiveness'],['offload','tackling','acceleration','receiving']],
  ['centre-distributeur','centre',['passing','vision','ballHandling','decisions'],['kickDistance','receiving','offload','tackling']],
  ['centre-verrou','centre',['tackling','positioning','anticipation','jackal'],['workRate','strength','decisions','discipline']],
  ['ailier-finisseur','ailier',['topSpeed','acceleration','evasion','agility'],['receiving','ballCarry','composure','offload']],
  ['ailier-chasseur','ailier',['kickChase','aerialAbility','tackling','topSpeed'],['workRate','positioning','jumping','receiving']],
  ['ailier-perforateur','ailier',['ballCarry','strength','explosiveness','evasion'],['topSpeed','offload','receiving','tackling']],
  ['arriere-relanceur','arriere',['evasion','topSpeed','receiving','vision'],['passing','acceleration','agility','decisions']],
  ['arriere-rempart','arriere',['aerialAbility','positioning','tackling','receiving'],['kickDistance','composure','anticipation','jumping']],
  ['arriere-botteur','arriere',['kickDistance','kickAccuracy','aerialAbility','positioning'],['goalAccuracy','decisions','composure','kickChase']],
 ].map(r=>Object.freeze(r)));
 const ROLE=new Map(ROLES.map(r=>[r[0],r]));
 const CLES_CIBLE=Object.freeze(['position','role','minNote','minPotential','minAge','priority','scouts','cycle']);
 const object=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const entier=(x,a,b)=>Number.isSafeInteger(x)&&x>=a&&x<=b;
 const nombre=x=>typeof x==='number'&&Number.isFinite(x);
 const identifiant=x=>typeof x==='string'&&/^[A-Za-z0-9:_.-]{1,180}$/.test(x);
 const check=(ok,message)=>{if(!ok)throw Error('Recherche ciblée : '+message+'.');};
 const borne=(v,a,b)=>Math.max(a,Math.min(b,v));
 const aptitudes=p=>typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes.project(p):null;
 const qualites=p=>{try{return typeof nativeAttributeStore!=='undefined'?nativeAttributeStore.project(p).attributesV2:null;}catch{return null;}};
 const potentiel=p=>nombre(p?.dev?.potential)?p.dev.potential:nombre(p?.potential)?p.potential:p.rating;
 function noteRole(attrs,role){
  if(!attrs||!role)return null;let total=0,poids=0;
  for(let k=0;k<2;k++)for(const cle of role[2+k]){const v=attrs[cle];if(!nombre(v))return null;total+=(k===0?2:1)*v;poids+=k===0?2:1;}
  return poids?total/poids:null;
 }
 // --- Recruteurs du club ---------------------------------------------------------------------------------------------
 function recruteurs(s){
  if(s?.staffCareer?.version!==1)return null;
  return s.staffCareer.people.flat().filter(p=>p&&p.role==='scout'&&p.clubId===s.club&&nombre(p.level)&&p.contractEnd>=s.season);
 }
 // --- Critères envoyés avec scout_mission ------------------------------------------------------------------------------
 const referenceEnvoi=id=>typeof id==='string'&&/^recherche-[0-9a-f]{32}$/u.test(id);
 // Payload sans « position » : ancienne mission (famille seule), rien de plus. Sinon critères validés → objet rangé sur la mission.
 function cible(payload,s=S){
  if(!object(payload)||!Object.hasOwn(payload,'position'))return null;
  const n=payload.position;check(entier(n,1,15),'maillot invalide');
  check(payload.family===FAMILLES[n-1],'famille et maillot incohérents');
  const role=payload.role??'';check(role===''||ROLE.has(role)&&ROLE.get(role)[1]===FAMILLE_ROLE[n-1],'rôle inconnu pour ce poste');
  const minNote=payload.minNote??0,minPotential=payload.minPotential??0,minAge=payload.minAge??18;
  check(entier(minNote,0,100)&&entier(minPotential,0,100),'note ou potentiel minimum invalide');
  check(entier(minAge,16,40)&&minAge<=payload.maxAge,'âge minimum invalide');
  const priority=payload.priority??'standard';check(PRIORITES.includes(priority),'priorité inconnue');
  const scouts=payload.scouts??[];
  check(Array.isArray(scouts)&&scouts.length<=RECRUTEURS_MAX&&scouts.every(identifiant)&&new Set(scouts).size===scouts.length,'recruteurs invalides');
  const club=recruteurs(s);
  if(club)check(scouts.every(id=>club.some(p=>p.id===id)),'recruteur absent du staff du club');
  const criteres={position:n,role,minNote,minPotential,minAge,priority,scouts:scouts.slice(),cycle:1};
  // Origine et type (recherche « comme FM ») : rangés seulement s'ils sont envoyés.
  if(Object.hasOwn(payload,'origine')){check(ORIGINES.includes(payload.origine),'origine inconnue');criteres.origine=payload.origine;}
  if(Object.hasOwn(payload,'pays')&&payload.pays!==null){check(typeof payload.pays==='string'&&/^[A-Z]{3}$/.test(payload.pays),'pays invalide');criteres.pays=payload.pays;}
  if(Object.hasOwn(payload,'types')){
   const t=payload.types;check(Array.isArray(t)&&t.length>=1&&t.every(x=>TYPES.includes(x))&&new Set(t).size===t.length,'type de recrutement invalide');
   for(const x of t){const r=typeFerme(s,x);if(r)throw Error(r);}
   criteres.types=TYPES.filter(x=>t.includes(x));
  }
  if(Object.hasOwn(payload,'rechercheId')){
   check(referenceEnvoi(payload.rechercheId),'référence d’envoi invalide');
   criteres.rechercheId=payload.rechercheId;
  }
  return criteres;
 }
 function valideCible(c){
  const option=k=>Number(Object.hasOwn(c,k));
  return object(c)&&Object.keys(c).length===CLES_CIBLE.length+option('rechercheId')+option('origine')+option('pays')+option('types')&&CLES_CIBLE.every(k=>Object.hasOwn(c,k))&&entier(c.position,1,15)&&
   (!Object.hasOwn(c,'origine')||ORIGINES.includes(c.origine))&&(!Object.hasOwn(c,'pays')||typeof c.pays==='string'&&/^[A-Z]{3}$/.test(c.pays))&&
   (!Object.hasOwn(c,'types')||Array.isArray(c.types)&&c.types.length>=1&&c.types.every(x=>TYPES.includes(x))&&new Set(c.types).size===c.types.length)&&
   (c.role===''||ROLE.has(c.role)&&ROLE.get(c.role)[1]===FAMILLE_ROLE[c.position-1])&&entier(c.minNote,0,100)&&entier(c.minPotential,0,100)&&
   entier(c.minAge,16,40)&&PRIORITES.includes(c.priority)&&Array.isArray(c.scouts)&&c.scouts.length<=RECRUTEURS_MAX&&c.scouts.every(identifiant)&&
   new Set(c.scouts).size===c.scouts.length&&entier(c.cycle,1,CYCLES_CONTINUE)&&
   (!Object.hasOwn(c,'rechercheId')||referenceEnvoi(c.rechercheId)||c.priority==='continue'&&c.cycle>1&&identifiant(c.rechercheId));
 }
 function validate(s){
  for(const j of s?.manager?.missions||[]){
   if(j.cible===undefined)continue;
   if(!valideCible(j.cible)||j.cible.minAge>j.maxAge||FAMILLES[j.cible.position-1]!==j.family)throw Error('Recherche ciblée : mission invalide.');
  }
  const st=s?.rechercheFM;
  if(st!==undefined){
   if(!(object(st)&&st.version===1&&Object.keys(st).every(k=>['version','compteur','recherches','vus'].includes(k))&&entier(st.compteur,0,1e9)&&Array.isArray(st.recherches)&&st.recherches.length<=REGLES.listeMax&&
    Array.isArray(st.vus)&&st.vus.length<=REGLES.vusMax&&st.vus.every(x=>identifiant(String(x)))&&new Set(st.recherches.map(j=>j.id)).size===st.recherches.length))throw Error('Recherche ciblée : recherches invalides.');
   for(const j of st.recherches)if(!(object(j)&&identifiant(j.id)&&entier(j.family,0,8)&&entier(j.maxAge,18,40)&&entier(j.budget,0,10000000)&&entier(j.maxWage,1000,100000)&&valideCible(j.cible)&&
    j.cible.minAge<=j.maxAge&&FAMILLES[j.cible.position-1]===j.family&&valideFM(j)))throw Error('Recherche ciblée : recherche invalide.');
  }
  for(const r of s?.manager?.reports||[])if(r.cible!==undefined&&!(object(r.cible)&&Object.keys(r.cible).length===3&&typeof r.cible.connu==='boolean'&&(r.cible.club===null||entier(r.cible.club,0,100000))&&entier(r.cible.maillot,1,15)))throw Error('Recherche ciblée : rapport invalide.');
  return true;
 }
 // --- Vivier et estimation -------------------------------------------------------------------------------------------
 // Identifiants déjà suivis (registre de la connaissance : premier champ de chaque enregistrement compact).
 function suivis(s){const out=new Set();for(const bloc of s?.playerKnowledge?.records||[])for(const r of bloc)out.add(r[0]);return out;}
 function vivier(s){
  const rangs=[],vus=new Set(),own=s.clubs[s.club],nous=new Set((own?.players||[]).map(p=>p.id));
  const libres=typeof managerPool==='function'?managerPool():[...(s.market||[]),...(s.economy?.freeAgents||[])];
  for(const p of libres)if(p&&!nous.has(p.id)&&!vus.has(p.id)){vus.add(p.id);rangs.push({p,club:null});}
  for(const c of s.clubs||[]){if(!c||c.id===s.club)continue;for(const p of c.players||[])if(p&&!nous.has(p.id)&&!vus.has(p.id)){vus.add(p.id);rangs.push({p,club:c});}}
  return rangs;
 }
 function conditions(s,p,club){
  // Demande unique (vRecrue 1, 04/12/2026) : le salaire du rapport est celui que l'agent demandera (affaires-transferts.cjs) ;
  // ligne de journal sans marque vRecrue (moteur de main) : salaire actuel (libre) ou actuel × 1,05.
  const unique=globalThis.nativeReglesRecrueJournal!==0&&typeof affairesDemandeRecrue==='function';
  if(!club)return {indemnite:Math.max(0,Math.round(p.price||0)),salaire:unique?Math.max(1000,Math.round(affairesDemandeLibre(p))):Math.round(p.salary||0)};
  // Joueur sous contrat : le salaire du rapport est celui auquel l'agent ouvre la négociation (nego-donnant.cjs) ; sans lui
  // (hors Monde, pré-contrat d'un contrat qui s'achève), la demande de l'affaire. Les joueurs libres : negoDemandeLibre à l'affichage.
  const ouverture=typeof negoDemandeRecrue==='function'?negoDemandeRecrue(p,club.id):null;
  const semaines=typeof wageForecastWeeks==='function'?wageForecastWeeks(s):40,annees=Math.max(1,(p.contractEnd??s.season)-s.season+1);
  const brut=Math.max(20000,Math.ceil((p.salary||0)*semaines*annees/20000)*10000);
  return {indemnite:typeof calIndemnite==='function'?calIndemnite(p,brut):brut,salaire:Number.isFinite(ouverture)?Math.max(1000,ouverture):unique?Math.max(1000,affairesDemandeRecrue(p,club.id)):Math.max(1000,Math.ceil((p.salary||0)*1.05/100)*100)};
 }
 const engage=p=>typeof calIAIndisponible==='function'&&!!calIAIndisponible(p.id,p);
 // Candidats qui passent tous les critères, classés (rôle choisi : 60 % note du rôle, 40 % note au poste).
 // Lecture des demandes (affaires-transferts.cjs) : une seule mémoire par passe, comme la liste « Entre clubs ».
 const memo=fn=>typeof recrueMemoAvec==='function'?recrueMemoAvec(fn):fn();
 function candidats(s,job){return memo(()=>candidatsBruts(s,job));}
 function candidatsBruts(s,job){
  const c=job.cible,n=c.position,role=c.role?ROLE.get(c.role):null,connus=suivis(s),out=[];
  // Recherche « comme FM » : ni joueur déjà trouvé, rapporté ou observé ; note minimum sur l'estimation ; origine et type.
  const fm=estFM(job),exclus=fm?dejaVus(s):null,jour=fm?aujourdhui(s):null,ecart=fm?prets()?.ecartRecruteur(s)??0:0;
  for(const {p,club} of vivier(s)){
   if(!nombre(p.age)||p.age<c.minAge||p.age>job.maxAge||engage(p))continue;
   if(fm&&(exclus.has(p.id)||connus.has(p.id)))continue;
   const a=aptitudes(p);if(!a||!(a.positionFamiliarityLevels?.[n-1]>=FAMILIARITE_MIN))continue;
   const note=a.positionRatings?.[n];if(!nombre(note)||!fm&&note<c.minNote)continue;
   // Recherche « comme FM » : le recruteur juge avec son erreur fixe sur ce joueur (plus grande s'il est faible), jamais avec
   // les vraies notes (décision de Léo, 17/12/2026) ; ancienne recherche : inchangée (erreur nulle).
   const err=fm?erreurEstimee(s,p,ecart):0;
   const pot=potentiel(p);if(!nombre(pot)||pot+err<c.minPotential)continue;
   const cond=conditions(s,p,club);if(cond.indemnite>job.budget||cond.salaire>job.maxWage)continue;
   let extra=null;
   if(fm){
    if(!origineOk(s,p,c))continue;
    const voies=voiesDe(s,p,club,jour);if(c.types&&!c.types.some(t=>voies.includes(t)))continue;
    const ne=estimer(s,p,ecart);if(ne<c.minNote)continue;
    extra={voies,noteEstimee:ne};
   }
   const nr=role?noteRole(qualites(p),role):null;
   out.push({p,club,note,pot,...cond,...extra,score:(role&&nr!==null?.6*nr+.4*note:note)+err,connu:connus.has(p.id)});
  }
  return out.sort((x,y)=>y.score-x.score||(fm?0:y.pot-x.pot)||(String(x.p.id)<String(y.p.id)?-1:1));
 }
 function nombreNouveaux(c){return NOUVEAUX[c.priority]+Math.min(BONUS_RECRUTEURS,Math.max(0,c.scouts.length-1));}
 // Fin d'une mission ciblée : rapports (nouveaux puis déjà connus), message, relance d'une recherche continue.
 function terminer(s,job){
  const m=s.manager,c=job.cible,n=c.position,week=s.economy.week;
  const liste=candidats(s,job),signales=new Set((m.reports||[]).filter(r=>r.cible).map(r=>r.playerId));
  const nouveaux=liste.filter(x=>!x.connu&&!signales.has(x.p.id)).slice(0,nombreNouveaux(c)),connus=liste.filter(x=>x.connu).slice(0,CONNUS_MAX);
  const nous=(s.clubs[s.club]?.players||[]).reduce((best,q)=>{const a=aptitudes(q);return Math.max(best,a?.positionRatings?.[n]??0);},0);
  for(const x of [...connus,...nouveaux].reverse()){
   const p=x.p;
   if(!x.club&&!s.economy.freeAgents.some(q=>q.id===p.id)&&s.economy.freeAgents.length<AGENTS_LIBRES_MAX){p.contractEnd=null;s.economy.freeAgents.push(p);}
   const gain=x.note-nous;
   m.reports.unshift({id:'report-'+(++m.serial),mission:job.id,playerId:p.id,name:p.name,pos:p.pos,family:p.fam,age:p.age,note:borne(Math.round(x.note),0,100),potential:borne(Math.round(x.pot),0,100),
    salary:x.salaire,price:x.indemnite,grade:gain>=4?'A':gain>=-3?'B':'C',week,season:s.season,cible:{connu:x.connu,club:x.club?x.club.id:null,maillot:n}});
  }
  m.reports=m.reports.slice(0,40);
  const poste=typeof POS!=='undefined'?POS[n-1]:'Poste '+n;
  if(typeof managerMessage==='function')managerMessage('Recherche ciblée · '+poste,nouveaux.length+' nouveau(x) · '+connus.length+' déjà connu(s)','recruitment','recruitment');
  if(c.priority==='continue'&&c.cycle<CYCLES_CONTINUE&&s.phase!=='ended'&&attente(s)<4){
   // Le rapport garde son ID de cycle. Le brouillon suit une racine commune, y compris après rechargement.
   const rechercheId=c.rechercheId??job.id;
   m.missions.push({id:'mission-'+(++m.serial),family:job.family,maxAge:job.maxAge,budget:job.budget,maxWage:job.maxWage,remaining:SEMAINES.continue,status:'queued',week,cible:{...c,scouts:c.scouts.slice(),cycle:c.cycle+1,rechercheId}});
   m.missions=m.missions.slice(-24);
  }
 }
 const attente=s=>[...(s?.manager?.missions||[]),...(s?.playerKnowledge?.jobs||[]),...(s?.rechercheFM?.recherches||[])].filter(j=>j.status!=='done').length;
 // --- Recherche « comme FM » ------------------------------------------------------------------------------------------
 const ancienne=()=>typeof nativeAncienneRechercheFM!=='undefined'&&nativeAncienneRechercheFM===true;
 const estFM=j=>object(j?.fm);
 const iso=x=>typeof x==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const plusJours=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*86400000).toISOString().slice(0,10);
 const MOIS=['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
 const dateFr=d=>Number(d.slice(8))+(d.slice(8)==='01'?'er':'')+' '+MOIS[Number(d.slice(5,7))-1];
 const domaine=id=>typeof nativeSystems!=='undefined'?nativeSystems.domain(id):null;
 const prets=()=>domaine('pretsEntrants'),joker=()=>domaine('jokerMedical');
 // Le jour de la carrière : pendant l'avant-saison, celui qu'on vit (même lecture que les prêts entrants).
 const aujourdhui=s=>{try{return prets()?.aujourdhui(s)??null;}catch{return null;}};
 const estimer=(s,p,ecart)=>{const P=prets();return P?P.estimer(s,p,ecart):borne(Math.round(p.rating||0),15,99);};
 const erreurEstimee=(s,p,ecart)=>{const P=prets();return P&&typeof P.erreurEstimee==='function'?P.erreurEstimee(s,p,ecart):0;};
 const nation=p=>{try{return typeof nativeFacts!=='undefined'?nativeFacts.origin(p.id,p)||'':'';}catch{return '';}};
 function origineOk(s,p,c){
  const o=c.origine??'toutes';
  if(c.pays&&nation(p)!==c.pays)return false;
  if(o==='jiff')return !!domaine('jiff')?.isJiff(s,p);
  if(o==='francais')return nation(p)==='FRA';
  if(o==='etrangers')return nation(p)!=='FRA';
  return true;
 }
 // Raison pour laquelle un type de recrutement est fermé aujourd'hui, ou ''.
 function typeFerme(s,t){
  // Hors carrière Monde (anciens modes), les règles des prêts et du joker ne s'appliquent pas : type fermé.
  try{
   if(t==='pret'){const P=prets();return P?P.pretsFermes(s):'Prêts indisponibles.';}
   if(t==='joker'){const J=joker();return J?J.jokerFerme(s):'Joker médical indisponible.';}
  }catch{return t==='pret'?'Prêts indisponibles.':'Joker médical indisponible.';}
  return '';
 }
 function voiesDe(s,p,club,jour){
  const v=club?['transfert']:['libre'],P=prets(),J=joker();
  if(club&&P&&iso(jour)&&P.pretPossible(s,p,club,jour))v.push('pret');
  if(J&&J.jokerPossible(s,p,club))v.push('joker');
  return v;
 }
 // Joueurs déjà trouvés (toutes recherches, supprimées comprises) ou déjà rapportés.
 function dejaVus(s){
  const out=new Set([...(s.manager.reports||[]).map(r=>r.playerId),...(s.rechercheFM?.vus||[])]);
  for(const j of liste(s))for(const r of j.fm.resultats)out.add(r.playerId);
  return out;
 }
 const capacite=s=>REGLES.parallele?borne((recruteurs(s)||[]).length,1,REGLES.capaciteMax):1;
 // S.rechercheFM (créé au premier envoi) : {version:1, compteur, recherches:[{id, family, maxAge, budget, maxWage, status, week,
 //  cible, fm}], vus:[joueurs des recherches supprimées ou sorties de la liste]}. Hors de S.manager.missions : la sauvegarde
 // n'y admet qu'une mission active et la file unique de l'ancien recruteur.
 const liste=s=>s?.rechercheFM?.recherches||[];
 const enFile=s=>liste(s).filter(j=>j.status!=='done');
 function retirer(st,i){const [j]=st.recherches.splice(i,1);st.vus=[...st.vus,...j.fm.resultats.map(r=>r.playerId)].slice(-REGLES.vusMax);}
 // Calendrier des places : fin de chaque recherche en cours (Continue : ses cycles restants), puis attribution des
 // recherches en attente dans l'ordre d'envoi. prendre(priorité) : jour de réponse d'une recherche envoyée maintenant.
 function fileAttente(s,jour){
  const fin=j=>j.cible.priority==='continue'?plusJours(j.fm.retour,14*(CYCLES_CONTINUE-j.cible.cycle)):j.fm.retour;
  const places=enFile(s).filter(j=>j.status==='en-cours').map(fin);
  while(places.length<capacite(s))places.push(jour);
  const prendre=prio=>{places.sort();const d0=places.shift(),d=d0>jour?d0:jour,retour=plusJours(d,7*SEMAINES[prio]);places.push(prio==='continue'?plusJours(d,14*CYCLES_CONTINUE):retour);return retour;};
  const out=new Map();for(const j of enFile(s))if(j.status==='en-attente')out.set(j.id,prendre(j.cible.priority));
  return {out,prendre};
 }
 function planifier(s,jour){
  let libres=capacite(s)-enFile(s).filter(j=>j.status==='en-cours').length;
  for(const j of enFile(s))if(j.status==='en-attente'&&libres>0){j.status='en-cours';j.fm.debut=jour;j.fm.retour=plusJours(jour,7*SEMAINES[j.cible.priority]);libres--;}
 }
 const nomPoste=n=>typeof POS!=='undefined'?POS[n-1]:'Poste '+n;
 function creerFM(family,maxAge,budget,maxWage,criteres){
  const s=S,m=s.manager;
  if(s.live||![family,maxAge,budget,maxWage].every(Number.isInteger)||family<0||family>8||maxAge<18||maxAge>40||budget<0||budget>10000000||maxWage<1000||maxWage>100000)return false;
  const jour=aujourdhui(s);
  if(!iso(jour)||attente(s)>=4||(s.clubs[s.club]?.cash??0)<COUT)return false;
  ledgerEntry('Mission de recrutement',-COUT);
  const prevu=fileAttente(s,jour).prendre(criteres.priority);
  const st=s.rechercheFM??(s.rechercheFM={version:1,compteur:0,recherches:[],vus:[]});
  const job={id:'recherche-'+(++st.compteur),family,maxAge,budget,maxWage,status:'en-attente',week:s.economy.week,cible:criteres,fm:{envoi:jour,debut:null,retour:null,recu:null,resultats:[]}};
  st.recherches.push(job);
  while(st.recherches.length>REGLES.listeMax){const i=st.recherches.findIndex(j=>j.status==='done');if(i<0)break;retirer(st,i);}
  planifier(s,jour);
  const delai=SEMAINES[criteres.priority]===1?'une semaine':SEMAINES[criteres.priority]+' semaines';
  if(typeof managerMessage==='function')managerMessage('Recherche confiée au recruteur',nomPoste(criteres.position)+' · réponse le '+dateFr(job.fm.retour??prevu)+(job.status==='en-attente'?' (en attente d’un recruteur libre, puis '+delai+')':' ('+delai+')')+'. Frais : 5 000 €.','recruitment','recruitment');
  return true;
 }
 function terminerFM(s,job,jour){
  const m=s.manager,c=job.cible,n=c.position;
  const combien=REGLES.parallele?NOUVEAUX[c.priority]:nombreNouveaux(c);
  const liste=candidats(s,job).slice(0,combien),noms=[];
  for(const x of liste){
   const p=x.p;
   if(!x.club&&!s.economy.freeAgents.some(q=>q.id===p.id)&&s.economy.freeAgents.length<AGENTS_LIBRES_MAX){p.contractEnd=null;s.economy.freeAgents.push(p);}
   job.fm.resultats.push({playerId:p.id,nom:p.name,poste:p.pos,age:p.age,clubId:x.club?x.club.id:null,salaire:x.salaire,indemnite:x.indemnite,noteEstimee:x.noteEstimee,voies:x.voies.slice(),trouveLe:jour,cycle:c.cycle,ecarte:false});
   if(!REGLES.noteEstimee)m.reports.unshift({id:'report-'+(++m.serial),mission:job.id,playerId:p.id,name:p.name,pos:p.pos,family:p.fam,age:p.age,note:borne(Math.round(x.note),0,100),potential:borne(Math.round(x.pot),0,100),
    salary:x.salaire,price:x.indemnite,grade:'B',week:s.economy.week,season:s.season,cible:{connu:false,club:x.club?x.club.id:null,maillot:n}});
   noms.push(p.name+' ('+(x.club?x.club.short||x.club.name:'libre')+')');
  }
  if(job.fm.resultats.length>REGLES.resultatsMax)job.fm.resultats=job.fm.resultats.slice(-REGLES.resultatsMax);
  m.reports=m.reports.slice(0,40);
  job.fm.recu=jour;
  if(typeof managerMessage==='function')managerMessage('Recherche ciblée · '+nomPoste(n),noms.length?(noms.length>1?noms.length+' joueurs trouvés : ':'1 joueur trouvé : ')+noms.join(', ')+'.':'Aucun nouveau joueur ne correspond à tous les critères.','recruitment','recruitment');
  if(c.priority==='continue'&&c.cycle<CYCLES_CONTINUE&&s.phase!=='ended'){c.cycle++;job.fm.debut=jour;job.fm.retour=plusJours(jour,7*SEMAINES.continue);}
  else job.status='done';
 }
 // Après chaque commande qui fait avancer la carrière (worker.cjs) : les recherches arrivées à leur jour répondent, les
 // recherches en attente prennent une place libre. Sans recherche « comme FM » en cours : rien n'est lu ni écrit.
 function observer(){
  const s=typeof S==='undefined'?null:S;
  if(!s?.manager||!enFile(s).length||s.live&&!s.live.finished)return 0;
  const jour=aujourdhui(s);if(!iso(jour))return 0;
  let n=0;
  for(let tour=0;tour<8;tour++){
   planifier(s,jour);
   const dues=enFile(s).filter(j=>j.status==='en-cours'&&j.fm.retour<=jour);
   if(!dues.length)break;
   for(const j of dues){terminerFM(s,j,jour);n++;}
  }
  planifier(s,jour);
  return n;
 }
 function valideFM(j){
  const f=j.fm,date=x=>x===null||iso(x);
  return object(f)&&Object.keys(f).every(k=>['envoi','debut','retour','recu','resultats'].includes(k))&&['en-attente','en-cours','done'].includes(j.status)&&
   iso(f.envoi)&&date(f.debut)&&date(f.retour)&&date(f.recu)&&(j.status!=='en-cours'||iso(f.debut)&&iso(f.retour))&&
   Array.isArray(f.resultats)&&f.resultats.length<=REGLES.resultatsMax&&f.resultats.every(r=>object(r)&&identifiant(String(r.playerId))&&typeof r.nom==='string'&&(r.clubId===null||entier(r.clubId,0,100000))&&
    entier(r.noteEstimee,0,100)&&Array.isArray(r.voies)&&r.voies.every(x=>TYPES.includes(x))&&iso(r.trouveLe)&&typeof r.ecarte==='boolean');
 }
 const requis=(ok,msg)=>{if(!ok)throw Error(msg);};
 function execute(command,payload){
  const s=typeof S==='undefined'?null:S;
  requis(s?.manager,'Crée ou importe une carrière.');requis(!s.live,'Recherche indisponible pendant le match.');
  requis(object(payload)&&typeof payload.id==='string','Recherche introuvable.');
  const st=s.rechercheFM,i=liste(s).findIndex(j=>j.id===payload.id),job=st?.recherches[i];requis(job,'Recherche introuvable.');
  if(command==='recherche_ecarter'){
   requis(Object.keys(payload).every(k=>['id','playerId','ecarte'].includes(k))&&(payload.ecarte===undefined||typeof payload.ecarte==='boolean'),'Demande invalide.');
   const r=job.fm.resultats.find(x=>x.playerId===payload.playerId);requis(r,'Ce joueur n’est pas dans cette recherche.');
   r.ecarte=payload.ecarte!==false;
   return {rechercheCiblee:{id:job.id,playerId:r.playerId,ecarte:r.ecarte}};
  }
  if(command==='recherche_supprimer'){
   requis(Object.keys(payload).length===1,'Demande invalide.');
   // Arrêtée sans remboursement ; ses joueurs restent écartés des recherches suivantes (dejaVus).
   retirer(st,i);
   const jour=aujourdhui(s);if(iso(jour))planifier(s,jour);
   return {rechercheCiblee:{id:job.id,supprimee:true}};
  }
  throw Error('Recherche ciblée : commande inconnue.');
 }
 // Notre meilleur joueur à ce maillot (Niveau de la fiche, même échelle que la note estimée).
 function niveauFiche(p){
  const fiche=typeof nativePlayerAttributes==='function'?nativePlayerAttributes(JSON.parse(JSON.stringify(p))):p;
  try{const v=typeof CDNiveauCalcule!=='undefined'?CDNiveauCalcule.niveauJoueur({...fiche,pos:p.pos})?.niveau:null;return nombre(v)?v:p.rating||0;}catch{return p.rating||0;}
 }
 function nosMeilleurs(s){
  const out={},liste=(s.clubs[s.club]?.players||[]).map(p=>({p,a:aptitudes(p),n:null}));
  return n=>{if(Object.hasOwn(out,n))return out[n];let best=0;for(const x of liste)if(x.a?.positionFamiliarityLevels?.[n-1]>=FAMILIARITE_MIN){x.n??=niveauFiche(x.p);best=Math.max(best,x.n);}return out[n]=Math.round(best);};
 }
 function conseil(r,mieux){return mieux>=4?'recommande':r.age<=21&&mieux>=-8?'jeune-a-suivre':mieux>=-3?'a-observer':'complement';}
 function projeterFM(s){
  const jour=aujourdhui(s),fm=liste(s);
  const types=TYPES.map(id=>{const raison=typeFerme(s,id);return {id,ouvert:!raison,raison};});
  const prevision=prio=>iso(jour)?fileAttente(s,jour).prendre(prio):null;
  const base={aujourdhui:jour,regles:{parallele:REGLES.parallele,noteEstimee:REGLES.noteEstimee},capacite:capacite(s),enCours:enFile(s).filter(j=>j.status==='en-cours').length,
   maxRecherches:4,previsions:Object.fromEntries(PRIORITES.map(p=>[p,prevision(p)])),origines:ORIGINES.slice(),types,recherches:[]};
  if(!fm.length)return base;
  const file=iso(jour)?fileAttente(s,jour).out:new Map(),stades=typeof nativeKnowledge!=='undefined'?nativeKnowledge.stages(s):new Map(),meilleur=nosMeilleurs(s);
  // Note d'un joueur trouvé (décision de Léo, 17/12/2026, comme FM) : jamais observé = aucune note, ni écart ni conseil ;
  // observé = estimation du recruteur (centre de la fourchette relevée, rapporté à son Niveau, comme `connus`).
  let releves=null,joueurs=null;
  const estimeVu=id=>{
   if(!stades.get(id))return null;
   if(!releves){releves=new Map();for(const r of decoder(s))if(!releves.has(r.id))releves.set(r.id,r);joueurs=new Map();for(const x of vivier(s))joueurs.set(x.p.id,x.p);}
   const r=releves.get(id),p=joueurs.get(id);if(!r||!p||!nombre(r.rr[0])||!nombre(r.rr[1]))return null;
   return borne(Math.round(niveauFiche(p)*(r.rr[0]+r.rr[1])/2/Math.max(1,p.rating||1)),0,100);
  };
  // À date égale, par nom : l'ordre d'une réponse ne trahit pas le classement du moteur.
  const ordre=(a,b)=>a.trouveLe<b.trouveLe?-1:a.trouveLe>b.trouveLe?1:a.nom<b.nom?-1:a.nom>b.nom?1:0;
  const semaine=(j,total)=>{if(j.status==='done')return total;if(j.status!=='en-cours'||!iso(jour))return 0;return borne(total-Math.ceil((Date.parse(j.fm.retour)-Date.parse(jour))/(7*86400000)),0,total);};
  base.recherches=fm.slice().reverse().map(j=>{
   const c=j.cible,total=SEMAINES[c.priority];
   return {id:j.id,maillot:c.position,role:c.role,priorite:c.priority,
    criteres:{minAge:c.minAge,maxAge:j.maxAge,minNote:c.minNote,minPotential:c.minPotential,budget:j.budget,maxWage:j.maxWage,origine:c.origine??'toutes',pays:c.pays??null,types:c.types?c.types.slice():TYPES.slice(),scouts:c.scouts.slice()},
    statut:j.status==='done'?'terminee':j.status,envoi:j.fm.envoi,debut:j.fm.debut,retour:j.status==='done'?null:j.fm.retour??file.get(j.id)??null,recu:j.fm.recu,
    cycle:c.cycle,cycles:c.priority==='continue'?CYCLES_CONTINUE:1,semaine:{faite:semaine(j,total),total},
    resultats:j.fm.resultats.slice().sort(ordre).map(r=>{const note=estimeVu(r.playerId),mieux=note===null?null:note-meilleur(c.position);
     return {playerId:r.playerId,nom:r.nom,poste:r.poste,age:r.age,clubId:r.clubId,clubNom:r.clubId===null?null:s.clubs[r.clubId]?.name??null,salaire:r.salaire,indemnite:r.indemnite,
      noteEstimee:note,mieux,conseil:note===null?null:conseil(r,mieux),voies:r.voies.slice(),trouveLe:r.trouveLe,cycle:r.cycle,ecarte:r.ecarte,suivi:stades.get(r.playerId)??null};})};
  });
  return base;
 }
 // --- Base des joueurs (commande en lecture base_joueurs) -------------------------------------------------------------
 // Ce que le modèle ne donnait pas pour la liste unique : club, nation, JIFF, blessure, suivi. Lignes compactes ; rien
 // n'est écrit. Aucune note (décision de Léo, 17/12/2026) : un joueur jamais observé n'en a pas, celle d'un observé est
 // l'estimation du staff que le modèle donne déjà (fourchette de la connaissance, comme sur sa fiche).
 function baseJoueurs(){
  const s=typeof S==='undefined'?null:S;if(!s)return null;
  const J=domaine('jiff'),stades=typeof nativeKnowledge!=='undefined'?nativeKnowledge.stages(s):new Map();
  const ligues={};for(const [k,l] of Object.entries(s.worldMode?.leagues||{}))for(const id of l.members||[])ligues[id]=k;
  const lignes=[],vus=new Set(),nations=new Set(),clubs={};
  const ligne=(p,club)=>{
   if(!p||vus.has(p.id))return;vus.add(p.id);
   const n=nation(p),st=stades.get(p.id),nous=!!club&&club.id===s.club;nations.add(n);
   lignes.push([p.id,club?club.id:null,n,J?.isJiff(s,p)?1:0,Number(p.injury)>0?Math.round(Number(p.injury)):0,nous||st==='deep'?2:st?1:0]);
  };
  for(const c of s.clubs){clubs[c.id]={nom:c.name,championnat:ligues[c.id]??''};for(const p of c.players)ligne(p,c);}
  for(const p of typeof managerPool==='function'?managerPool():[])ligne(p,null);
  const noms=typeof nativeFacts!=='undefined'?nativeFacts.nations:{};
  const championnats={};for(const k of Object.keys(s.worldMode?.leagues||{}))championnats[k]=typeof CDWorldCareer!=='undefined'&&typeof CDWorldCareer.leagueName==='function'?CDWorldCareer.leagueName(k):k;
  return {colonnes:['id','club','nation','jiff','blesse','suivi'],lignes,clubs,championnats,nations:Object.fromEntries([...nations].filter(Boolean).sort().map(k=>[k,noms[k]?.[0]??k]))};
 }
 // --- Projection -----------------------------------------------------------------------------------------------------
 function decoder(s){
  const out=[];for(const bloc of s?.playerKnowledge?.records||[])for(const r of bloc)out.push({id:r[0],stage:r[1],season:r[2],week:r[3],rating:r[5],rr:[r[7],r[8]],pr:[r[9],r[10]]});
  return out.sort((a,b)=>b.season-a.season||(b.week??-1)-(a.week??-1)||(a.id<b.id?-1:1));
 }
 function connus(s){return memo(()=>connusBruts(s));}
 function connusBruts(s){
  const parId=new Map();for(const x of vivier(s))parId.set(x.p.id,x);
  const out=[];
  for(const r of decoder(s)){
   if(out.length>=LISTE_MAX)break;
   const x=parId.get(r.id);if(!x)continue;
   const p=x.p,a=aptitudes(p);if(!a)continue;
   const niveaux=(a.positionFamiliarityLevels||[]).map(v=>borne(Math.round(v)||0,0,4));if(niveaux.length!==15)continue;
   // Estimation du recruteur : centre de la fourchette relevée, rapporté à la structure du joueur (note au poste, rôle).
   const centre=(r.rr[0]+r.rr[1])/2,echelle=centre/Math.max(1,p.rating||1),postes={},roles={},attrs=qualites(p);
   for(let n=1;n<=15;n++){
    if(niveaux[n-1]<FAMILIARITE_MIN)continue;
    postes[n]=borne(Math.round((a.positionRatings?.[n]??0)*echelle),0,100);
    for(const role of ROLES)if(role[1]===FAMILLE_ROLE[n-1]&&!Object.hasOwn(roles,role[0])){const v=noteRole(attrs,role);if(v!==null)roles[role[0]]=borne(Math.round(v*echelle),0,100);}
   }
   if(!Object.keys(postes).length)continue;
   const cond=conditions(s,p,x.club);
   out.push({id:p.id,nom:p.name,poste:p.pos,age:p.age,club:x.club?{id:x.club.id,nom:x.club.short||x.club.name||''}:null,indemnite:cond.indemnite,salaire:(!x.club&&typeof negoDemandeLibre==='function'&&negoDemandeLibre(p))||cond.salaire,
    maillots:(a.primaryPositions||[]).slice(),familiarite:niveaux,estime:{postes,roles,potentiel:Math.round((r.pr[0]+r.pr[1])/2)},suivi:r.stage,vu:{saison:r.season,semaine:r.week}});
  }
  return out;
 }
 function project(){
  if(typeof S==='undefined'||!S?.manager)return null;
  const s=S,locked=!!s.live||s.phase==='ended',club=recruteurs(s);
  return {cout:COUT,disponible:!locked&&(s.clubs[s.club]?.cash??0)>=COUT&&attente(s)<4,attente:attente(s),
   priorites:PRIORITES.map(id=>({id,semaines:SEMAINES[id],nouveaux:NOUVEAUX[id]})),
   recruteurs:club?club.map(p=>({id:p.id,nom:p.name,niveau:p.level})):null,
   ...projeterFM(s),
   missions:s.manager.missions.filter(j=>j.cible&&j.status!=='done').map(j=>({id:j.id,rechercheId:j.cible.rechercheId??j.id,status:j.status,remaining:j.remaining,maillot:j.cible.position,role:j.cible.role,priorite:j.cible.priority,cycle:j.cible.cycle})),
   connus:connus(s)};
 }
 // --- Crochets -------------------------------------------------------------------------------------------------------
 let installe=false;
 function installHooks(){
  if(installe)return true;installe=true;
  if(typeof createScoutMission==='function'){
   const avant=createScoutMission;
   createScoutMission=function(family,maxAge,budget,maxWage,criteres){
    // Recherche « comme FM » (marque rechercheFM) : sa propre file, ses dates ; l'ancienne mission sinon.
    if(criteres&&!ancienne()&&typeof S!=='undefined'&&S?.manager)return creerFM(family,maxAge,budget,maxWage,criteres);
    const result=avant.call(this,family,maxAge,budget,maxWage);
    if(result&&criteres&&typeof S!=='undefined'&&S?.manager){const job=S.manager.missions[S.manager.missions.length-1];job.cible=criteres;job.remaining=SEMAINES[criteres.priority];}
    return result;
   };
   Object.assign(createScoutMission,avant);
  }
  if(typeof managerWeek==='function'){
   const avant=managerWeek;
   // La fin d'une mission ciblée remplace le tri de l'ancienne mission (famille seule) : une semaine de travail de plus
   // est comptée le temps de l'ancien traitement, puis la mission est terminée ici.
   managerWeek=function(){
    const s=typeof S==='undefined'?null:S,m=s?.manager;
    const job=m&&s.economy.week>m.lastWeek?m.missions.find(x=>x.status==='active'&&x.cible):null,fin=!!job&&job.remaining===1;
    if(fin)job.remaining=2;
    const result=avant.apply(this,arguments);
    if(fin&&job.status==='active'&&job.remaining===1){
     job.remaining=0;job.status='done';terminer(s,job);
     if(!m.missions.some(x=>x.status==='active')){const q=m.missions.find(x=>x.status==='queued');if(q)q.status='active';}
    }else if(fin&&job.remaining===2)job.remaining=1;
    return result;
   };
   Object.assign(managerWeek,avant);
  }
  return true;
 }
 return {project,validate,execute,installHooks,cible,observer,baseJoueurs,
  _tests:{candidats,terminer,connus,nombreNouveaux,noteRole},ROLES,PRIORITES,NOUVEAUX,SEMAINES,COUT,REGLES,ORIGINES,TYPES};
}
module.exports={files,commands,factory};
