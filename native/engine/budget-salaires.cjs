'use strict';
// Budget des salaires fixé par le conseil, comme Football Manager (audit du 28/12/2026) : en début de saison, le conseil
// donne un plafond hebdomadaire ; recrues, prêts, pré-contrats et augmentations qui le dépassent sont refusés. Le manager
// peut virer du budget de transferts vers les salaires, et l'inverse (commande salary_budget_shift).
// Carrières créées avec la règle seulement (S.budgetSalaires posé à la création, marque de journal `budgetSalaires`) : les
// autres ne sont jamais touchées. Le joker médical remplace un blessé : il n'entre pas dans ce contrôle.
// Saison jugée (décision de Léo du 30/12/2026, marque de journal `salairesSaison`) : une recrue qui arrive au 1er juillet est jugée
// sur la masse prévue de la saison suivante (budgetSalairesProjetee), une recrue immédiate sur les salaires payés cette saison. Seul
// ce qui est signé compte : une fin de contrat libère son salaire tant que la prolongation n'est pas signée, et la prolongation
// est jugée sur ce qui reste, même sans augmentation.
// État : S.budgetSalaires = {version:1, saison, clubId, budget (€ par semaine, virements compris), vire (net viré des
// transferts, peut être négatif)}. Réglages : budget-salaires.json.
const REGLAGES = require('./budget-salaires.json');

