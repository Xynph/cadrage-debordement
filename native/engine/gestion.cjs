'use strict';
// Runs inside the native VM. Only explicit commands reach these controllers.
module.exports=function nativeGestion(command,p){
 const requireThat=(ok,message)=>{if(!ok)throw Error(message);};
 // Match du manager en carrière Monde (pilotage) : remplacements, rôles et consignes passent par la file du prochain
 // arrêt de jeu (native/engine/match-arrets.cjs), sans pause ; les autres matchs gardent leurs règles d'avant.
 const file=()=>typeof CDMatchArrets!=='undefined'&&S.live&&CDMatchArrets.actif(S.live)?CDMatchArrets:null;
 if(command==='set_collective_focus'){requireThat(setCollectiveFocus(p.focus),'Préparation collective indisponible : séance appliquée, match en cours ou option inconnue.');return;}
 if(command==='set_opponent_level'){requireThat(!S.live&&S.phase!=='ended'&&Object.hasOwn(DIFFICULTIES,p.level),'Niveau adverse indisponible.');setDifficulty(p.level);return;}
 // « Confier aussi les prolongations au staff » (prolongations-staff.cjs) : réglable aussi entre deux saisons, mode Monde.
 if(command==='set_delegation'&&p.key==='contracts'){requireThat(!S.live&&typeof p.enabled==='boolean'&&typeof dsContratsMonde==='function'&&dsContratsMonde(),'Délégation des prolongations indisponible.');S.manager.delegation.contracts=p.enabled;save();render();return;}
 if(command==='set_delegation'&&p.key==='feuille'){
  requireThat(!(S.live&&!(S.live.finished&&S.worldMode?.resultConfirmed===true))&&FEUILLE_MODES.includes(p.mode),'Délégation indisponible ou invalide.');
  reglerFeuille(p.mode);
  // Résultat validé : seul le réglage change, le staff composera au prochain match.
  if(p.mode==='vides'&&!S.live)repairSheet();
  if(p.mode==='manuel')viderIndisponiblesFeuille();
  // « Le staff fait la composition » : le staff compose dès le choix.
  if(p.mode==='staff'&&!S.live)autoLineup();
  save();render();return;
 }
 if(command==='set_delegation'){
  requireThat(!(S.live&&!(S.live.finished&&S.worldMode?.resultConfirmed===true))&&S.phase!=='ended'&&['lineup','training'].includes(p.key)&&typeof p.enabled==='boolean','Délégation indisponible ou invalide.');
  const avant=feuilleMode();
  setDelegation(p.key,p.enabled);
  // « Sélection des 23 » confiée hors « historique » : même choix que « Le staff fait la composition », composé aussitôt.
  if(p.key==='lineup'&&!S.live&&avant!=='historique'&&avant!=='staff'&&feuilleMode()==='staff'){autoLineup();save();render();}
  return;
 }
 if(command==='set_development_focus'){
  const target=club().players.find(x=>x.id===p.playerId)||S.development.academy.find(x=>x.id===p.playerId);
  requireThat(target&&(target.lnrRatingsVersion!==1||typeof nativeInSeasonDevelopment!=='undefined'),'Spécialisation indisponible sur ce profil à évolution annuelle.');
  requireThat(setDevelopmentFocus(p.playerId,p.focus),'Objectif indisponible : séance appliquée, match en cours ou qualité inconnue.');return;
 }
 if(command==='promote_academy'){
  requireThat(p.confirmed===true&&!S.live&&S.phase!=='ended','Confirme le salaire et la promotion hors match.');
  const target=S.development.academy.find(x=>x.id===p.playerId);
  requireThat(target&&professionalPlaces()>0,'Espoir indisponible ou effectif complet.');
  requireThat(promoteYouth(p.playerId),'Promotion refusée.');return;
 }
 if(command==='scout_mission'){
  requireThat(p.confirmed===true&&!S.live&&S.phase!=='ended','Confirme la mission à 5 000 € hors match.');
  requireThat([p.family,p.maxAge,p.budget,p.maxWage].every(Number.isInteger),'Critères entiers requis.');
  // Recherche ciblée (recherche-ciblee.cjs) : maillot, rôle, minimums, priorité et recruteurs, validés avant le paiement.
  const cible=typeof nativeSystems!=='undefined'?nativeSystems.domain('rechercheCiblee')?.cible(p)??null:null;
  requireThat(createScoutMission(p.family,p.maxAge,p.budget,p.maxWage,cible),'Mission refusée : critères, trésorerie ou quatre missions déjà en cours.');return;
 }
 // Plusieurs postes d'un coup (bannière des Bleus : « Faire souffler les 9 ») : tout ou rien, dans l'ordre donné.
 if(command==='set_lineup'&&Array.isArray(p.changes)){
  requireThat(!S.live&&S.phase!=='ended','Composition indisponible.');
  requireThat(p.changes.length>0&&p.changes.length<=23&&p.changes.every(c=>c&&typeof c==='object'&&!Array.isArray(c.changes)),'Changements invalides.');
  const avant=[S.lineup.slice(),S.reserves.slice()];
  try{for(const c of p.changes)nativeGestion('set_lineup',{slot:c.slot,playerId:c.playerId});}
  catch(error){S.lineup=avant[0];S.reserves=avant[1];throw error;}
  return {lineupChange:{batch:p.changes.length}};
 }
 if(command==='set_lineup'){
  requireThat(!S.live&&S.phase!=='ended','Composition indisponible.');requireThat(Number.isInteger(p.slot)&&p.slot>=0&&p.slot<23,'Poste invalide.');
  const eligible=(player,slot)=>slot<15?slotEligible(player,slot):benchEligible(player,slot-15),all=[...S.lineup,...S.reserves],candidate=p.playerId===null?null:player(p.playerId);
  const available=player=>clubMatchEligible(player)&&(feuilleMode()==='historique'||!CDWorldCareer.active(S)||!CDWorldCareer.clubReleaseOn(S,player.id));
  requireThat(p.playerId===null||available(candidate)&&eligible(candidate,p.slot),'Joueur absent, blessé ou non qualifié.');
  const previous=p.playerId===null?-1:all.indexOf(p.playerId),out=all[p.slot];
  if(previous>=0&&previous!==p.slot){const old=player(out);all[previous]=available(old)&&eligible(old,previous)?out:null;}
  all[p.slot]=p.playerId;
  if(typeof CDWorldJapanQuota!=='undefined')requireThat(CDWorldJapanQuota.nominations(S,club(),all.slice(0,15),all.slice(15),{partial:true}),'Championnat japonais : inscription ou quota de composition dépassé.');
  requireThat(new Set(all.filter(Boolean)).size===all.filter(Boolean).length,'Un joueur ne peut occuper deux postes.');
  S.lineup=all.slice(0,15);S.reserves=all.slice(15);
  if(typeof nativePositionAptitudes!=='undefined')nativePositionAptitudes.noterRepos?.(club(),p.slot,out,p.playerId);
  // Un jeune appelé du centre qui n'a plus de place sur la feuille retourne au centre.
  if(typeof nativeSystems!=='undefined')nativeSystems.domain('espoirsMatch')?.returnOwn(S);
  return {lineupChange:{slot:p.slot,playerId:p.playerId,fromSlot:previous>=0?previous:null,swapped:previous>=0&&previous!==p.slot&&!!all[previous],vacatedSlot:previous>=0&&previous!==p.slot&&!all[previous]?previous:null,displacedPlayerId:out??null}};
 }
 if(command==='set_tactics'){
  requireThat(Object.hasOwn(TACTICS,p.attack)&&Object.hasOwn(DEFENCES,p.defense),'Consigne inconnue.');
  // Consignes individuelles (buteur, secours, lanceur, jeu au pied) : avant le coup d'envoi seulement.
  if(Object.hasOwn(p,'roles')){
   requireThat(!S.live&&S.phase!=='ended','Les tireurs et le lanceur se désignent avant le coup d’envoi.');
   requireThat(setPlayerRoles(p.roles),'Rôle inconnu ou joueur absent de l’effectif.');
  }
  if(S.live){requireThat(tacticalRules(S.live)&&S.live.paused&&!S.live.finished&&!presentationPending(S.live),'Mets le match en pause pour changer les consignes.');setLiveTactic(p.attack);setLiveDefence(p.defense);}
  else{requireThat(S.phase!=='ended','Saison terminée.');S.tactic=p.attack;setDefence(p.defense);}return;
 }
 if(command==='set_consignes'){
  // Consignes en direct (match-pilotage.js) : sans pause, effet dès la minute suivante.
  requireThat(S.live&&!S.live.finished&&typeof setConsigne==='function'&&S.live.pilotage,'Consignes indisponibles pour ce match.');
  if(file())return {fileArret:file().ajouter(S.live,{type:'consigne',axe:p.axe,valeur:p.valeur})};
  // Plan de jeu (attaque, défense, pénalités) : comme avant, seulement match en pause.
  if(typeof CONSIGNES_PLAN!=='undefined'&&Object.hasOwn(CONSIGNES_PLAN,p.axe)){requireThat(S.live.paused&&!presentationPending(S.live),'Mets le match en pause pour changer le plan de jeu.');requireThat(setPlan(S.live,p.axe,p.valeur),'Réglage inconnu.');return;}
  requireThat(setConsigne(S.live,p.axe,p.valeur),'Consigne inconnue.');return;
 }
 if(command==='appliquer_staff'){
  // Avis du staff (match-pilotage.js) : ses consignes, toutes ou celles d'une bulle de Gabi (`axes`), sans pause ;
  // elles attendent le prochain arrêt de jeu (file native/engine/match-arrets.cjs, auteur 'adjoint').
  requireThat(S.live&&!S.live.finished&&typeof appliquerAvisStaff==='function'&&S.live.pilotage,'Consignes indisponibles pour ce match.');
  requireThat(p.axes===undefined||Array.isArray(p.axes)&&p.axes.length<=8&&p.axes.every(x=>typeof x==='string'),'Consignes du staff invalides.');
  requireThat(appliquerAvisStaff(S.live,p.axes),'Le staff n’a rien à proposer.');return;
 }
 if(command==='set_role_direct'){
  // Rôles en direct (match-actions.js) : buteur, secours, lanceur, botteur parmi les joueurs sur le terrain.
  requireThat(S.live&&!S.live.finished&&typeof setPlayerRoleLive==='function','Rôles indisponibles pour ce match.');
  if(file())return {fileArret:file().ajouter(S.live,{type:'responsabilite',role:p.role,id:p.id??null})};
  requireThat(setPlayerRoleLive(S.live,p.role,p.id??null),'Rôle inconnu ou joueur absent du terrain.');return;
 }
 if(command==='cri'){
  // Cri de la touche (match-pilotage.js) : sans pause, effet court qui s'use si on le répète.
  requireThat(S.live&&!S.live.finished&&typeof crier==='function'&&S.live.pilotage,'Cris indisponibles pour ce match.');
  // Cri à un joueur (`joueur` : son identifiant) : bien ou mal pris, réaction rendue après coup (sens ▲ / ▼).
  if(p.joueur!==undefined){
   requireThat(typeof p.joueur==='string'&&typeof crierJoueur==='function','Cri à un joueur indisponible.');
   const r=crierJoueur(S.live,p.joueur,p.id);requireThat(r,'Cri inconnu ou joueur absent du terrain.');return {criJoueur:r};
  }
  requireThat(crier(S.live,p.id),'Cri inconnu ou pas encore possible.');return;
 }
 if(command==='set_penalty_policy'){
  // Consigne sur pénalité pendant le match (tir au but, pénaltouche, jouer vite à la main, ou selon le contexte).
  requireThat(Object.hasOwn(PENALTY_POLICIES,p.policy),'Consigne sur pénalité inconnue.');
  requireThat(S.live&&S.live.paused&&!S.live.finished&&!presentationPending(S.live),'Mets le match en pause pour changer la consigne sur pénalité.');
  setPenaltyPolicy(p.policy);return;
 }
 // Règle « Auto » d'un niveau de forme (0 = < 60 % … 4 = ≥ 90 %) : repos, normal ou intense (dist/development.js).
 if(command==='set_intensite_auto'){requireThat(setIntensiteAuto(p.niveau,p.mode),'Règle indisponible : match en cours, niveau ou intensité inconnus.');return;}
 if(command==='appliquer_avis_kine'){requireThat(appliquerAvisKine()>=0,'Charge indisponible : séance appliquée ou match en cours.');return;}
 if(command==='set_player_load'){requireThat(setPhysicalTraining(p.playerId,p.mode),'Charge indisponible : séance appliquée, joueur absent ou match en cours.');return;}
 if(command==='promote_cover'){
  requireThat(p.confirmed===true,'Confirme le salaire hebdomadaire de chaque renfort.');
  requireThat(!S.live&&S.phase!=='ended','Promotion indisponible pendant le match ou après la saison.');
  const historical=feuilleMode()==='historique';
  // complement : les jeunes du centre montent, et seuls les renforts nettement meilleurs sont engagés.
  const complement=p.complement===true&&globalThis.nativeAncienJeunesDabord!==true;
  let sheet;
  if(historical){
   repairSheet();sheet={lineup:S.lineup,bench:S.reserves};
  }else{
   const own=club(),team={...own,players:own.players.map(p=>({...p}))};
   sheet=buildSheet(team,S.lineup,S.reserves);
  }
  const slots=vacantMatchSlots(sheet.lineup,sheet.bench),count=slots.length;
  if(Object.hasOwn(p,'expectedSlots')){
   requireThat(Array.isArray(p.expectedSlots)&&p.expectedSlots.length===count&&slots.every((slot,i)=>slot===p.expectedSlots[i]),
    'La feuille a changé. Consulte le nouveau devis de renfort.');
  }
  requireThat(count>0,'La feuille de match est déjà complète.');
  requireThat(complement||count<=professionalPlaces(),'Effectif trop important pour promouvoir ces joueurs.');
  // Copies : la montée des jeunes écrit dans la feuille en place.
  const lineup=S.lineup.slice(),bench=S.reserves.slice();
  // Le devis annonce les places que les recrues prendront : quand le staff tient la feuille (« staff », « vides »),
  // elles y restent. En « Je fais moi-même », la feuille du manager n'est pas touchée.
  const rendre=!historical&&(feuilleMode()==='manuel'||globalThis.nativeAncienJokerQualifie===true);
  if(!historical&&!complement){S.lineup=sheet.lineup;S.reserves=sheet.bench;}
  let signes;
  try{
   if(Object.hasOwn(p,'expectedTotalWeeklySalary')){
    const contracts=typeof budgetDevisRenforts==='function'&&budgetActif()&&budgetMonde()?budgetDevisRenforts(complement):null;
    if(complement)requireThat(contracts?.length>0&&contracts.length<=professionalPlaces(),'Aucun renfort à engager.');
    const total=contracts?contracts.reduce((sum,c)=>sum+c.salary,0):count*(typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():COVER_WEEKLY_SALARY);
    requireThat(p.expectedTotalWeeklySalary===total&&(!Object.hasOwn(p,'expectedContracts')||
     contracts&&Array.isArray(p.expectedContracts)&&p.expectedContracts.length===contracts.length&&
     contracts.every((c,i)=>p.expectedContracts[i]?.id===c.id&&p.expectedContracts[i]?.salary===c.salary&&p.expectedContracts[i]?.slot===c.slot)),
     'La feuille a changé. Consulte le nouveau devis de renfort.');
   }
   const avant=club().players.length;
   if(complement)budgetComplementer();else promoteCover();
   requireThat(sheetErrors().length===0,'La promotion ne permet pas de compléter une feuille qualifiée.');
   signes=club().players.slice(avant).filter(j=>!j.espoirLoan);
  }catch(e){if(!historical){S.lineup=lineup;S.reserves=bench;}throw e;}
  // Les jeunes montés pour l'essai repartent avec la feuille du manager rendue.
  if(rendre){S.lineup=lineup;S.reserves=bench;if(complement)nativeSystems.domain('espoirsMatch').returnOwn(S);}
  const totalWeeklySalary=signes.reduce((sum,joueur)=>sum+joueur.salary,0);
  const coverSalary=signes.every(joueur=>joueur.salary===signes[0]?.salary)?signes[0]?.salary:null;
  return {coverage:{count,weeklySalary:coverSalary,totalWeeklySalary,message:`${count} renfort${count===1?'':'s'} signé${count===1?'':'s'}. Salaires supplémentaires de ${totalWeeklySalary.toLocaleString('fr-FR')} € par semaine.`+(historical?' Feuille à 23 complète.':'')}};
 }
 // Recrutement et prolongation : corps partagé nativeContratSigner (plus bas, global de la VM), aussi appelé par la
 // signature d'une affaire de joueur libre (affaires-transferts.cjs).
 if(command==='recruit'||command==='extend_contract')return nativeContratSigner(command,p);
 // Rallonge demandée au conseil (budget-transferts.cjs, R3 bis) : {amount, confirmed:true} ; réponse dans meta.transferBudgetExtension.
 if(command==='transfer_budget_extension'){requireThat(typeof budgetTransfertsRallonge==='function','Budget de transferts indisponible.');return {transferBudgetExtension:budgetTransfertsRallonge(p)};}
 if(command==='salary_budget_shift'){requireThat(typeof budgetSalairesVirer==='function','Budget salaires indisponible.');return {salaryBudgetShift:budgetSalairesVirer(p)};}
 if(command==='salary_budget_extension'){requireThat(typeof budgetSalairesRallonge==='function','Budget salaires indisponible.');return {salaryBudgetExtension:budgetSalairesRallonge(p)};}
 // Vente de joueurs (vente-joueurs.cjs) : proposer / retirer un joueur ; répondre à une offre reçue.
 if(command==='sale_list'){requireThat(typeof venteListe==='function'&&S.phase!=='ended','Vente de joueurs indisponible.');return venteListe(p);}
 if(command==='sale_answer'){requireThat(typeof venteRepondre==='function'&&S.phase!=='ended','Vente de joueurs indisponible.');return typeof affairesVenteReponse==='function'?affairesVenteReponse(p,()=>venteRepondre(p)):venteRepondre(p);}
 // Pré-contrat avec un joueur d'un autre club en fin de contrat (calendrier-mutations.cjs) : réponse dans meta.preContract.
 if(command==='precontract_offer'){requireThat(typeof preContratProposer==='function'&&S.phase!=='ended','Pré-contrats indisponibles.');return preContratProposer(p);}
 // Récap de saison, écran du conseil : intention sur un contrat qui s'achève (prolongations-staff.cjs).
 if(command==='recap_contract'){requireThat(S.phase==='ended'&&!S.live&&typeof recapContratChoisir==='function'&&typeof p.playerId==='string'&&typeof p.choice==='string','Contrats du récap indisponibles.');const choisi=recapContratChoisir(p.playerId,p.choice);save();render();return choisi;}
 if(command==='next_season'){requireThat(p.confirmed===true&&S.phase==='ended'&&!S.live,'Confirme le passage à la saison suivante après la fin des compétitions.');if(typeof recapContratsAppliquer==='function')recapContratsAppliquer();advanceSeason();return;}
 if(command==='substitute'){
  const l=S.live,A=file();requireThat(l&&!l.finished&&(A||l.paused&&!presentationPending(l)),'Remplacement indisponible : mets le match en pause.');
  const on=l.sheets[l.userSide].on,explicitSlot=Object.hasOwn(p,'slot');
  requireThat(explicitSlot||typeof p.outId==='string'&&p.outId.length>0,'Précise le poste du remplacement.');
  const slot=explicitSlot?p.slot:on.indexOf(p.outId);
  requireThat(Number.isInteger(slot)&&slot>=0&&slot<15,'Poste de remplacement invalide.');
  requireThat(!Object.hasOwn(p,'outId')||on[slot]===p.outId,'Le joueur de ce poste a changé.');
  requireThat(eligibleChanges(l,l.userSide,slot).some(x=>x.id===p.inId),'Changement non autorisé pour ces joueurs.');
  // Entrée au prochain arrêt de jeu (tout de suite à la mi-temps).
  if(A)return {fileArret:A.ajouter(l,{type:'remplacement',slot,inId:p.inId})};
  requireThat(makeSub(l,l.userSide,slot,p.inId),'Remplacement refusé.');syncMatchPresentation(l);return;
 }
 throw Error('Commande de gestion inconnue.');
};

