'use strict';
// Responsabilités confiées au staff (Club › Staff › Responsabilités, demande de Léo du 10/12/2026).
// Les réglages qui existaient gardent leurs commandes (feuille, charge collective, soins, briefing, finisseurs, billets) ;
// ce domaine ajoute les nouvelles tâches dans S.manager.delegation.<clé>, absentes = éteintes : une carrière où rien
// n'est coché se rejoue à l'identique (aucune écriture, aucun tirage).
//  - seances : l'adjoint pose chaque semaine les séances collectives (worker.cjs, le planning est hors de la VM) ;
//  - charges : avant la séance, chaque joueur valide reçoit l'intensité conseillée par le kiné ;
//  - individuel : un joueur sans travail individuel choisi reçoit celui que le staff recommande pour son poste ;
//  - doublon : relais des absents et répartition des revenants ;
//  - ete : programme des amicaux et stage, le jour où la décision tombe ;
//  - jeunes : la nouvelle génération du centre est retenue à son arrivée ;
//  - consignes : le staff ajuste les consignes pendant les matchs que le manager dirige ;
//  - courrier : Gabi répond au courrier courant (jamais la presse, une promesse, une dépense, un contrat ou un transfert) ;
//  - contractsStaff : contrats du staff séparés de ceux des joueurs (absente = comme `contracts`).
//  - achats : l'été d'une montée, le directeur sportif du club achète à d'autres clubs avec les budgets du club
//    (fenetre-promu.cjs, promuAchatDelegue). La seule tâche qui dépense une indemnité ; jamais cochée d'elle-même.
// Recrutement (volet 3), une fois par semaine à la clôture (`recrutement`, avant le courrier) ; aucune indemnité n'est
// dépensée, aucune vente n'est acceptée, personne n'est recruté ni promu :
//  - offres : le staff refuse les offres trop basses pour mes joueurs, les autres restent au manager ;
//  - ventes : il propose aux autres clubs des joueurs d'au moins 24 ans, quatrième choix ou plus à leur poste ;
//  - prets : il prête un jeune (23 ans au plus) qui sera titulaire ailleurs, le club d'accueil payant 80 % du salaire.
// Qui s'en charge (d.qui.<tâche> = identifiant du membre, commande `responsabilite {key:'qui:<tâche>'}`) : sans choix,
// rien ne change ; avec un choix, le niveau de ce membre pèse sur la décision. Parti ou en fin de contrat : ignoré.
const files=Object.freeze([]),commands=Object.freeze(['responsabilite']);
function factory(){
 const completion=(function staffCompletionPolicy(){return null;})();
 // Qui peut se charger de quoi (capacités de staff-completion.cjs ; billets : l'encadrement du club).
 const TERRAIN=['assistant','forwards','backs','defence'];
 const FONCTIONS=Object.freeze({officiels:TERRAIN,feuille:TERRAIN,consignes:TERRAIN,individuel:TERRAIN,
  seances:[...TERRAIN,'fitnessLead','conditioning'],training:['fitnessLead','conditioning'],
  charges:['physio','rehab','doctor','fitnessLead','conditioning'],
  briefing:[...TERRAIN,'analyst'],billets:['teamManager','equipment'],offres:['scout'],ventes:['scout'],prets:['scout','formation']});
 const TACHES=Object.freeze(Object.keys(FONCTIONS));
 const INTERRUPTEURS=Object.freeze(['seances','charges','individuel','doublon','ete','jeunes','consignes','courrier','offres','ventes','prets','achats']);
 const RECRUTEMENT=Object.freeze(['offres','ventes','prets']);
 // valeur : sous la valeur du joueur ; tout : en plus, toute approche pour un joueur que je n'ai pas proposé.
 const CONSIGNES_OFFRES=Object.freeze(['valeur','tout']);
 const PRETS_PAR_SAISON=3,VENTES_PROPOSEES=3;
 const CONSIGNES=Object.freeze(['equilibre','econome','jeunes']);
 const COURRIER=Object.freeze(['moral_groupe','promesse_tenue','recrue','supporters_derby','anniversaire','jalon','jalon_carriere','serie','meteo','plan_adverse','tour_championnats']);
 // Ces courriers changent le travail ou les soins : Gabi n'y répond que si la tâche correspondante est confiée aussi.
 const COURRIER_LIE=Object.freeze({seance_adjoint:'training',tests_physiques:'training',kine_bilan:'training',surcharge:'charges',gene:'medical',retour_blesse:'medical',entraineur_avants:'seances',entraineur_arrieres:'seances',analyste:'seances',bilan_match:'seances',arbitre:'seances'});
 // Une réponse qui coûte à la caisse reste au manager.
 const depense=r=>r.effets?.caisse<0||!!r.effets?.appel;
 const PLANS=Object.freeze(['collective','repos','normal','intense']);
 const check=(yes,message)=>{if(!yes)throw Error(message);};
 const state=()=>typeof S==='undefined'?null:S;
 const delegation=s=>s?.manager?.delegation||null;
 const confie=(s,key)=>delegation(s)?.[key]===true;
 const libre=s=>!!s&&!s.live&&s.phase!=='ended'&&!!delegation(s);
 const contrats=()=>typeof dsContratsMonde==='function'&&dsContratsMonde();
 const contratsStaff=d=>d.contractsStaff??d.contracts!==false;
 let installe=false;

 // ------------------------------------------------------------------ la personne choisie
 const membres=s=>(s?.staffCareer?.people||[]).flat().filter(p=>p&&p.clubId===s.club&&p.historical!==true&&Number.isFinite(p.level)&&!(Number.isFinite(p.contractEnd)&&p.contractEnd<s.season));
 const capable=(p,tache)=>tache==='billets'&&p.role==='support'||completion.capabilities(p.roleLabel||p.role).some(c=>FONCTIONS[tache].includes(c));
 const candidats=(s,tache)=>membres(s).filter(p=>capable(p,tache)).sort((a,b)=>b.level-a.level||String(a.id).localeCompare(String(b.id)));
 const choisi=(s,tache)=>{const id=delegation(s)?.qui?.[tache];return id?candidats(s,tache).find(p=>p.id===id)||null:null;};
 const enMatch=()=>nativeSystems.domain('matchDelegation')?.actif?.()===true;
 // La tâche est-elle confiée ? (les avis montrés au manager, eux, ne changent pas)
 const confiee=(s,tache)=>tache==='officiels'?enMatch():tache==='feuille'?true:tache==='billets'?s.billetterie?.delegue===true:delegation(s)?.[tache]===true;
 const acteur=tache=>{const s=state();return delegation(s)&&confiee(s,tache)?choisi(s,tache):null;};
 // Fatigue (charge, avis joueur par joueur) : lue selon « Analyse » du préparateur choisi ; le reste, selon son niveau.
 const niveau=tache=>{const p=acteur(tache);return p?['training','charges'].includes(tache)&&typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'analyse',state()):p.level:null;};
 // Écart au préparateur moyen : de -10 (niveau le plus bas) à +10 (le plus haut) ; il voit la fatigue plus tard ou plus tôt.
 const ecart=lv=>Math.max(-10,Math.min(10,Math.round((lv-65)/2)));
 const empreinte=x=>{let h=2166136261;for(const c of String(x))h=Math.imul(h^c.charCodeAt(0),16777619);return h>>>0;};
 const bref=p=>({id:p.id,level:typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'niveau',state()):p.level,...(typeof CDAttributsStaff!=='undefined'&&CDAttributsStaff.actif(state())?{lettre:p.level}:{}),name:p.name,roleLabel:p.roleLabel?completion.titreChezMoi(p.roleLabel):null});
 // Chance de se tromper d'un membre choisi : nulle au niveau 85, une fois sur trois vers 52. Aucun tirage.
 const trompe=(p,cle,facteur=1)=>empreinte(p.id+'|'+cle)%100<Math.max(0,Math.min(90,(85-(typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'discipline',state()):p.level))*facteur));
 // Un adjoint choisi moins bon laisse certaines semaines sans le détail par camp (calendar-planning.cjs).
 const brouillon=lundi=>{const p=acteur('seances');return !!p&&trompe(p,lundi,2);};
 let juge=null;
 const avec=(p,fn)=>{const avant=juge;if(p)juge=bref(p);try{return fn();}finally{juge=avant;}};

 // ------------------------------------------------------------------ entraînement (avant la séance)
 // Même règle que « Appliquer à tous » de l'avis du kiné, sans enregistrement au milieu de la séance.
 // d.chargesStaff : par joueur réglé, [réglage qu'il avait, réglage posé par le staff].
 function avisDe(p,lv){
  if(lv===null)return avisKine(p);
  const charge=physicalLoadValue(p),forme=Number(conditionSemaineBase(p))||0,e=ecart(lv);
  if(charge>=55-e||forme<60+e)return 'repos';
  return avisKine(p)==='repos'?'normal':avisKine(p);
 }
 function charges(s){
  const d=delegation(s),lv=niveau('charges');
  for(const p of s.clubs[s.club].players){
   if(p.injury>0)continue;
   const avis=avisDe(p,lv);
   if(physicalModeFor(p,s.club)===avis)continue;
   const load=ensurePhysicalLoad(p),avant=d.chargesStaff?.[p.id]?.[0]??load.plan;
   load.plan=intensiteAutoPour(p)===avis?'collective':avis;
   (d.chargesStaff||(d.chargesStaff={}))[p.id]=[avant,load.plan];
  }
 }
 // « Moi » : chaque joueur retrouve le réglage qu'il avait, sauf ceux retouchés depuis.
 function rendreCharges(s,d){
  for(const p of s.clubs[s.club].players){
   const memo=d.chargesStaff?.[p.id],load=p.physicalLoad;
   if(!memo||!load)continue;
   if(load.plan===memo[1])load.plan=memo[0];
   if(load.returnPlanAfterInjury===memo[1])load.returnPlanAfterInjury=memo[0];
  }
  delete d.chargesStaff;
 }
 // d.individuelStaff : travail posé par le staff, par joueur. `revoir` (nouvelle personne) : il reprend ceux-là, jamais
 // un travail que le manager a choisi ou changé.
 function individuel(s,revoir=false){
  const d=delegation(s),qui=acteur('individuel');
  for(const p of s.clubs[s.club].players){
   if(p.lnrRatingsVersion===1&&typeof nativeInSeasonDevelopment==='undefined')continue;
   const pose=p.dev?.specialization;
   if(pose&&!(revoir&&d.individuelStaff?.[p.id]===pose.focus))continue;
   const options=developmentFocusOptions(p);
   let focus=developmentFocusRecommendation(p);
   if(qui&&trompe(qui,p.id))focus=options.find(o=>o!==focus)||focus;
   if(!options.includes(focus))continue;
   const spec=ensureSpecialization(p);
   if(spec.focus!==focus){spec.focus=focus;spec.xp=0;} // comme à la main : pas d'XP reportée
   (d.individuelStaff||(d.individuelStaff={}))[p.id]=focus;
  }
 }

 // ------------------------------------------------------------------ après une avance du temps
 function jeunes(s){if(confie(s,'jeunes')&&typeof CDNativeAcademyGroups!=='undefined')CDNativeAcademyGroups.settleIntake(s);}
 function ete(s){
  if(!confie(s,'ete')||typeof CDReprise==='undefined')return;
  for(const decision of CDReprise.due(s))nativeSystems.domain('reprise').execute('reprise_decide',{decision,option:'staff'});
 }
 function doublon(s){
  if(!confie(s,'doublon'))return;
  const domaine=nativeSystems.domain('semaineDoublon');
  let p=domaine.project();
  if(!p.available)return;
  if(p.fixtureId&&!p.traitee){domaine.execute('doublon_staff',{fixtureId:p.fixtureId});p=domaine.project();}
  if(p.retours.some(r=>r.choix===null))domaine.execute('doublon_retour',{staff:true});
 }
 function courrier(s){
  if(!confie(s,'courrier')||!Array.isArray(s.clubMail?.mails))return;
  const boite=nativeSystems.domain('clubMail');
  for(const m of s.clubMail.mails.filter(x=>x.status==='nouveau')){
   const lie=COURRIER_LIE[m.type];
   if(lie?!confie(s,lie):!COURRIER.includes(m.type))continue;
   // Aucune réponse possible hors écran, ou plus possible aujourd'hui : le courrier reste au manager.
   try{
    const choice=boite.adjoint(s,m.id,depense);
    if(!choice)continue;
    boite.execute('club_mail_reply',{id:m.id,choice},true);
    m.delegue=true;
   }catch(e){}
  }
 }
 function observe(){
  const s=state();
  if(!libre(s))return false;
  jeunes(s);ete(s);doublon(s);courrier(s);
  return true;
 }

 // ------------------------------------------------------------------ recrutement (une fois par semaine)
 // Nombre de joueurs de l'effectif meilleurs que lui à son poste (0 = le premier choix).
 const rang=(s,p)=>s.clubs[s.club].players.filter(x=>x.id!==p.id&&x.pos===p.pos&&niveauMatch(x)>niveauMatch(p)).length;
 const feuille=s=>new Set([...(s.lineup||[]),...(s.reserves||[])]);
 const parNiveau=liste=>[...liste].sort((a,b)=>niveauMatch(a)-niveauMatch(b)||String(a.id).localeCompare(String(b.id)));
 function offres(s,d){
  if(!confie(s,'offres')||typeof venteRepondre!=='function')return;
  const qui=acteur('offres'),tout=d.offresConsigne==='tout';
  // Jamais d'exigence au-dessus du plafond d'indemnité : l'offre maximale doit parvenir au manager.
  const plafonne=(p,f)=>typeof calIndemnite==='function'?calIndemnite(p,f):f;
  for(const o of [...(s.economy.offers||[])]){
   const p=s.clubs[s.club].players.find(x=>x.id===o.playerId),buyer=s.clubs[o.buyer];
   // Une offre que le manager a déjà discutée (« demander plus ») reste la sienne.
   if(!p||!buyer||o.countered||o.expires<s.economy.week)continue;
   const approche=!!o.spontaneous;
   let seuil=plafonne(p,transferValue(p))*(!approche?.9:rang(s,p)<2?1.2:1);
   if(qui&&trompe(qui,o.id))seuil*=.85;
   seuil=plafonne(p,seuil);
   if(!(tout&&approche)&&o.fee>=seuil)continue;
   const reponse={offerId:o.id,action:'decline'},fee=o.fee;
   try{typeof affairesVenteReponse==='function'?affairesVenteReponse(reponse,()=>venteRepondre(reponse)):venteRepondre(reponse);}catch(e){continue;}
   transferEvent('Le staff a refusé l’offre de '+buyer.name+' pour '+p.name+' ('+venteEuros(fee)+').');
  }
 }
 // Retire de la vente un joueur proposé par le staff ; avec une offre en attente, il reste proposé : la retirer la perdrait.
 const retirer=(s,id)=>{
  if(!s.economy?.listings?.[id]||!s.clubs[s.club].players.some(p=>p.id===id))return true;
  if((s.economy.offers||[]).some(o=>o.playerId===id&&!o.spontaneous))return false;
  venteListe({playerId:id,listed:false});return true;
 };
 // d.ventesStaff : joueurs proposés par le staff. Retiré par le manager, il n'est pas reproposé.
 function ventes(s,d){
  if(!confie(s,'ventes')||typeof venteListe!=='function')return;
  const qui=acteur('ventes'),listes=s.economy.listings,effectif=s.clubs[s.club].players,titulaires=feuille(s),memo=[];
  // Les listes de vente sont vidées au changement de saison : les propositions de l'an passé redeviennent possibles.
  if(d.ventesSaison!==s.season){delete d.ventesStaff;d.ventesSaison=s.season;}
  for(const id of d.ventesStaff||[]){
   const p=effectif.find(x=>x.id===id);
   if(!p)continue;
   if(!titulaires.has(id)&&rang(s,p)>=2)memo.push(id);
   else if(!retirer(s,id))memo.push(id);
  }
  let proposes=memo.filter(id=>listes[id]).length;
  for(const p of parNiveau(effectif)){
   if(proposes>=VENTES_PROPOSEES)break;
   if(memo.includes(p.id)||listes[p.id]||titulaires.has(p.id)||p.injury>0||!(p.age>=24)||!(p.contractEnd>s.season))continue;
   if(rang(s,p)<(qui&&trompe(qui,p.id)?2:3)||venteRaisonListe(p)||venteGarde(p))continue;
   venteListe({playerId:p.id,listed:true});memo.push(p.id);proposes++;
   transferEvent('Le staff propose '+p.name+' aux autres clubs.');
  }
  if(memo.length)d.ventesStaff=memo;else delete d.ventesStaff;
 }
 // « Moi » : les joueurs proposés par le staff sont retirés de la liste, sauf ceux qui ont une offre à trancher.
 function rendreVentes(s,d){
  if(typeof venteListe==='function')for(const id of d.ventesStaff||[])retirer(s,id);
  delete d.ventesStaff;
 }
 // Un prêt par semaine au plus. d.pretsStaff : ceux de la saison, pour le plafond.
 function prets(s,d){
  if(!confie(s,'prets')||typeof venteJour!=='function')return;
  const domaine=nativeSystems.domain('pretsPros'),jour=venteJour();
  if(!jour||!domaine.ouvert(s))return;
  const st=domaine.courant(s),deja=st.prets.filter(l=>l.saison===s.season&&d.pretsStaff?.includes(l.joueur)).map(l=>l.joueur);
  if(deja.length>=PRETS_PAR_SAISON)return;
  const qui=acteur('prets'),titulaires=feuille(s),ordre=['elite','accession','nationale'];
  const accueils=s.clubs.filter(c=>c.id!==s.club&&domaine.REGLES.destinations.includes(domaine.division(s,c.id)));
  // Une offre en attente reste à trancher ; vendu, pré-contrat, appelé du centre : mêmes refus qu’à la vente.
  const attendus=new Set((s.economy.offers||[]).filter(o=>o.expires>=s.economy.week).map(o=>o.playerId));
  for(const p of parNiveau(s.clubs[s.club].players).reverse()){
   if(attendus.has(p.id)||venteRaisonListe(p))continue;
   if(!(p.age<=23)||titulaires.has(p.id)||s.economy.listings[p.id]||rang(s,p)<2||!domaine.eligible(s,st,p)||venteGarde(p))continue;
   // Titulaire seulement : c'est la plus petite part de salaire gardée. Seulement un accueil qui laisse le rappel (14/12/2026 :
   // le manager doit pouvoir rappeler un joueur prêté par le staff) ; sans cela, le staff garde le joueur.
   const ouverts=accueils.filter(c=>{const x=domaine.destination(s,st,p,c,jour);return !x.blocage&&x.temps==='titulaire'&&x.rappel;})
    .sort((a,b)=>ordre.indexOf(domaine.division(s,a.id))-ordre.indexOf(domaine.division(s,b.id))||a.id-b.id);
   if(!ouverts.length)continue;
   // Un responsable moins bon se contente du niveau le plus bas.
   const club=qui&&trompe(qui,p.id)?ouverts[ouverts.length-1]:ouverts[0];
   try{domaine.conclure(s,p.id,club.id,jour);}catch(e){continue;}
   d.pretsStaff=[...deja,p.id];
   transferEvent('Le staff prête '+p.name+' à '+club.name+'.');
   return;
  }
 }
 function recrutement(){
  const s=state(),d=delegation(s);
  if(!libre(s)||!s.worldMode||!s.economy||!RECRUTEMENT.some(k=>confie(s,k)))return false;
  if(d.recrutementSemaine===s.economy.week)return false;
  d.recrutementSemaine=s.economy.week;
  offres(s,d);ventes(s,d);prets(s,d);
  return true;
 }

 // ------------------------------------------------------------------ « Tout reprendre »
 function reprendre(s,d){
  rendreCharges(s,d);rendreVentes(s,d);
  for(const key of INTERRUPTEURS)delete d[key];
  delete d.qui;
  d.training=false;
  if(d.medical!==undefined)d.medical=false;
  if(d.briefing!==undefined)d.briefing=false;
  if(typeof feuilleMode==='function'&&feuilleMode()!=='historique')reglerFeuille('manuel');else d.lineup=false;
  if(contrats()){d.contracts=false;d.contractsStaff=false;}
  if(s.worldMode&&!s.finisseurs?.demander)nativeSystems.domain('finisseurs').execute('finisseurs_plan',{demander:true});
  if(s.billetterie?.delegue&&typeof budgetBilletterieCommande==='function'){try{budgetBilletterieCommande('club_ticket_delegate',{delegue:false});}catch(e){s.billetterie.delegue=false;}}
 }

 // ------------------------------------------------------------------ domaine
 function execute(command,payload){
  const s=state(),d=delegation(s);
  check(command==='responsabilite'&&!!payload&&Object.keys(payload).length===2&&typeof payload.key==='string','Réglage inconnu.');
  check(!!d,'Crée ou importe une carrière.');
  check(!s.live||s.live.finished&&s.worldMode?.resultConfirmed===true,'Réglage indisponible pendant un match.');
  const {key,value}=payload;
  if(key.startsWith('qui:')){
   const tache=key.slice(4);
   check(TACHES.includes(tache)&&typeof value==='string','Réglage inconnu.');
   if(value){check(candidats(s,tache).some(p=>p.id===value),'Ce membre ne peut pas s’en charger.');(d.qui||(d.qui={}))[tache]=value;}
   else if(d.qui)delete d.qui[tache];
   if(d.qui&&!Object.keys(d.qui).length)delete d.qui;
   if(tache==='individuel'&&confie(s,'individuel')&&libre(s))individuel(s,true);
  }
  else if(key==='consigneOffres'){check(CONSIGNES_OFFRES.includes(value),'Consigne indisponible.');d.offresConsigne=value;}
  else if(key==='consigne'){check(contrats()&&CONSIGNES.includes(value),'Consigne indisponible.');d.contractsPolicy=value;}
  else{
   check(typeof value==='boolean','Réglage invalide.');
   if(INTERRUPTEURS.includes(key)){
    if(value)d[key]=true;else{delete d[key];if(key==='charges')rendreCharges(s,d);if(key==='ventes')rendreVentes(s,d);}
    // Le recrutement commence à la prochaine clôture de semaine, jamais au clic.
    if(value&&RECRUTEMENT.includes(key)&&s.economy)d.recrutementSemaine=s.economy.week;
    // Les deux tâches qui arrêtent « Continuer » : traitées tout de suite si elles attendent.
    if(value&&libre(s)){if(key==='doublon')doublon(s);if(key==='ete')ete(s);}
   }else if(key==='contratsJoueurs'){
    check(contrats(),'Délégation des contrats indisponible.');
    if(d.contractsStaff===undefined)d.contractsStaff=contratsStaff(d);
    d.contracts=value;
   }else if(key==='contratsStaff'){check(contrats(),'Délégation des contrats indisponible.');d.contractsStaff=value;}
   else{check(key==='reprendre'&&value===true,'Réglage inconnu.');reprendre(s,d);}
  }
  return {responsabilite:{key,value}};
 }
 const resume=j=>j&&j.name?{id:String(j.id),name:j.name,level:j.lettre??j.level,roleLabel:j.roleLabel&&completion.titreChezMoi(j.roleLabel)}:null;
 function project(){
  const s=state(),d=delegation(s);
  if(!d)return {available:false};
  const juges=typeof staffJudges==='function'?Object.values(staffJudges(s.club)).sort((a,b)=>b.level-a.level||String(a.id).localeCompare(String(b.id))):[];
  const dir=contrats()?dsContratsDirecteur():null;
  const marche=!!s.worldMode&&typeof venteListe==='function';
  return {available:true,
   // Achats de la montée : seulement dans une carrière qui a la règle.
   valeurs:Object.fromEntries(INTERRUPTEURS.filter(key=>key!=='achats'||!!s.achatsPromu).map(key=>[key,d[key]===true])),
   disponibles:{doublon:!!s.worldMode&&typeof nativeSemaineDoublon!=='undefined'&&nativeSemaineDoublon===true&&s.national?.role?.club!==false,
    ete:!!s.reprise,jeunes:s.academyGroupPolicy===3,
    offres:marche,ventes:marche,prets:marche&&nativeSystems.domain('pretsPros').ouvert(s),
    ...(s.achatsPromu&&typeof promuFenetre==='function'?{achats:marche&&(d.achats===true||!!promuFenetre())}:{})},
   consigneOffres:CONSIGNES_OFFRES.includes(d.offresConsigne)?d.offresConsigne:'valeur',
   contrats:dir?{joueurs:d.contracts!==false,staff:contratsStaff(d),consigne:CONSIGNES.includes(d.contractsPolicy)?d.contractsPolicy:'equilibre',directeur:{name:dir.nom,level:dir.evaluation}}:null,
   qui:Object.fromEntries(TACHES.map(t=>[t,choisi(s,t)?.id??null])),
   candidats:Object.fromEntries(TACHES.map(t=>[t,candidats(s,t).map(p=>p.id)])),
   juge:resume(juges[0])};
 }
 function validate(s){
  const d=delegation(s);
  if(!d)return true;
  for(const key of [...INTERRUPTEURS,'contractsStaff'])check(d[key]===undefined||typeof d[key]==='boolean','Responsabilité du staff invalide.');
  const memo=d.chargesStaff;
  const qui=d.qui;
  check(qui===undefined||!!qui&&typeof qui==='object'&&!Array.isArray(qui)&&Object.entries(qui).every(([t,id])=>TACHES.includes(t)&&typeof id==='string'&&id.length<=200),'Responsable du staff invalide.');
  check(d.offresConsigne===undefined||CONSIGNES_OFFRES.includes(d.offresConsigne),'Consigne des offres invalide.');
  check(d.recrutementSemaine===undefined||Number.isInteger(d.recrutementSemaine),'Semaine de recrutement invalide.');
  for(const liste of [d.ventesStaff,d.pretsStaff])check(liste===undefined||Array.isArray(liste)&&liste.length<=200&&liste.every(x=>typeof x==='string'&&x.length<=200),'Joueurs suivis par le staff invalides.');
  const travaux=d.individuelStaff;
  check(travaux===undefined||!!travaux&&typeof travaux==='object'&&!Array.isArray(travaux)&&Object.values(travaux).every(x=>typeof x==='string'&&x.length<=60),'Travaux posés par le staff invalides.');
  check(memo===undefined||!!memo&&typeof memo==='object'&&!Array.isArray(memo)&&Object.values(memo).every(x=>Array.isArray(x)&&x.length===2&&x.every(plan=>PLANS.includes(plan))),'Charges réglées par le staff invalides.');
  return true;
 }
 function installHooks(){
  if(installe||typeof trainWeek!=='function')return true;
  installe=true;
  globalThis.nativeResponsableNiveau=niveau;
  globalThis.nativeResponsableActeur=acteur;
  globalThis.nativeResponsableBrouillon=brouillon;
  if(typeof staffJudges==='function'){
   const juges=staffJudges;
   staffJudges=function(clubId){return juge&&clubId===S.club?{avants:juge,arrieres:juge}:juges.apply(this,arguments);};
  }
  if(typeof staffSheetJudges==='function'){
   const feuille=staffSheetJudges;
   staffSheetJudges=function(c){const j=feuille.apply(this,arguments),p=j&&acteur('feuille');if(p){j.avants=bref(p);j.arrieres=bref(p);}return j;};
  }
  // Match confié : ses consignes et ses changements ; match dirigé : les consignes en direct.
  if(typeof pilotageStaffAvis==='function'){
   const avis=pilotageStaffAvis;
   pilotageStaffAvis=function(l){
    const s=state(),direct=!!l&&!!s&&l===s.live,p=direct?acteur(enMatch()?'officiels':'consignes'):null;
    if(p&&enMatch()&&l.staffJudges?.[l.userSide]&&l.staffJudges[l.userSide].avants?.id!==p.id)l.staffJudges[l.userSide]={avants:bref(p),arrieres:bref(p)};
    return avec(p,()=>avis.apply(this,arguments));
   };
  }
  if(typeof staffTrainingDecision==='function'){
   const preparateur=staffTrainingDecision;
   staffTrainingDecision=function(s,mode){const r=preparateur.apply(this,arguments),lv=r.delegated?niveau('training'):null;if(lv!==null)r.mode=r.meanFitness<75+ecart(lv)?'repos':'normal';return r;};
  }
  const seance=trainWeek;
  trainWeek=function(){
   const s=state();
   if(libre(s)&&!s.trained){if(confie(s,'individuel'))individuel(s);if(confie(s,'charges'))charges(s);}
   return seance.apply(this,arguments);
  };
  Object.assign(trainWeek,seance);
  if(typeof advanceRugby==='function'){
   const avance=advanceRugby;
   advanceRugby=function(l){
    const result=avance.apply(this,arguments),s=state();
    if(l&&s&&l===s.live&&l.userSide>=0&&!l.finished&&confie(s,'consignes')&&typeof pilotageStaff==='function')pilotageStaff(l);
    return result;
   };
   Object.assign(advanceRugby,avance);
  }
  return true;
 }
 return {project,validate,execute,installHooks,observe,recrutement};
}
// La politique des capacités du staff est recomposée dans la fabrique sérialisée (même procédé que staff-services.cjs).
const serializedFactory=Function('return ('+factory.toString().replace('function staffCompletionPolicy(){return null;}',require('./staff-completion.cjs').factory.toString())+')')();
module.exports={files,commands,factory:serializedFactory};