const fini = x => typeof x === 'number' && Number.isFinite(x);
const borne = (x, a, b) => Math.max(a, Math.min(b, x));
const euros = n => String(Math.round(Math.abs(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' €';
const valide = e => !!e && typeof e === 'object' && e.version === 1 && Number.isInteger(e.saison) && Number.isInteger(e.clubId) && fini(e.budget) && e.budget >= 0 && fini(e.vire);

// Budget de la saison, en € par semaine.
//   masse : salaires actuels du club ; type : propriétaire ; confiance : 0-100 ; limite : ce que les recettes du club
//   et le plafond de la ligue portent (0 ou absent : inconnu) ; precedent : budget de la saison passée (même club).
// La masse actuelle plus une marge (ambition du propriétaire, confiance), jamais sous le budget de la saison passée (un peu
// moins si la confiance est basse), et jamais au-delà de ce que le club peut porter (la marge minimale reste toujours).
function fixer({ masse, type, confiance, limite, precedent = null }, R = REGLAGES) {
  const m = fini(masse) && masse > 0 ? masse : 0, c = fini(confiance) ? confiance : R.confiance.neutre;
  const marge = Math.max(R.margeMinimale, m * R.partMarge * (R.ambition[type] ?? 1) * borne(c / R.confiance.neutre, R.confiance.min, R.confiance.max));
  let budget = m + marge;
  if (fini(precedent) && precedent > 0) budget = Math.max(budget, precedent * (c >= R.confianceMaintien ? 1 : R.recul));
  if (fini(limite) && limite > 0) budget = Math.min(budget, Math.max(limite, m + R.margeMinimale));
  return Math.max(Math.ceil(m), Math.floor(budget / R.arrondi) * R.arrondi);
}

// Raison du refus, ou '' : masse (salaires engagés avant l'ajout), ajout (salaire en plus par semaine), saison (libellé de la
// saison jugée quand ce n'est pas celle en cours).
function refus(budget, masse, ajout, saison = '') {
  if (!(ajout > 0) || masse + ajout <= budget) return '';
  const reste = Math.floor(budget - masse);
  if (saison) return `Hors budget salaires ${saison} : ` + (reste > 0 ? `il reste ${euros(reste)} par semaine.` : 'tout est déjà engagé.');
  return reste > 0 ? `Hors budget salaires : il reste ${euros(reste)} par semaine.` : 'Hors budget salaires : le budget du conseil est déjà engagé.';
}

// Demande proposée au conseil, en € par semaine : ce qui manque (ou, sans manque précis, une part du budget), arrondi au pas
// supérieur.
function demandeRallonge(budget, manque = 0, R = REGLAGES) {
  const voulu = fini(manque) && manque > 0 ? manque : (fini(budget) ? budget : 0) * R.rallonge.partBudget * .5;
  return Math.max(1, Math.ceil(voulu / R.pasVirement)) * R.pasVirement;
}

// Réponse du conseil à une demande de rallonge : null = accordée, sinon la raison COURTE du refus (aucun chiffre, comme pour
// les transferts). Déterministe. plafond : plafond de la ligue par semaine (null sans plafond) ; limite : ce que les recettes
// portent par semaine (0 : inconnu) ; finances : false quand la caisse est sous son matelas.
function decision({ accordees = 0, confiance, budget, montant, plafond = null, limite = 0, finances = true }, R = REGLAGES) {
  const Q = R.rallonge;
  if (accordees >= Q.maxParSaison) return 'Assez de rallonges cette saison';
  if ((fini(confiance) ? Math.round(confiance) : R.confiance.neutre) < Q.confianceMin) return 'Résultats d’abord';
  if (fini(plafond) && plafond > 0 && budget + montant > plafond) return 'Plafond de la ligue';
  if (!finances || montant > Math.max(R.pasVirement, budget * Q.partBudget) || fini(limite) && limite > 0 && budget + montant > limite * Q.margeLimite) return 'Finances serrées';
  return null;
}

// Code exécuté dans le moteur (après budget-transferts.cjs, calendrier-mutations.cjs et prolongations-staff.cjs).
const BRANCHEMENT = `
const budgetSalairesActif=()=>!!S&&!!S.budgetSalaires&&budgetActif()&&budgetMonde();
const budgetSalairesLimite=()=>{const l=budgetLimites(false).get(S.club);return l?Math.floor(l.limite/52):0;};
function budgetSalairesNeuf(){
 const forces=budgetForces(),p=S.budgetSalaires,k=budgetLisible(S.clubBudget)&&S.clubBudget.saison===S.season?S.clubBudget.clubs[S.club]:null;
 const budget=nativeBudgetSalaires.fixer({masse:budgetMasse(club()),type:k?.type??nativeClubBudget.proprietaire(forces,S.club).type,confiance:S.trust,
  limite:budgetSalairesLimite(),precedent:p&&p.clubId===S.club&&p.saison===S.season-1?p.budget:null});
 return {version:1,saison:S.season,clubId:S.club,budget,vire:0};
}
// Budget de la saison et du club en cours ; recalculé à la volée sinon (changement de club), sans écrire en lecture.
function budgetSalairesEtat(ecrire=false){
 if(!budgetSalairesActif())return null;
 const e=S.budgetSalaires;if(nativeBudgetSalaires.valide(e)&&e.saison===S.season&&e.clubId===S.club)return e;
 const neuf=budgetSalairesNeuf();if(ecrire)S.budgetSalaires=neuf;return neuf;
}
function budgetSalairesFixer(){
 if(!budgetSalairesActif())return;
 const e=S.budgetSalaires=budgetSalairesNeuf();
 if(typeof news==='function')news('Le conseil fixe le budget salaires à '+nativeBudgetSalaires.euros(e.budget)+' par semaine.');
}
// Création d'une carrière (worker.cjs, après les salaires de départ et l'ouverture des comptes).
function budgetSalairesCreer(){
 if(!budgetActif()||!budgetMonde())return;
 S.budgetSalaires={version:1,saison:0,clubId:S.club,budget:0,vire:0};budgetSalairesFixer();
}
const budgetOuvrirSalairesV1=budgetOuvrir;
budgetOuvrir=function(annoncer){const r=budgetOuvrirSalairesV1.apply(this,arguments);if(annoncer===true&&S.budgetSalaires&&S.budgetSalaires.saison>0&&S.budgetSalaires.saison!==S.season)budgetSalairesFixer();return r;};
// Salaires hebdomadaires de la saison suivante : contrats qui continuent et arrivées conclues (hors joueur \`sauf\`).
const budgetSalairesSuivants=sauf=>dsContratsMasseSuivante(club().players.filter(p=>p.id!==sauf&&dsContratsContinue(p)));
// Nouvelle règle (marque salairesSaison) : seulement quand un transfert conclu maintenant prend effet au 1er juillet.
const budgetSalairesNeufs=()=>globalThis.nativeAncienSalairesSaison!==true&&typeof calBascule==='function'&&calBascule();
const budgetSalairesLibelle=()=>typeof libelleSaison==='function'?libelleSaison(S.season+1):String(S.season+1);
// Coût hebdomadaire d'un contrat la saison prochaine : hausse annuelle promise et logement compris (nego-donnant.cjs).
const budgetSalairesCout=(salaire,av)=>(av?.hausse>0?Math.ceil(salaire*(100+av.hausse)/1000)*10:salaire)+(av?.logement||0);
const budgetSalairesAvantages=p=>typeof negoAvantagesJoueur==='function'?negoAvantagesJoueur(p):null;
// Masse hebdomadaire prévue de la saison suivante (hors joueur \`sauf\`) : contrats qui continuent au salaire promis, prêtés qui
// rentrent, arrivées signées ; sans les fins de contrat, les ventes et pré-contrats de départ conclus, ni les joueurs empruntés.
function budgetSalairesProjetee(sauf=null){
 const prets=dsContratsPrets(),joue=calJoueMouvements();
 // Accords que calJoueMouvements ne porte pas : signés par le club avant l'arrivée du manager, ou par l'ancien club du manager.
 const autres=calHerites().map(({x})=>({playerId:x.playerId,salaire:x.salaire,de:x.vendeurId,vers:x.acheteurId}));
 for(const a of venteEtat().accords)if(a.bascule&&a.clubId!==S.club)autres.push(a.sens==='achat'?{playerId:a.playerId,salaire:a.salary,de:a.seller,vers:a.clubId}
  :{playerId:a.playerId,salaire:S.clubs[a.clubId]?.players.find(q=>q.id===a.playerId)?.salary||0,de:a.clubId,vers:a.buyer});
 const sortis=new Set(joue.concat(autres).filter(m=>m.de===S.club).map(m=>m.playerId));
 const restent=club().players.concat(prets.revenants).filter(p=>p.id!==sauf&&!sortis.has(p.id)&&!prets.partants.has(p.id)&&!p.espoirLoan&&dsContratsContinue(p));
 let masse=dsContratsMasseSuivante(restent);
 for(const p of restent){const av=budgetSalairesAvantages(p),w=dsContratsSalaireSuivant(p);if(av?.hausse>0)masse+=budgetSalairesCout(w,{hausse:av.hausse})-w;}
 for(const m of joue)if(m.vers===S.club)masse+=budgetSalairesCout(m.salaire,S.negoDonnant?.attente?.[m.playerId]?.avantages)-m.salaire;
 for(const m of autres)if(m.vers===S.club)masse+=m.salaire||0;
 return masse;
}
const budgetSalairesActuels=()=>S.phase==='ended'?0:budgetMasse(club());
const budgetSalairesEngage=()=>Math.round(budgetSalairesNeufs()?Math.max(budgetSalairesActuels(),budgetSalairesProjetee()):Math.max(S.phase==='ended'?0:masseEngagee(club()),budgetSalairesSuivants(null)));
// Masse du club jugée pour une recrue : la même pour tous les joueurs d'une liste, lue une fois par passe de lecture
// (club-budget.cjs, recrueMemoAvec : rien ne change dans la carrière pendant la passe).
const budgetSalairesMasseRecrue=(juillet=budgetSalairesJuillet)=>juillet?recrueMemoValeur('salaires:juillet',()=>budgetSalairesNeufs()?budgetSalairesProjetee():budgetSalairesSuivants(null)):recrueMemoValeur('salaires:engage',budgetSalairesEngage);
// Pré-contrat (arrivée au 1er juillet) : jugé sur les salaires de la saison suivante.
let budgetSalairesJuillet=false;
// Saisons où ce contrat pèse, avec la masse sans lui et son coût. achat : arrivée au 1er juillet. av : avantages de l'accord.
// Prolongation : cette saison si elle augmente le joueur (sauf \`differe\` : payée au 1er juillet), la suivante si elle coûte plus que
// ce qui y est déjà compté (rien pour un contrat qui s'achève).
function budgetSalairesPoids({p=null,salaire,av=null,prolongation=false,achat=false,differe=false}){
 const cout=budgetSalairesCout(salaire,av),immediat=salaire+(av?.logement||0);
 if(!prolongation)return achat?[{suivante:true,masse:budgetSalairesMasseRecrue(true),cout}]:[{suivante:false,masse:budgetSalairesMasseRecrue(false),cout:immediat}];
 const r=[],a0=budgetSalairesAvantages(p),paye=p.salary+(a0?.logement||0),compte=dsContratsContinue(p)?budgetSalairesCout(dsContratsSalaireSuivant(p),a0):0;
 if(!differe&&S.phase!=='ended'&&immediat>paye)r.push({suivante:false,masse:budgetSalairesActuels()-paye,cout:immediat});
 if(cout>compte)r.push({suivante:true,masse:budgetSalairesProjetee(p.id),cout});
 return r;
}
// La saison la plus serrée de ce contrat : {suivante, masse, cout, reste} (reste après signature), ou null sans la règle.
function budgetSalairesSerre(q){
 const e=budgetSalairesEtat();if(!e||!budgetSalairesNeufs()||!Number.isFinite(q.salaire)||q.prolongation&&!q.p)return null;
 return budgetSalairesPoids(q).map(x=>({...x,reste:Math.floor(e.budget-x.masse-x.cout)})).sort((a,b)=>a.reste-b.reste)[0]||null;
}
const budgetSalairesRaison=x=>x?nativeBudgetSalaires.refus(budgetSalairesEtat().budget,x.masse,x.cout,x.suivante?budgetSalairesLibelle():''):'';
// Écran de négociation : ce qui restera par semaine une fois l'accord signé, et la saison quand ce n'est pas celle en cours.
function budgetSalairesApres(q){const x=budgetSalairesSerre(q);return x?{reste:x.reste,...(x.suivante?{saison:budgetSalairesLibelle()}:{})}:null;}
function budgetSalairesRefus(salaire,achat=false,av=null){
 const e=budgetSalairesEtat();if(!e)return '';
 if(budgetSalairesNeufs())return budgetSalairesRaison(budgetSalairesSerre({salaire,av,achat:achat||budgetSalairesJuillet}));
 // Recrue libre, joker ou transfert : jugé sur la masse engagée (la plus forte des deux saisons).
 return nativeBudgetSalaires.refus(e.budget,budgetSalairesMasseRecrue(),salaire);
}
// Prolongation : seule l'augmentation peut être refusée.
const budgetSalairesAutres=p=>Math.max(S.phase==='ended'?0:masseEngagee(club())-p.salary,budgetSalairesSuivants(p.id));
function budgetSalairesRefusProlongation(p,salaire,av=null,differe=false){
 if(budgetSalairesNeufs())return p?budgetSalairesRaison(budgetSalairesSerre({p,salaire,av,prolongation:true,differe})):'';
 const e=budgetSalairesEtat();if(!e||!p||!(salaire>p.salary))return '';
 return nativeBudgetSalaires.refus(e.budget,budgetSalairesAutres(p),salaire);
}
// Ce qui manque par semaine pour ce salaire (prolongation d'un joueur du club, sinon recrue) ; 0 quand il passe.
function budgetSalairesManque(p,salaire,prolongation,achat=false,av=null){
 if(budgetSalairesNeufs())return Math.max(0,-(budgetSalairesSerre({p,salaire,av,prolongation,achat})?.reste??0));
 const e=budgetSalairesEtat();if(!e||!(salaire>0)||prolongation&&!(p&&salaire>p.salary))return 0;
 return Math.max(0,Math.ceil((prolongation?budgetSalairesAutres(p):budgetSalairesEngage())+salaire-e.budget));
}
// Plafond de la ligue du club joué, par semaine (null sans plafond).
const budgetSalairesPlafond=()=>{const a=budgetPlafondAnnuel(club());return a?Math.floor(a/52):null;};
// Commande salary_budget_extension {amount, confirmed:true} : le manager demande au conseil amount € par semaine de plus.
// Réponse immédiate et déterministe ; après un refus, le conseil ne veut plus en entendre parler quelques mois.
function budgetSalairesRallonge(q){
 const R=nativeBudgetSalaires.REGLAGES,Q=R.rallonge,T=nativeBudgetTransferts,non=m=>{throw Error(m);};
 if(!budgetSalairesActif())non('Budget salaires indisponible dans cette carrière.');
 if(q?.confirmed!==true)non('Confirme la demande de rallonge au conseil.');
 if(!Number.isInteger(q.amount)||q.amount<=0||q.amount%R.pasVirement!==0||q.amount>1e6)non('Montant de rallonge invalide.');
 if(S.live)non('Le conseil ne se réunit pas pendant un match.');
 const jour=budgetTransfertsJour();
 if(T.rallongeFermee(budgetSalairesEtat(),jour))non('Le conseil ne veut plus en entendre parler pour le moment.');
 const e=budgetSalairesEtat(true),ctx=budgetTransfertsContexte();
 const raison=nativeBudgetSalaires.decision({accordees:e.accordees||0,confiance:S.trust,budget:e.budget,montant:q.amount,plafond:budgetSalairesPlafond(),limite:budgetSalairesLimite(),finances:!ctx||ctx.cash>ctx.matelas});
 const accordee=!raison,jusqu=!accordee&&jour?T.plusMois(jour,Q.moisSilence):null;
 if(jusqu)e.bloqueJusqu=jusqu;
 if(accordee){e.budget+=q.amount;e.rallonge=(e.rallonge||0)+q.amount;e.accordees=(e.accordees||0)+1;}
 S.trust=Math.max(0,Math.min(100,(Number.isFinite(S.trust)?S.trust:50)-(accordee?Q.coutAccordee:Q.coutRefusee)));
 const quand=jusqu?(typeof calJourMois==='function'?calJourMois(jusqu):nativeVenteJoueurs.dateFr(jusqu)):null;
 const montant=nativeBudgetSalaires.euros(q.amount)+' par semaine';
 // Message de l'écran : court (la date de réouverture est sur le bouton).
 const message=accordee?'Accordé : + '+montant:'Refusé : '+raison.toLowerCase();
 if(typeof news==='function')news('Budget salaires : '+(accordee?'le conseil accorde '+montant+' de plus.':'demande de '+montant+' de plus refusée : '+raison.toLowerCase()+'.'));
 return {accordee,montant:q.amount,message,raison:accordee?null:raison,bloqueJusqu:jusqu,bloqueLabel:quand};
}
// Toute recrue passe par le contrôle de gestion (a2r.cjs) : le budget du conseil s'y ajoute. Le joker médical garde l'ancien.
const a2rRefusSansBudget=a2rRefusRecrue;
// achat : joueur d'un autre club, qui arrive au 1er juillet ; l'encadrement de l'A2R lit alors lui aussi la masse de sa saison.
a2rRefusRecrue=function(salaire,achat=false){return a2rRefusSansBudget(salaire,(achat||budgetSalairesJuillet)&&budgetSalairesNeufs())||budgetSalairesRefus(salaire,achat);};
const budgetSalairesEnJuillet=fn=>function(){const avant=budgetSalairesJuillet;budgetSalairesJuillet=true;try{return fn.apply(this,arguments);}finally{budgetSalairesJuillet=avant;}};
if(typeof calPreContratDevis==='function')calPreContratDevis=budgetSalairesEnJuillet(calPreContratDevis);
if(typeof preContratProposer==='function')preContratProposer=budgetSalairesEnJuillet(preContratProposer);
// Le directeur sportif reste dans le budget du conseil, et le manager aussi quand il rattrape un joueur libéré.
const dsContratsLimitesSalairesV1=dsContratsLimites;
dsContratsLimites=function(){const r=dsContratsLimitesSalairesV1.apply(this,arguments),e=budgetSalairesEtat();return e?{...r,limite:Math.min(r.limite,e.budget),conseil:e.budget}:r;};
const dsContratsRefusSalairesV1=dsContratsRefus;
dsContratsRefus=function(kind,id){
 const r=dsContratsRefusSalairesV1.apply(this,arguments);if(r||kind!=='forcer')return r;
 const p=club().players.find(x=>x.id===id);return p?budgetSalairesRefusProlongation(p,dsContratsSalaireDemande(p),null,true):r;
};
// Commande salary_budget_shift {amount, confirmed:true} : amount en € par semaine, positif = des transferts vers les
// salaires. Une semaine virée vaut une saison de salaire (52 semaines) dans le budget de transferts.
function budgetSalairesVirer(q){
 const R=nativeBudgetSalaires.REGLAGES,non=m=>{throw Error(m);};
 if(!budgetSalairesActif())non('Budget salaires indisponible dans cette carrière.');
 if(q?.confirmed!==true)non('Confirme le virement au conseil.');
 if(!Number.isInteger(q.amount)||q.amount===0||q.amount%R.pasVirement!==0||Math.abs(q.amount)>1e6)non('Montant de virement invalide.');
 if(S.live)non('Le conseil ne se réunit pas pendant un match.');
 if(!budgetTransfertsActif())non('Budget de transferts indisponible dans cette carrière.');
 const somme=Math.abs(q.amount)*R.semainesParVirement,e=budgetSalairesEtat(true);
 if(q.amount>0){
  const ctx=budgetTransfertsContexte();
  if(somme>nativeBudgetTransferts.disponible(ctx.e,ctx.cash,ctx.matelas))non('Le budget de transferts ne suffit pas.');
  const limite=budgetSalairesLimite();
  if(limite>0&&e.budget+q.amount>Math.max(limite,budgetSalairesEngage()+R.margeMinimale))non('Le conseil refuse : les recettes du club ne portent pas plus de salaires.');
  budgetTransfertsDepenser(somme);
 }else{
  if(e.budget+q.amount<budgetSalairesEngage())non('Ces salaires sont déjà engagés.');
  budgetTransfertsRendre(budgetTransfertsEtat(true),somme);
 }
 e.budget+=q.amount;e.vire+=q.amount;
 if(typeof news==='function')news('Budget salaires : '+nativeBudgetSalaires.euros(e.budget)+' par semaine après virement '+(q.amount>0?'depuis les transferts.':'vers les transferts.'));
 return {budget:e.budget,montant:q.amount};
}
// Vue Finances / Recrutement (finance.salaryBudget), en € par semaine ; absente sans la règle.
function budgetSalairesVue(){
 const e=budgetSalairesEtat();if(!e)return null;
 const R=nativeBudgetSalaires.REGLAGES,engage=budgetSalairesEngage(),limite=budgetSalairesLimite(),somme=R.pasVirement*R.semainesParVirement,ctx=budgetTransfertsContexte();
 const ferme=nativeBudgetTransferts.rallongeFermee(e,budgetTransfertsJour());
 return {budget:e.budget,engage,reste:e.budget-engage,vire:e.vire,pas:R.pasVirement,coutPas:somme,demande:nativeBudgetSalaires.demandeRallonge(e.budget),
  ...(budgetSalairesNeufs()?{suivante:{saison:budgetSalairesLibelle(),reste:Math.floor(e.budget-budgetSalairesProjetee())}}:{}),
  ...(ferme?{fermeJusqu:typeof calJourMois==='function'?calJourMois(e.bloqueJusqu):nativeVenteJoueurs.dateFr(e.bloqueJusqu)}:{}),
  peutMonter:!!ctx&&!S.live&&somme<=nativeBudgetTransferts.disponible(ctx.e,ctx.cash,ctx.matelas)&&!(limite>0&&e.budget+R.pasVirement>Math.max(limite,engage+R.margeMinimale)),
  peutBaisser:!!ctx&&!S.live&&e.budget-R.pasVirement>=engage};
}
`;

module.exports = Object.freeze({ REGLAGES, euros, valide, fixer, refus, demandeRallonge, decision, BRANCHEMENT });
