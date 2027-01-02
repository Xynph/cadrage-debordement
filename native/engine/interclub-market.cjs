'use strict';
// Consensual releases between clubs. Calendrier des mutations (calendrier-mutations.cjs, décision de Léo du 19/11/2026) :
// v2 (décision de Léo du 19/11/2026) : accord conclu toute l'année, exécuté au changement de saison (« 1er juillet »),
// enchères des autres clubs seulement pendant la période des mutations, indemnité plafonnée aux salaires repris, joueur en
// fin de contrat ou engagé par un club géré refusé ; réglage « semaines » (mesure) : immédiates pendant la période des
// mutations (1er mai – 30 juin), sinon accord conclu et exécuté à l'ouverture ; v2, décision de Léo du 20/11/2026 :
// indemnité payée à l'accord, place de la saison suivante vérifiée à l'accord, accord toujours honoré à la bascule ;
// pré-contrats des joueurs en fin de contrat (projection `preContract` de chaque candidat concerné).
function factory(){
 const check=(ok,message)=>{if(!ok)throw Error('Marché entre clubs : '+message+'.');};
 const object=x=>x!==null&&typeof x==='object'&&!Array.isArray(x);
 const shape=(x,keys)=>object(x)&&Object.keys(x).length===keys.length&&Object.keys(x).every(k=>keys.includes(k));
 const integer=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
 const week=()=>S.worldMode?.week??S.franceMode?.week??S.round;
 const context=()=>({season:S.season,week:week(),club:S.club});
 // Demande unique d'une recrue (vRecrue 1, 04/12/2026) : la liste affiche la demande d'ouverture de l'agent
 // (affaires-transferts.cjs, affairesDemandeRecrue). Tous les contrôles (marge, plafond, provision, état « Ouvert »,
 // achat direct, enchère) gardent le salaire de main, actuel × 1,05 (salaireMain). Ligne sans marque vRecrue : main.
 const demandeUnique=()=>globalThis.nativeReglesRecrueJournal!==0&&typeof affairesDemandeRecrue==='function';
 const salaireMain=salaire=>Math.max(1000,Math.ceil(salaire*1.05/100)*100);
 // Local transfer safety for the canonical historical 30-player fiction.
 // aiRosterVersion is shared by fiction and reference universes; it is not a
 // roster-size provenance marker. Never alter the global AI population floor.
 function releasePolicy(s){
  const reference=['commonDatabase','worldMode','franceMode','lnrMode','rosterFoundation','identityPack'].some(k=>s[k]!==undefined);
  const fiction=!reference&&s.version===2&&s.worldVersion===1&&s.integratedManagementVersion===1&&s.clubs?.length===14&&s.clubs.every((c,i)=>c.id===i)&&
   (s.customCompetition===undefined||s.customCompetition?.version===1&&s.customCompetition?.clubs?.length===14);
  return {kind:fiction?'historical-fiction-30':'reference-or-unknown',minimum:fiction?28:37,notice:fiction?'Effectif minimum : 28 professionnels après départ (23 de feuille et cinq couvertures), deux joueurs par famille et deux piliers de chaque côté.':'Effectif minimum : 37 professionnels après départ, deux joueurs par famille et deux piliers de chaque côté.'};
 }
 // Prêts du centre et prêts de pros sortants (prets-pros.cjs) : ni achat, ni vente.
 const loans=()=>[S.v78to81,...Object.values(S.nativeAcademy?.offices||{}).map(o=>o.v78to81)].flatMap(o=>o?.loans||[]).filter(l=>l.season===S.season).concat((typeof pretsProsSortants==='function'?pretsProsSortants(S):[]));
 // Place de la saison suivante du club joué : la même pour toutes les lignes d'une passe de la liste (recrueMemoValeur).
 const placeSuivante=own=>{const f=()=>calRaisonPlaceSuivante(own).replace(/\.$/,'');return typeof recrueMemoValeur==='function'&&own===S.clubs[S.club]?recrueMemoValeur('placeSuivante',f):f();};
 // execution : revérification d'un accord au changement de saison (phase de fin de saison acceptée, engagements ignorés).
 function quote(c,p,loanIds=new Set(loans().map(l=>l.id)),budget=typeof budgetTransfertsContexte==='function'?budgetTransfertsContexte():null,execution=false){
  const own=S.clubs[S.club],weeks=wageForecastWeeks(S),sourceSalary=p.salary,contractEnd=p.contractEnd;
  // Fenêtre d'achat du promu (fenetre-promu.cjs) : le joueur arrive tout de suite, comme avant la v2 (sa saison en cours compte
  // dans l'indemnité, place d'aujourd'hui, dernière année de contrat achetable).
  const immediat=!execution&&achatImmediat();
  // v2 : indemnité plafonnée aux salaires que l'acheteur reprend (calendrier-mutations.cjs, calIndemnite).
  const brut=Math.max(20000,Math.ceil(sourceSalary*weeks*Math.max(1,contractEnd-S.season+1)/20000)*10000),fee=immediat?nativeCalendrierMutations.indemnite(brut,sourceSalary,contractEnd,S.season-1):typeof calIndemnite==='function'?calIndemnite(p,brut):brut;
  // v2 : joueur engagé par un club géré, ou en fin de contrat (il partirait libre à son arrivée) : pré-contrat seulement.
  const bascule=!execution&&typeof calBascule==='function'&&calBascule(),v2=bascule&&!immediat,engage=bascule?calIAReserve(p.id).replace(/\.$/,''):'';
  // Retraite annoncée (calendrier-mutations.cjs, décision de Léo du 20/11/2026) : plus achetable.
  const retraite=typeof calRaisonRetraite==='function'?calRaisonRetraite(p).replace(/\.$/,''):'';
  const salary=salaireMain(sourceSalary);
  let reason='';
  if(!execution&&(S.live||S.phase!=='league'))reason='Accords disponibles hors match en saison régulière';
  else if(retraite)reason=retraite;
  else if(engage)reason=engage;
  // Prêté : jamais proposé en pré-contrat, même en dernière année (on ne courtise pas son propre prêté).
  else if(loanIds.has(p.id))reason='Joueur concerné par un prêt';
  else if(v2&&contractEnd===S.season)reason='Son contrat s’achève cette saison : propose-lui un pré-contrat à partir du 1er janvier';
  else if(!integer(p.age,18,60)||!integer(contractEnd,S.season,9999))reason='Joueur majeur sous contrat requis';
  else if(saleBlocked(p))reason=saleBlocked(p);
  // Clause libératoire (clauses-contrat.cjs) : la payer oblige le vendeur à le laisser partir malgré ses gardes d'effectif.
  // Clause de départ (contrat français) : seulement en fin de saison, sinon le vendeur garde ses gardes d'effectif.
  const clauseEnVigueur=typeof clauseJoueur==='function'?clauseJoueur(p,c.id):null;
  const clause=clauseEnVigueur&&clauseEnVigueur.depart&&!nativeSystems.domain('clausesContrat').finSaison()?null:clauseEnVigueur;
  let garde='';
  if(!reason&&c.players.length<=releasePolicy(S).minimum)garde='Le vendeur conserve au moins '+releasePolicy(S).minimum+' professionnels';
  else if(!reason&&((p.fam===0&&c.players.filter(q=>q.id!==p.id&&q.pos===p.pos).length<2)||c.players.filter(q=>q.id!==p.id&&q.fam===p.fam).length<2))garde='Le vendeur doit conserver deux joueurs de cette famille de poste';
  if(!reason&&!garde&&immediat)garde=promuGarde(c,p);
  if(garde&&!clause)reason=garde;
  const releaseReason=reason;
  // v2 : place de la saison suivante (contrats qui continuent, arrivées et départs conclus), réservée dès l'accord.
  const pleine=v2&&typeof calRaisonPlaceSuivante==='function'?(reason?'':placeSuivante(own)):professionalPlaces(own,S)<=0?'Effectif acheteur complet':'';
  if(!reason&&pleine)reason=pleine;
  else if(!reason&&typeof a2rRefusRecrue==='function'&&a2rRefusRecrue(salary,true))reason=a2rRefusRecrue(salary,true);
  else if(own.cash<fee+400000)reason='Réserve de trésorerie de 400 000 € requise après indemnité';
  else if(salary>100000)reason='La demande salariale dépasse le plafond de 100 000 € par semaine';
  else if(own.cash-fee-400000<salary*Math.min(8,Math.max(0,weeks-week())))reason='Trésorerie insuffisante pour provisionner les huit prochaines semaines du nouveau salaire';
  // Budget de transferts fixé par le conseil (budget-transferts.cjs) : l'indemnité entre dans l'enveloppe.
  else if(budget&&typeof budgetTransfertsRefus==='function'&&budgetTransfertsRefus(fee,budget))reason=budgetTransfertsRefus(fee,budget);
  // v2 : l'engagement ailleurs ou la fin de contrat est la seule raison utile (pas le budget ni la trésorerie).
  if(releaseReason&&(retraite||engage||v2&&contractEnd===S.season))reason=releaseReason;
  // Vedette (club-budget.cjs) : c'est la raison utile (ni le budget ni la trésorerie n'y changeraient rien). Les clubs rivaux
  // ne sont pas concernés (releaseReason intacte).
  const vedette=!execution&&!releaseReason&&typeof vedetteRefus==='function'?vedetteRefus(p):'';if(vedette)reason=vedette.replace(/\.$/,'');
  // Calendrier des mutations (calendrier-mutations.cjs) : accord déjà conclu pour ce joueur (achat différé).
  const pending=typeof calAccordAchat==='function'?calAccordAchat(p.id):null;
  if(pending)reason='Accord conclu : il rejoindra ton club le '+nativeVenteJoueurs.dateFr(pending.date)+'.';
  // Pré-contrat déjà signé avec le club joué : c'est la seule raison utile (pas « nouvelle recrue » ni les gardes du vendeur).
  const signe=typeof calPre==='function'?calPre(p.id):null;
  if(signe&&signe.etat==='signe'&&signe.sens==='arrivee'&&signe.clubId===S.club)reason='Pré-contrat signé : il rejoindra ton club le '+nativeVenteJoueurs.dateFr(signe.arrivee)+'.';
  // Pré-contrat (joueur en fin de contrat) : seulement pour les contrats qui s'achèvent cette saison.
  const pre=contractEnd===S.season&&typeof calPreContratDevis==='function'?calPreContratDevis(c,p,budget):null;
  // Forme récente (5 dernières notes, adversaire et score : match-notes.cjs), cases colorées de l'écran « Entre clubs ».
  // Forme compacte (des milliers de profils) : [note × 10, semaine, id de l'adversaire, points pour, points contre] par
  // match, le plus ancien d'abord ; l'interface retrouve le nom de l'adversaire. Rien sans match noté.
  const forme=typeof CDMatchNotes!=='undefined'&&CDMatchNotes&&typeof CDMatchNotes.formeJoueur==='function'?CDMatchNotes.formeJoueur(p.id):null;
  const fm=forme?forme.matchs.map(o=>o.adversaireId==null?[Math.round(o.note*10)]:[Math.round(o.note*10),o.semaine,o.adversaireId,o.scorePour,o.scoreContre]):null;
  // Niveau calculé (niveau-calcule.cjs) pour la lettre « Niv. » du staff, sans charger la fiche du club vendeur : option
  // « Précises » seulement (qualités visibles, comme la fiche du club) ; « En fourchette » : rien (accord de Léo via le directeur, 30/11).
  const NCq=typeof CDNiveauCalcule!=='undefined'?CDNiveauCalcule:null;let niv=null;
  if(NCq&&!execution&&S.qualitesJoueurs?.mode!=='fourchette'){try{const q=typeof recrueNiveauJoueur==='function'?recrueNiveauJoueur(p):NCq.niveauJoueur(p);if(q&&Number.isFinite(q.niveau))niv=Math.round(q.niveau*10)/10;}catch(e){niv=null;}}
  // Chiffre affiché : la demande d'ouverture (hors exécution d'un accord) ; au-delà de la marge, avertissement en infobulle.
  // C'est le salaire auquel l'agent ouvre la négociation (nego-donnant.cjs, negoDemandeRecrue), comme pour un joueur libre.
  const ouverture=!execution&&demandeUnique()&&typeof negoDemandeRecrue==='function'?negoDemandeRecrue(p,c.id):null;
  const affiche=!execution&&demandeUnique()?Math.max(1000,Number.isFinite(ouverture)?ouverture:affairesDemandeRecrue(p,c.id)):salary;
  const salaryWarning=affiche>salary&&!reason&&typeof a2rRefusRecrue==='function'?a2rRefusRecrue(affiche,true):'';
  return {id:p.id,name:p.name,clubId:c.id,club:c.name,pos:p.pos,family:p.fam,age:p.age,contractEnd,sourceSalary,fee,salary:affiche,available:!reason,reason,releaseReason,...(vedette?{vedette:true}:{}),...(salaryWarning?{salaryWarning}:{}),
   ...(clause?{clause:clause.montant}:{}),...(garde&&clause?{clauseRequise:true,garde}:{}),
   ...(pending?{pending:{date:pending.date,dateLabel:nativeVenteJoueurs.dateFr(pending.date),fee:pending.fee}}:{}),...(pre?{preContract:pre}:{}),...(fm?{forme:fm}:{}),...(niv!=null?{niveauCalcule:{niveau:niv}}:{})};
 }
 // Période des mutations (vente-joueurs.json, fenetres) : hors période, un accord est conclu et exécuté à l'ouverture.
 const mutations=()=>typeof calInterclub==='function'?calInterclub():{ouverte:true,reouverture:null,raison:'',note:''};
 // Accord différé ? v2 : toujours (changement de saison) ; avant : hors période des mutations (exécuté à l'ouverture).
 // Montée : achats immédiats pendant la fenêtre du club du manager promu.
 const achatImmediat=()=>typeof promuFenetre==='function'&&!!promuFenetre();
 const differe=()=>{if(achatImmediat())return null;const b=typeof calFenetreAccords==='function'?calFenetreAccords():null;if(b)return b;const f=mutations();return !f.ouverte&&f.reouverture?f:null;};
 function project(){
  const available=typeof S!=='undefined'&&!!S?.economy&&!!S.clubs?.[S.club];
  const base={available,releasePolicy:available?releasePolicy(S):null,context:available?context():null,candidates:[],notice:'Accord de libération anticipée. Indemnité intégralement versée au club vendeur ; salaire proposé +5 % (minimum 1 000 €/semaine), échéance conservée. La profondeur de libération dépend de l’univers et reste affichée ; deux joueurs de la famille et deux piliers de chaque côté sont conservés. Réserve de 400 000 € et provision des huit prochaines semaines du nouveau salaire ; aucune inscription réglementaire automatique.'};
  if(!available)return base;
  base.notice+=' '+base.releasePolicy.notice;
  // Joueurs suivis depuis le marché entre clubs (commande interclub_follow) : identifiants, dans l'ordre du suivi.
  base.followed=Array.isArray(S.interclubSuivis)?S.interclubSuivis.slice():[];
  const f=mutations();
  base.window={open:f.ouverte,reopens:f.reouverture,reopensLabel:f.reouverture?nativeVenteJoueurs.dateFr(f.reouverture):'',reason:f.raison,note:f.note};
  const promu=typeof promuVue==='function'?promuVue():null;if(promu)base.window={open:true,reopens:null,reopensLabel:'',reason:'',note:promu.note,promoted:promu};
  const activeLoans=new Map(loans().map(l=>[l.id,l])),budget=typeof budgetTransfertsContexte==='function'?budgetTransfertsContexte():null;
  // Une seule mémoire des demandes par passe (club-budget.cjs, recrueMemoAvec).
  const lire=fn=>typeof recrueMemoAvec==='function'?recrueMemoAvec(fn):fn();
  // Lignes gardées club par club d'une journée à l'autre (state-versions.cjs, parClub) : un blessé ailleurs ne refait que son club.
  const parClub=typeof nativeStateVersions!=='undefined'?(c,i,fn)=>nativeStateVersions.parClub('interclub',i,fn):(c,i,fn)=>fn();
  base.candidates=lire(()=>S.clubs.flatMap((c,i)=>c.id===S.club?[]:parClub(c,i,()=>c.players.map(p=>{
   const candidate=quote(c,p,activeLoans,budget),loan=activeLoans.get(p.id);
   if(loan?.to===c.id)candidate.loanFromClubId=loan.from;
   return candidate;
  })))).sort((a,b)=>a.clubId-b.clubId||a.contractEnd-b.contractEnd||a.name.localeCompare(b.name));
  return base;
 }
 // Quota de championnat (JIFF, EQP) : un club dont la moyenne est menacée enchérit davantage pour un joueur qui compte
 // (jiff.cjs) ; effet modéré : un cran de besoin de plus, donc +4 % d'indemnité et +2,5 % de salaire proposés.
 const quotaNeed=(c,p)=>typeof CDJiff!=='undefined'&&CDJiff&&typeof CDJiff.recruitBonus==='function'&&CDJiff.recruitBonus(S,c.id,p)>0?1:0;
 function publicNeed(c,p){
  const eligible=c.players.filter(q=>p.fam===0?q.pos===p.pos:q.fam===p.fam);
  const durable=eligible.filter(q=>q.contractEnd>S.season&&!q.injury&&(q.condition??100)>=70).length;
  const desired=[2,3].includes(p.fam)?5:p.fam===6?4:3;
  return Math.max(0,desired-durable);
 }
 // v2 : place (et masse des clubs gérés) de la saison suivante, arrivées et départs conclus compris (calIASuivante).
 function affordable(c,fee,salary,ai=false){
  if(typeof calBascule==='function'&&calBascule()&&typeof calIASuivante==='function'&&!(c.id===S.club&&achatImmediat())){
   const s=calIASuivante(c);
   return s.places>0&&c.cash-fee-400000>=salary*Math.min(8,Math.max(0,wageForecastWeeks(S)-week()))&&(!ai||calIAPeutAcheter(c,salary,s));
  }
  return professionalPlaces(c,S)>0&&c.cash-fee-400000>=salary*Math.min(8,Math.max(0,wageForecastWeeks(S)-week()))&&(!ai||c.players.reduce((n,p)=>n+p.salary,0)+salary<=aiRosterWageLimit(c));
 }
 function negotiate(p){
  check(typeof S!=='undefined'&&S?.economy&&!S.live&&S.phase==='league','négociation indisponible');
  check(shape(p,['playerId','sellerId','fee','salary','sourceSalary','contractEnd','context'])&&typeof p.playerId==='string'&&p.playerId.length>0&&p.playerId.length<=120&&integer(p.sellerId,0,S.clubs.length-1)&&p.sellerId!==S.club&&integer(p.fee,0,1000000000)&&integer(p.salary,1000,100000)&&integer(p.sourceSalary,0,100000)&&integer(p.contractEnd,S.season,9999),'proposition invalide');
  const now=context();check(shape(p.context,['season','week','club'])&&Object.keys(now).every(k=>p.context[k]===now[k]),'contexte périmé');
  const seller=S.clubs[p.sellerId],player=seller.players.find(q=>q.id===p.playerId);
  check(player&&player.salary===p.sourceSalary&&player.contractEnd===p.contractEnd,'joueur ou contrat source modifié');
  const q=quote(seller,player);check(!q.releaseReason,q.releaseReason);
  // Prix d'ouverture (offre guidée) : le vendeur accepte un peu sous sa demande et contre-propose ce minimum ; une clause
  // libératoire payée l'oblige à accepter ; s'il ne voulait pas vendre (garde d'effectif), seule la clause le fait céder.
  const clausePayee=Number.isSafeInteger(q.clause)&&p.fee>=q.clause;
  const plancher=q.clauseRequise?q.clause:typeof clauseVendeurMinimum==='function'?clauseVendeurMinimum(player,q.fee):q.fee;
  const sellerResponse=clausePayee?{accepted:true,counter:q.clause,clause:true,reason:'Clause libératoire payée : le vendeur ne peut pas refuser.'}:
   {accepted:p.fee>=plancher,counter:plancher,reason:p.fee>=plancher?'Le vendeur accepte cette indemnité.':q.clauseRequise?q.garde+' : seule sa clause libératoire ('+money(q.clause)+') le libère.':'Le vendeur demande au moins '+money(plancher)+'.'};
  // Vedette : le joueur dit non à notre club, quel que soit le salaire ; les enchères des autres clubs sont inchangées.
  const vedette=typeof vedetteRefus==='function'?vedetteRefus(player):'';
  const qs=salaireMain(player.salary),playerResponse={accepted:!vedette&&p.salary>=qs,counter:qs,reason:vedette||(p.salary>=qs?'Le joueur accepte ce salaire.':'Le joueur demande au moins '+money(qs)+' par semaine.')};
  const a2r=(typeof salaireMaxRefus==='function'?salaireMaxRefus(player,'recruit',p.salary):'')||(typeof a2rRefusRecrue==='function'?a2rRefusRecrue(p.salary,true):''),horsBudget=typeof budgetTransfertsRefus==='function'?budgetTransfertsRefus(p.fee):null,offers=[],humanReady=!a2r&&!horsBudget&&sellerResponse.accepted&&playerResponse.accepted&&affordable(S.clubs[S.club],p.fee,p.salary);
  if(humanReady)offers.push({clubId:S.club,club:S.clubs[S.club].name,fee:p.fee,salary:p.salary,need:publicNeed(S.clubs[S.club],player),human:true});
  // Hors période des mutations, les autres clubs n'enchérissent pas (ils respectent le même calendrier) : seul l'accord
  // différé du manager est possible.
  const f=mutations(),d=differe();
  // Vendeur qui ne veut pas vendre (garde d'effectif) : seul le manager peut payer la clause ; les clubs gérés n'enchérissent pas.
  for(const c of f.ouverte&&!q.clauseRequise?S.clubs:[]){
   if(c.id===S.club||c.id===seller.id)continue;
   const base=publicNeed(c,player);if(base<=0)continue;
   const need=base+quotaNeed(c,player);
   const fee=Math.ceil(q.fee*(1+Math.min(5,need)*.04)/1000)*1000,salary=Math.min(100000,Math.ceil(qs*(1+Math.min(5,need)*.025)/100)*100);
   if(salary<qs||!affordable(c,fee,salary,true))continue;
   offers.push({clubId:c.id,club:c.name,fee,salary,need,human:false});
  }
  offers.sort((a,b)=>b.salary-a.salary||b.fee-a.fee||b.need-a.need||a.clubId-b.clubId);
  return {playerId:player.id,sellerId:seller.id,context:now,seller:sellerResponse,player:playerResponse,humanReady,humanReason:humanReady?'Offre recevable.':a2r?a2r:horsBudget?horsBudget:qs>100000?'La demande du joueur dépasse le plafond salarial de 100 000 € ; aucun accord possible.':!affordable(S.clubs[S.club],p.fee,p.salary)?'Effectif ou provision financière insuffisants.':'Indemnité ou salaire refusé.',offers,winner:offers[0]||null,
   deferred:d?{date:d.reouverture,dateLabel:nativeVenteJoueurs.dateFr(d.reouverture),note:d.raison}:null,
   notice:achatImmediat()?promuVue().note+' Aucune transaction avant confirmation.':d?.bascule?d.raison+(f.ouverte?' Les autres clubs enchérissent aussi pendant la période des mutations.':' Les autres clubs n’enchérissent qu’en période des mutations.')+' Aucune transaction avant confirmation.':f.ouverte?'Les offres sont examinées à la clôture selon le salaire, l’indemnité et les besoins du club. Aucune transaction avant confirmation.':f.raison+' Les autres clubs n’enchérissent qu’en période des mutations. Aucune transaction avant confirmation.'};
 }
 // Accord d'achat conclu hors période (vente-joueurs.cjs, liste des accords) : l'indemnité est engagée sur le budget de
 // transferts tout de suite, l'argent et l'arrivée attendent l'ouverture.
 // v2 (bascule, décision de Léo du 20/11/2026) : l'indemnité est payée tout de suite (paye) ; seul le joueur attend le 1er juillet.
 function differer(seller,player,fee,salary,f,annees){
  const paye=!!f.bascule,buyer=S.clubs[S.club],avant=buyer.cash;
  // annees (affaires-transferts.cjs) : durée négociée, appliquée à l'arrivée (fin absolue : la 1re saison est la suivante si bascule).
  const fin=Number.isInteger(annees)?(f.bascule?S.season+annees:S.season+annees-1):null;
  const a=venteNouvelAccord({sens:'achat',playerId:player.id,joueur:player.name,seller:seller.id,vendeur:seller.name,fee,salary,date:f.reouverture,saison:S.season,...(paye?{paye:true}:{}),...(fin!==null?{fin}:{})});
  if(typeof budgetTransfertsDepenser==='function')budgetTransfertsDepenser(fee);
  if(paye){
   seller.cash+=fee;ledgerEntry('Indemnité de transfert : '+player.name+' (arrivée le '+(typeof calJourMois==='function'?calJourMois(a.date):nativeVenteJoueurs.dateFr(a.date))+')',-fee);
   if(typeof calProlongerCarriere==='function')calProlongerCarriere(player,Math.max(player.contractEnd,fin||0));
   if(typeof repriseApresAchat==='function'&&!(typeof budgetTransfertsExempte==='function'&&budgetTransfertsExempte()))repriseApresAchat(buyer,avant);
  }
  const texte='Accord conclu avec '+seller.name+' : '+player.name+' rejoindra '+S.clubs[S.club].name+' le '+nativeVenteJoueurs.dateFr(a.date)+' pour '+money(fee)+(paye?', indemnité réglée dès maintenant.':'.');
  transferEvent(texte);if(f.bascule&&typeof calMercato==='function')calMercato('accord',texte,fee);
  return {interclubTransfer:{playerId:player.id,sellerId:seller.id,buyerId:S.club,fee,salary,contractEnd:player.contractEnd,humanWon:true,deferred:true,date:a.date,dateLabel:nativeVenteJoueurs.dateFr(a.date),competingClubs:1}};
 }
 // Exécution d'un accord d'achat à l'ouverture (appelée par vente-joueurs.cjs) : revérifié comme un accord immédiat,
 // sinon il tombe avec la raison (l'indemnité engagée revient au budget de transferts de la même saison).
 // Accord payé à la conclusion (paye) : honoré sans revérifier la place ni les moyens ; un accord conclu par l'ancien club du manager
 // passe aussi (transfert entre ces deux clubs, sans effet sur la caisse du club joué). Seul cas de chute : le joueur n'est
 // plus au vendeur ; l'indemnité est alors rendue (caisses, ligne de caisse, budget de transferts).
 function executerPaye(a){
  const seller=S.clubs[a.seller],buyer=S.clubs[a.clubId],player=seller&&buyer?seller.players.find(x=>x.id===a.playerId):null,joue=a.clubId===S.club;
  const st=S.venteJoueurs;st.seq++;
  const raison=player?'':'Le joueur ne fait plus partie de l’effectif de '+(seller?.name||a.vendeur)+'.';
  st.evenements.push({id:'vente-'+st.seq,date:typeof jourEcrit==='function'?jourEcrit()||'':typeof venteJour==='function'?venteJour()||'':'',type:raison?'achat_annule':'achat_execute',raison,joueur:a.joueur,acheteur:a.vendeur,montant:a.fee,playerId:a.playerId,buyerId:a.seller});
  st.evenements=st.evenements.slice(-20);
  if(raison){
   if(seller)seller.cash-=a.fee;
   if(joue){
    ledgerEntry('Indemnité rendue : '+a.joueur,a.fee);
    const e=S.budgetTransferts;if(e&&e.saison===a.saison&&e.clubId===S.club){if(typeof budgetTransfertsBascule!=='undefined'&&budgetTransfertsBascule)budgetTransfertsRendre(e,a.fee);else e.depense=Math.max(0,Math.round(e.depense-a.fee));}
    transferEvent('L’accord avec '+(seller?.name||a.vendeur)+' pour '+a.joueur+' tombe : '+raison.replace(/\.$/,'')+'. L’indemnité de '+money(a.fee)+' est rendue.');
   }else if(buyer)buyer.cash+=a.fee;
   return false;
  }
  seller.players=seller.players.filter(x=>x.id!==player.id);buyer.players.push(player);
  if(seller.id===S.club){S.lineup=S.lineup.map(x=>x===player.id?null:x);S.reserves=S.reserves.map(x=>x===player.id?null:x);}
  player.formerClub=seller.name;player.salary=nativeCalendrierMutations.plafonnerSalaire(a.salary,CONTRACT_MAX_WEEKLY_WAGE);player.joinedSeason=S.season+1;player.joinedRound=0;if(Number.isInteger(a.fin))player.contractEnd=a.fin;
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);
  S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(typeof aiRosterEvent==='function'){aiRosterEvent(seller.id,'sell',player,a.fee);if(!joue)aiRosterEvent(buyer.id,'recruit',player,a.fee);}
  transferEvent(player.name+' rejoint '+buyer.name+' depuis '+seller.name+' : transfert de '+money(a.fee)+' effectif au changement de saison.');
  return true;
 }
 function executerAchat(a){
  if(a.paye)return executerPaye(a);
  const seller=S.clubs[a.seller],buyer=S.clubs[S.club],player=seller?.players.find(x=>x.id===a.playerId);
  let raison='';
  if(!player)raison='Le joueur ne fait plus partie de l’effectif de '+(seller?.name||a.vendeur)+'.';
  else{const q=quote(seller,player,new Set(loans().map(l=>l.id)),null,!!a.bascule);
   // Au changement de saison, les contrats qui s'achèvent libèrent leur place.
   const places=professionalPlaces(buyer,S)+(a.bascule?buyer.players.filter(x=>x.contractEnd!=null&&x.contractEnd<=S.season).length:0);
   if(q.releaseReason)raison=q.releaseReason+'.';
   else if(places<=0)raison='Ton effectif professionnel est complet.';
   else if(buyer.cash-a.fee<400000)raison='La réserve de trésorerie de 400 000 € ne serait plus respectée après l’indemnité.';}
  const st=S.venteJoueurs;st.seq++;
  const ev={id:'vente-'+st.seq,date:typeof jourEcrit==='function'?jourEcrit()||'':typeof venteJour==='function'?venteJour()||'':'',type:raison?'achat_annule':'achat_execute',raison,joueur:a.joueur,acheteur:a.vendeur,montant:a.fee,playerId:a.playerId,buyerId:a.seller};
  st.evenements.push(ev);st.evenements=st.evenements.slice(-20);
  if(raison){
   // Indemnité engagée rendue : à la saison de l'accord, ou à la saison qui commence si l'accord tombe à la bascule.
   const e=S.budgetTransferts;if(e&&e.saison===a.saison&&e.clubId===S.club){if(typeof budgetTransfertsBascule!=='undefined'&&budgetTransfertsBascule)budgetTransfertsRendre(e,a.fee);else e.depense=Math.max(0,Math.round(e.depense-a.fee));}
   transferEvent('L’accord avec '+(seller?.name||a.vendeur)+' pour '+a.joueur+' tombe : '+raison.replace(/\.$/,'')+'.');return false;
  }
  seller.players=seller.players.filter(x=>x.id!==player.id);buyer.players.push(player);seller.cash+=a.fee;
  ledgerEntry('Libération anticipée : '+player.name,-a.fee);
  player.salary=nativeCalendrierMutations.plafonnerSalaire(a.salary,CONTRACT_MAX_WEEKLY_WAGE);player.joinedSeason=a.bascule?S.season+1:S.season;player.joinedRound=a.bascule?0:S.round;if(Number.isInteger(a.fin))player.contractEnd=a.fin;
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);
  S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(typeof aiRosterEvent==='function')aiRosterEvent(seller.id,'sell',player,a.fee);
  transferEvent(player.name+' rejoint '+buyer.name+' depuis '+seller.name+' : accord de '+money(a.fee)+(a.bascule?' effectif au changement de saison.':' exécuté à l’ouverture des mutations.'));
  return true;
 }
 function auction(p){
  check(shape(p,['playerId','sellerId','fee','salary','sourceSalary','contractEnd','context','expectedWinner','expectedFee','expectedSalary','confirmed'])&&p.confirmed===true&&integer(p.expectedWinner,0,S.clubs.length-1)&&integer(p.expectedFee,10000,1000000000)&&integer(p.expectedSalary,1000,100000),'clôture invalide');
  const {expectedWinner,expectedFee,expectedSalary,confirmed,...offer}=p,result=negotiate(offer),win=result.winner;
  check(win&&win.clubId===expectedWinner&&win.fee===expectedFee&&win.salary===expectedSalary,'devis concurrent devenu périmé ; vérifie à nouveau');
  const seller=S.clubs[p.sellerId],buyer=S.clubs[win.clubId],player=seller.players.find(q=>q.id===p.playerId);
  check(!(typeof calAccordAchat==='function'&&calAccordAchat(player.id)),'accord déjà conclu pour ce joueur');
  const d=differe();
  if(d&&win.clubId===S.club)return differer(seller,player,win.fee,win.salary,d);
  // v2 : un club géré qui l'emporte conclut lui aussi un accord, exécuté au changement de saison.
  if(d&&d.bascule){calIANouvelAccord(buyer,seller,player,win.fee,win.salary,Math.max(1,player.contractEnd-S.season));return {interclubTransfer:{playerId:player.id,sellerId:seller.id,buyerId:buyer.id,fee:win.fee,salary:win.salary,contractEnd:player.contractEnd,competingClubs:result.offers.length,humanWon:false,deferred:true,date:d.reouverture,dateLabel:nativeVenteJoueurs.dateFr(d.reouverture)}};}
  seller.players=seller.players.filter(q=>q.id!==player.id);buyer.players.push(player);seller.cash+=win.fee;
  const avant=buyer.cash;
  if(buyer.id===S.club){ledgerEntry('Libération anticipée négociée : '+player.name,-win.fee);if(typeof budgetTransfertsDepenser==='function')budgetTransfertsDepenser(win.fee);}else buyer.cash-=win.fee;
  player.salary=win.salary;player.joinedSeason=S.season;player.joinedRound=S.round;
  if(buyer.id===S.club&&typeof promuApresAchat==='function')promuApresAchat(seller,player);
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(buyer.id===S.club&&typeof repriseApresAchat==='function'&&!(typeof budgetTransfertsExempte==='function'&&budgetTransfertsExempte()))repriseApresAchat(buyer,avant);
  transferEvent(player.name+' rejoint '+buyer.name+' après concurrence entre '+result.offers.length+' club(s), pour '+money(win.fee)+'.');
  return {interclubTransfer:{playerId:player.id,sellerId:seller.id,buyerId:buyer.id,fee:win.fee,salary:win.salary,contractEnd:player.contractEnd,competingClubs:result.offers.length,humanWon:buyer.id===S.club}};
 }
 // Suivre un joueur sous contrat ailleurs (écran « Marché entre clubs », 08/12/2026) : simple liste de lecture
 // (S.interclubSuivis, créée au premier suivi), sans effet sur le marché ni sur la liste des agents libres suivis
 // (watchPlayer en ferait un agent libre). Une carrière sans cette commande ne change pas.
 const MAX_SUIVIS=60;
 function suivre(p){
  check(typeof S!=='undefined'&&S?.clubs?.[S.club],'aucune carrière');
  check(object(p)&&Object.keys(p).length===2&&typeof p.playerId==='string'&&p.playerId.length>0&&p.playerId.length<=120&&typeof p.follow==='boolean','suivi invalide');
  const avant=Array.isArray(S.interclubSuivis)?S.interclubSuivis:[];
  if(p.follow){
   check(S.clubs.some(c=>c.id!==S.club&&c.players.some(q=>q.id===p.playerId)),'joueur introuvable dans un autre club');
   check(avant.includes(p.playerId)||avant.length<MAX_SUIVIS,MAX_SUIVIS+' joueurs suivis au plus');
  }
  const liste=avant.filter(id=>id!==p.playerId);if(p.follow)liste.push(p.playerId);
  S.interclubSuivis=liste;
  return {interclubFollow:{playerId:p.playerId,followed:p.follow}};
 }
 function valider(s){
  if(!s||s.interclubSuivis===undefined)return true;
  const l=s.interclubSuivis;
  check(Array.isArray(l)&&l.length<=MAX_SUIVIS&&new Set(l).size===l.length&&l.every(id=>typeof id==='string'&&id.length>0&&id.length<=120),'joueurs suivis invalides');
  return true;
 }
 function execute(command,p){
  if(command==='interclub_follow')return suivre(p);
  if(command==='interclub_negotiate')return {interclubNegotiation:negotiate(p)};
  if(command==='interclub_auction')return auction(p);
  check(command==='interclub_transfer','commande inconnue');check(typeof S!=='undefined'&&S?.economy&&!S.live&&S.phase==='league','accord indisponible');
  check(shape(p,['playerId','sellerId','fee','salary','sourceSalary','contractEnd','context','confirmed'])&&typeof p.playerId==='string'&&p.playerId.length<=120&&integer(p.sellerId,0,S.clubs.length-1)&&p.sellerId!==S.club&&integer(p.fee,10000,1000000000)&&integer(p.salary,1000,100000)&&integer(p.sourceSalary,0,100000)&&integer(p.contractEnd,S.season,9999)&&p.confirmed===true,'proposition invalide ou non confirmée');
  const now=context();check(shape(p.context,['season','week','club'])&&Object.keys(now).every(k=>p.context[k]===now[k]),'contexte périmé');
  const seller=S.clubs[p.sellerId],buyer=S.clubs[S.club],player=seller.players.find(q=>q.id===p.playerId);
  check(player&&!buyer.players.some(q=>q.id===p.playerId),'joueur indisponible');
  const q=quote(seller,player);check(q.available,q.reason);check(player.salary===p.sourceSalary&&player.contractEnd===p.contractEnd,'contrat source modifié');
  check(p.fee>=(q.clauseRequise?q.clause:typeof clauseVendeurMinimum==='function'?Math.min(q.fee,clauseVendeurMinimum(player,q.fee)):q.fee)||Number.isSafeInteger(q.clause)&&p.fee>=q.clause,'le vendeur refuse cette indemnité');check(p.salary>=salaireMain(player.salary),'le joueur refuse ce salaire');
  const tropHaut=typeof salaireMaxRefus==='function'?salaireMaxRefus(player,'recruit',p.salary):'';if(tropHaut)throw Error(tropHaut);
  // Salaire proposé au-dessus de la demande : lui aussi dans le budget des salaires de sa saison (marque salairesSaison).
  const horsSalaires=typeof budgetSalairesNeufs==='function'&&budgetSalairesNeufs()?a2rRefusRecrue(p.salary,true):'';if(horsSalaires)throw Error(horsSalaires);
  check(buyer.cash-p.fee>=400000,'réserve financière insuffisante');
  const horsBudget=typeof budgetTransfertsRefus==='function'?budgetTransfertsRefus(p.fee):null;if(horsBudget)throw Error(horsBudget);check(buyer.cash-p.fee-400000>=p.salary*Math.min(8,Math.max(0,wageForecastWeeks(S)-week())),'provision salariale insuffisante');
  // Accord différé (calendrier-mutations.cjs) : v2 toujours (changement de saison), sinon hors période des mutations.
  const d=differe();if(d)return differer(seller,player,p.fee,p.salary,d);
  // All checks precede writes. The worker owns disk commit and rollback.
  seller.players=seller.players.filter(x=>x.id!==player.id);buyer.players.push(player);seller.cash+=p.fee;
  const avant=buyer.cash;ledgerEntry('Libération anticipée : '+player.name,-p.fee);if(typeof budgetTransfertsDepenser==='function')budgetTransfertsDepenser(p.fee);
  player.salary=p.salary;player.joinedSeason=S.season;player.joinedRound=S.round;
  if(typeof promuApresAchat==='function')promuApresAchat(seller,player);
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);
  S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(typeof repriseApresAchat==='function'&&!(typeof budgetTransfertsExempte==='function'&&budgetTransfertsExempte()))repriseApresAchat(buyer,avant);
  transferEvent(player.name+' rejoint '+buyer.name+' depuis '+seller.name+' : accord de '+money(p.fee)+', fin de contrat '+(typeof libelleSaison==='function'?libelleSaison:String)(player.contractEnd)+'.');
  return {interclubTransfer:{playerId:player.id,sellerId:seller.id,buyerId:buyer.id,fee:p.fee,salary:player.salary,contractEnd:player.contractEnd}};
 }
 // Affaires de transfert (affaires-transferts.cjs) : lecture du vendeur (demande publique, minimum caché, clause), rien d'écrit.
 function devisVendeur(playerId,sellerId){
  check(typeof S!=='undefined'&&S?.economy&&!S.live&&S.phase==='league','négociation indisponible');
  check(integer(sellerId,0,S.clubs.length-1)&&sellerId!==S.club,'vendeur invalide');
  const seller=S.clubs[sellerId],player=seller.players.find(q=>q.id===playerId);check(player,'joueur introuvable chez ce vendeur');
  // Prêt de pro en cours (prets-pros.cjs) : ni rachat de son propre joueur, ni achat chez le club d'accueil.
  check(!(typeof pretsProsSortants==='function'&&pretsProsSortants(S).some(l=>l.id===playerId)),'joueur concerné par un prêt');
  const q=quote(seller,player),plancher=q.clauseRequise?q.clause:typeof clauseVendeurMinimum==='function'?clauseVendeurMinimum(player,q.fee):q.fee;
  return {player,seller,fee:q.fee,plancher,clause:Number.isSafeInteger(q.clause)?q.clause:null,clauseRequise:!!q.clauseRequise,releaseReason:q.releaseReason,reason:q.reason,salary:salaireMain(player.salary),sourceSalary:q.sourceSalary,contractEnd:q.contractEnd};
 }
 // Période : accord immédiat ou différé (1er mai, 1er juillet) ; ouverte = les autres clubs enchérissent aussi.
 function periode(){
  const f=mutations(),d=differe();
  return {immediate:!d,date:d?d.reouverture:null,bascule:!!d?.bascule,ouverte:!!f.ouverte,reopens:f.reouverture||null,note:d?d.raison||'':f.raison||'',...(achatImmediat()?{jusqu:promuFenetre().fin}:{})};
 }
 // Clubs rivaux qui enchériraient pour ce joueur (négociation pure) : noms seulement.
 function rivaux(dv){return rivauxDetail(dv).map(o=>({clubId:o.clubId,club:o.club}));}
 // Détail des rivaux (concurrence dans l'affaire, affaires-transferts.cjs) : besoin, indemnité et salaire qu'ils proposeraient.
 // Lecture interne au moteur : jamais renvoyé à l'écran.
 function rivauxDetail(dv){
  const r=negotiate({playerId:dv.player.id,sellerId:dv.seller.id,fee:dv.fee,salary:Math.max(1000,Math.min(100000,dv.salary)),sourceSalary:dv.sourceSalary,contractEnd:dv.contractEnd,context:context()});
  return r.offers.filter(o=>!o.human).map(o=>({clubId:o.clubId,club:o.club,need:o.need,fee:o.fee,salary:o.salary}));
 }
 // Un club rival l'emporte dans une affaire du manager : même exécution que l'ancienne clôture d'enchère (auction) pour un
 // club géré gagnant (accord IA à la bascule, sinon transfert immédiat). Rien n'est écrit si le transfert est impossible.
 function rivalPrend(p){
  const seller=S.clubs[p.sellerId],buyer=S.clubs[p.buyerId],player=seller?.players.find(q=>q.id===p.playerId);
  check(player&&buyer&&buyer.id!==S.club&&buyer.id!==seller.id&&integer(p.fee,0,1000000000)&&integer(p.salary,1000,100000),'transfert du rival impossible');
  check(!(typeof calAccordAchat==='function'&&calAccordAchat(player.id))&&!(typeof calIAReserve==='function'&&calIAReserve(player.id)),'joueur déjà engagé');
  const d=differe();
  if(d&&d.bascule){calIANouvelAccord(buyer,seller,player,p.fee,p.salary,Math.max(1,player.contractEnd-S.season));return {deferred:true,buyerId:buyer.id};}
  seller.players=seller.players.filter(q=>q.id!==player.id);buyer.players.push(player);seller.cash+=p.fee;buyer.cash-=p.fee;
  player.salary=p.salary;player.joinedSeason=S.season;player.joinedRound=S.round;
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(typeof aiRosterEvent==='function'){aiRosterEvent(seller.id,'sell',player,p.fee);aiRosterEvent(buyer.id,'recruit',player,p.fee);}
  transferEvent(player.name+' rejoint '+buyer.name+' depuis '+seller.name+' après concurrence, pour '+money(p.fee)+'.');
  return {deferred:false,buyerId:buyer.id};
 }
 // Achat confié au directeur sportif (fenetre-promu.cjs) : prix demandé par le vendeur, salaire et durée demandés par l'agent ;
 // null si l'achat n'est pas possible ou sort du budget. Lecture seule, `conclure` revérifie tout.
 function devisDelegue(c,p){
  const q=quote(c,p),max=typeof careerContractYears==='function'?careerContractYears(p):3;
  if(!q.available||q.clauseRequise||q.salaryWarning||max<1)return null;
  const voulues=nativeAffairesReglages.agent.saisonsDemandees.find(x=>p.age<=x.ageMax).saisons;
  return {fee:q.fee,salary:q.salary,years:Math.max(1,Math.min(3,max,voulues))};
 }
 // Conclusion d'un achat négocié (affaire signée) : indemnité acceptée par le vendeur, salaire et durée négociés avec l'agent ;
 // mêmes gardes d'argent, de budget et de place que l'accord direct, même exécution (immédiate ou différée à la période).
 function conclure(p){
  check(typeof S!=='undefined'&&S?.economy&&!S.live&&S.phase==='league','accord indisponible');
  check(shape(p,['playerId','sellerId','fee','salary','years'])&&integer(p.fee,10000,1000000000)&&integer(p.salary,1000,100000)&&integer(p.years,1,3),'accord invalide');
  const dv=devisVendeur(p.playerId,p.sellerId),seller=dv.seller,player=dv.player,buyer=S.clubs[S.club];
  check(!buyer.players.some(q=>q.id===player.id),'joueur indisponible');check(!dv.releaseReason,dv.releaseReason);
  check(!(typeof calAccordAchat==='function'&&calAccordAchat(player.id)),'accord déjà conclu pour ce joueur');
  check(p.fee>=dv.plancher||dv.clause!==null&&p.fee>=dv.clause,'le vendeur refuse cette indemnité');
  const a2r=typeof a2rRefusRecrue==='function'?a2rRefusRecrue(p.salary,true):'';check(!a2r,a2r);
  const horsBudget=typeof budgetTransfertsRefus==='function'?budgetTransfertsRefus(p.fee):null;check(!horsBudget,horsBudget);
  check(buyer.cash-p.fee>=400000,'réserve financière insuffisante');
  check(affordable(buyer,p.fee,p.salary),'effectif ou provision financière insuffisants');
  const d=differe();if(d)return differer(seller,player,p.fee,p.salary,d,p.years);
  seller.players=seller.players.filter(x=>x.id!==player.id);buyer.players.push(player);seller.cash+=p.fee;
  const avant=buyer.cash;ledgerEntry('Libération anticipée : '+player.name,-p.fee);if(typeof budgetTransfertsDepenser==='function')budgetTransfertsDepenser(p.fee);
  player.salary=p.salary;player.joinedSeason=S.season;player.joinedRound=S.round;player.contractEnd=S.season+p.years-1;
  if(typeof promuApresAchat==='function')promuApresAchat(seller,player);
  if(typeof calProlongerCarriere==='function')calProlongerCarriere(player,player.contractEnd);
  delete S.economy.listings[player.id];S.economy.offers=S.economy.offers.filter(o=>o.playerId!==player.id);
  S.market=S.market.filter(x=>x.id!==player.id);S.economy.freeAgents=S.economy.freeAgents.filter(x=>x.id!==player.id);
  if(typeof aiRosterEvent==='function')aiRosterEvent(seller.id,'sell',player,p.fee);
  if(typeof repriseApresAchat==='function'&&!(typeof budgetTransfertsExempte==='function'&&budgetTransfertsExempte()))repriseApresAchat(buyer,avant);
  transferEvent(player.name+' rejoint '+buyer.name+' depuis '+seller.name+' : accord de '+money(p.fee)+', fin de contrat '+(typeof libelleSaison==='function'?libelleSaison:String)(player.contractEnd)+'.');
  return {interclubTransfer:{playerId:player.id,sellerId:seller.id,buyerId:buyer.id,fee:p.fee,salary:player.salary,contractEnd:player.contractEnd}};
 }
 // releasePolicy : même effectif minimum pour la vente de joueurs du club joué (vente-joueurs.cjs).
 // executerAchat : accords d'achat différés (calendrier-mutations.cjs), exécutés à l'ouverture par vente-joueurs.cjs.
 return {project,execute,validate:valider,installHooks:()=>true,releasePolicy,executerAchat,devisVendeur,periode,rivaux,rivauxDetail,rivalPrend,conclure,devisDelegue};
}
module.exports={files:[],commands:['interclub_transfer','interclub_negotiate','interclub_auction','interclub_follow'],factory};