// Commandes recruit / extend_contract. Les options internes d'une affaire de transfert conservent sa prime acceptée
// et évitent de compter une seconde fois la patience et la relation avec l'agent.
module.exports.contratSigner=function nativeContratSigner(command,p,options){
 const requireThat=(ok,message)=>{if(!ok)throw Error(message);};
 const sansTon=options?.sansTon===true;
 requireThat(p.confirmed===true,'Confirme le salaire, la durée et la prime avant cette offre.');requireThat(typeof p.playerId==='string'&&Number.isInteger(p.salary)&&p.salary>=(typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000)&&p.salary<=CONTRACT_MAX_WEEKLY_WAGE&&[1,2,3].includes(p.years)&&(p.role===undefined||['titulaire','rotation','espoir','appoint'].includes(p.role))&&(p.prime===undefined||Number.isSafeInteger(p.prime))&&(p.clause===undefined||['sans','haute','moyenne','basse'].includes(p.clause))&&(p.memoriser===undefined||p.memoriser===true),'Offre invalide.');
 const kind=command==='recruit'?'recruit':'renew',target=talkPlayer(p.playerId,kind);requireThat(target,'Joueur indisponible ou offre périmée.');
 // Calendrier du recrutement (calendrier-mutations.cjs) : joueurs sans club jusqu'au 31 décembre, deux supplémentaires en
 // janvier ; un joueur qui a signé un pré-contrat ailleurs ne se prolonge plus.
 const ferme=kind==='recruit'&&typeof calendrierRefusRecrue==='function'?calendrierRefusRecrue():'';requireThat(!ferme,ferme);
 // Vedette (club-budget.cjs) : un accord déjà trouvé avec l'agent (primeConvenue) reste honoré.
 const vedette=kind==='recruit'&&options?.primeConvenue===undefined&&typeof vedetteRefus==='function'?vedetteRefus(target):'';requireThat(!vedette,vedette);
 const envie=kind==='recruit'&&options?.primeConvenue===undefined&&typeof aiRosterLibreRefus==='function'?aiRosterLibreRefus(target,p.role):null;requireThat(!envie,envie?.raison);
 requireThat(!(kind==='renew'&&typeof jokerMedicalEst==='function'&&jokerMedicalEst(p.playerId)),'Un joker médical ne se prolonge pas.');
 requireThat(!(kind==='renew'&&typeof pretEntrantEst==='function'&&pretEntrantEst(p.playerId)),'Un joueur en prêt ne se prolonge pas : son contrat reste à son club.');
 const parti=kind==='renew'&&typeof preContratRefusProlongation==='function'?preContratRefusProlongation(p.playerId):'';requireThat(!parti,parti);
 // Offre guidée (clauses-contrat.cjs) : prime en plus et clause libératoire, actives pour ce joueur le temps de la commande
 // (salaire minimum accepté abaissé, prime payée augmentée) ; la clause est posée sur le joueur à la signature.
 const extras=typeof clausesPreparer==='function'?clausesPreparer(target,kind,p,options?.primeConvenue,options?.clauseConvenue===true):null;
 try{
 requireThat(club().cash>=contractFee(target,kind),'Trésorerie insuffisante pour la prime.');requireThat(kind!=='recruit'||professionalPlaces()>0,'Effectif complet.');
 // Contrôle de gestion (a2r.cjs) : une recrue que l'A2R n'homologue pas n'est même pas proposée.
 const a2r=kind==='recruit'&&typeof a2rRefusRecrue==='function'?a2rRefusRecrue(p.salary):'';requireThat(!a2r,a2r);
 // Budget des salaires du conseil (budget-salaires.cjs) : une augmentation à la prolongation y entre aussi.
 const salaires=kind==='renew'&&typeof budgetSalairesRefusProlongation==='function'?budgetSalairesRefusProlongation(target,p.salary):'';requireThat(!salaires,salaires);
 // Budget de transferts (budget-transferts.cjs) : la prime d'une recrue entre dans l'enveloppe ; une prolongation, jamais.
 const horsBudget=kind==='recruit'&&typeof budgetTransfertsRefus==='function'?budgetTransfertsRefus(contractFee(target,kind)):null;requireThat(!horsBudget,horsBudget);
 const avant=club().cash;
 // Rôle promis (role-contrat.cjs, idée 16) : Espoir à 21 ans et moins, Appoint refusé par un ambitieux ; le rôle règle la
  // demande de salaire pendant la négociation (+5 % par cran au-dessus du rôle attendu, −4 % par cran en dessous).
  const refusRole=p.role&&typeof roleContratRefus==='function'?roleContratRefus(target,p.role):'';requireThat(!refusRole,refusRole);
  // Salaire maximum du club (club-budget.cjs) ; un accord d'affaire déjà conclu (primeConvenue) a été vérifié à la proposition.
  const tropHaut=options?.primeConvenue===undefined&&typeof salaireMaxRefus==='function'?salaireMaxRefus(target,kind,p.salary):'';requireThat(!tropHaut,tropHaut);
  const conditions={role:p.role,clause:extras?.niveau,clauseMontant:extras?.montant,signatureImmediate:true};
  const negocier=()=>{
   if(options?.primeConvenue===undefined)return negotiateContract(p.playerId,kind,p.salary,p.years,conditions);
   // L'accord est obtenu et les contrôles sont passés. La signature reprend son salaire
   // même si le seuil de l'agent a changé, en conservant la validation de la durée.
   const seuil=reservationWage;
   reservationWage=(joueur,motif,ans)=>joueur===target&&motif===kind&&ans===p.years?p.salary:seuil(joueur,motif,ans);
   try{return negotiateContract(p.playerId,kind,p.salary,p.years,conditions);}finally{reservationWage=seuil;}
  };
  // Ton donné à l’agent et relation (ton-agent.cjs, idée 24) : patience cachée (2 à 5 propositions) pour cette journée, relation selon l’issue.
  const negocierTon=()=>!sansTon&&typeof tonAgentNegocier==='function'?tonAgentNegocier(p.playerId,kind,negocier,p.salary):negocier();
  requireThat(p.role&&typeof roleContratAvec==='function'?roleContratAvec(target,p.role,negocierTon):negocierTon(),'Offre refusée : durée, joueur ou négociation indisponible.');
 const key=talkKey(p.playerId,kind),talk=S.economy.talks[key];
 // Agent nommé (agents-joueurs.cjs) : c'est lui qui répond pour son client, prolongation comprise.
 const agentNom=typeof agentJoueurNom==='function'?agentJoueurNom(p.playerId):'';
 if(agentNom&&talk&&typeof talk.message==='string')talk.message=talk.message.replace(/^Le joueur refuse et demande/,agentNom+' refuse pour son client et demande').replace(/Le joueur met fin aux échanges/,agentNom+' coupe court : son client met fin aux échanges');
 if(talk.status==='ready')requireThat(confirmContract(key),'Signature devenue indisponible.');
 if(kind==='recruit'&&talk.status==='signed'&&typeof budgetTransfertsDepenser==='function')budgetTransfertsDepenser(talk.fee);
 if(kind==='recruit'&&talk.status==='signed'&&typeof calendrierApresRecrue==='function')calendrierApresRecrue(p.playerId);
 if(kind==='renew'&&talk.status==='signed'&&typeof calendrierApresProlongation==='function')calendrierApresProlongation(p.playerId);
 // Rôle promis au contrat (role-contrat.cjs) : champ facultatif `role` ; sans lui, le rôle est déduit de la hiérarchie
 // à la fin de la commande (observe, worker.cjs).
 if(talk.status==='signed'&&p.role&&typeof roleContratPoser==='function'){const signe=club().players.find(x=>x.id===p.playerId);if(signe)roleContratPoser(signe,p.role,false);}
 // Clause de départ (France) gardée sur la discussion pour une confirmation ultérieure (agent_confirm, club-support.cjs).
 if(extras?.depart===true&&talk&&talk.clause&&talk.clauseMontant===extras.montant)talk.clauseDepart=true;
 // Conditions de l'offre gardées dans la discussion (clé explicite `memoriser`, écran de prolongation du 07/12/2026) : un
 // rechargement en pleine négociation reprend le rôle promis. Sans la clé, rien n'est écrit (carrières rejouées à l'identique).
 if(p.memoriser===true&&talk&&talk.status==='counter')talk.offreGardee={...(p.role?{role:p.role}:{}),...(p.prime!==undefined?{prime:p.prime}:{}),...(p.clause!==undefined?{clause:p.clause}:{}),...(p.clauseMontant!==undefined?{clauseMontant:p.clauseMontant}:{})};
 if(talk.status==='signed'&&extras&&typeof clausesPoser==='function'){const signe=club().players.find(x=>x.id===p.playerId);if(signe)clausesPoser(signe,extras);}
 // Le président reprend la main si l'achat fait passer la trésorerie sous la réserve (president-reprise.cjs),
 // sauf pour un achat dans l'enveloppe de transferts fixée par le conseil.
 if(kind==='recruit'&&talk.status==='signed'&&typeof repriseApresAchat==='function'&&!(typeof budgetTransfertsExempte==='function'&&budgetTransfertsExempte()))repriseApresAchat(club(),avant);
 // La prévision de la saison (masse annuelle, marge sous le plafond) suit le contrat signé sans attendre la clôture de la semaine.
 if(talk.status==='signed'&&typeof budgetRafraichirPrevision==='function')budgetRafraichirPrevision();
 return {negotiation:{playerId:p.playerId,status:talk.status,message:talk.status==='signed'?'Contrat signé.':talk.message,fee:talk.fee,salary:talk.demandeExterne??talk.acceptedSalary,years:talk.years,...(extras?{clause:extras.niveau,clauseMontant:extras.montant}:{})}};
 }finally{if(extras)clausesFin();}
};
