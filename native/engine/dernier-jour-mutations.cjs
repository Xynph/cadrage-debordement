'use strict';
// Dernier jour des mutations (prompts/CADRAGE-dernier-jour-20261207.md, hors dépôt) : compte à rebours des dates limites,
// offres de dernière minute reçues par le club joué, rumeurs de dernière minute entre clubs gérés, bilan de la journée.
// Module PUR et NON BRANCHÉ (réglage actif=false) : aucune fonction n'est appelée par le jeu ; les carrières existantes se
// rejouent à l'identique. Aucun hasard hors des tirages déterministes (graine + saison + clé), aucune écriture d'état.
// Dates (saison réelle 2026/2027, Livre 4 de la ligue, articles cités dans le JSON) : mutations du 1er mai au 30 juin
// (7 juillet pour les promus, relégués et clubs du match d'accession) ; supplémentaires du 1er juillet (8 juillet pour ces
// clubs) au 31 janvier ; sans club du 15 juillet au 31 décembre ; jokers médicaux et prêts jusqu'au 6 avril.
// Entrées OBLIGATOIRES (sinon TypeError) :
//  - joueurs du club joué : {id, nom, poste, valeur, salaire (hebdo), contractEnd, vendable (bool : garde de vente du jeu,
//    venteGarde(p) === '' dans vente-joueurs.cjs — feuille de 23 complète, deux par famille de postes, piliers)} ;
//    facultatifs : retraiteAnnoncee, engage (accord ou pré-contrat), bloque ;
//  - clubs acheteurs : {id, nom, caisse, masse (hebdo), limiteMasse (hebdo), places (places de la saison suivante),
//    besoins: {poste: 0..100}}.
const REGLAGES = require('./dernier-jour-mutations.json');
const CAL = require('./calendrier-mutations.cjs');
const VENTE = require('./vente-joueurs.cjs');

const hash = VENTE.hash;
// Date AAAA-MM-JJ existante (le 30 février est refusé).
const isoValide = j => typeof j === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(j) && !Number.isNaN(Date.parse(j + 'T00:00:00Z'))
  && new Date(Date.parse(j + 'T00:00:00Z')).toISOString().slice(0, 10) === j;
function exigerDate(j, nom = 'jour') { if (!isoValide(j)) throw new TypeError(nom + ' : date AAAA-MM-JJ attendue, reçu ' + JSON.stringify(j)); }
const dans = (md, p) => p.debut <= p.fin ? md >= p.debut && md <= p.fin : md >= p.debut || md <= p.fin;
const jours = (a, b) => Math.round((Date.parse(b + 'T00:00:00Z') - Date.parse(a + 'T00:00:00Z')) / 86400000);
const tirage = (...cle) => hash(cle.join(':')) % 100000 / 100000;
const ordre = (graine, saison, quoi, pid) => (a, b) => hash([graine, saison, 'dernier-jour', quoi, pid, a.id].join(':')) - hash([graine, saison, 'dernier-jour', quoi, pid, b.id].join(':'));

function exigerJoueur(p) {
  if (!p || typeof p !== 'object') throw new TypeError('joueur attendu');
  for (const k of ['id', 'poste']) if (p[k] === undefined) throw new TypeError('joueur ' + JSON.stringify(p.id) + ' : ' + k + ' manquant');
  for (const k of ['valeur', 'salaire', 'contractEnd']) if (!Number.isFinite(p[k])) throw new TypeError('joueur ' + JSON.stringify(p.id) + ' : ' + k + ' numérique attendu');
  if (typeof p.vendable !== 'boolean') throw new TypeError('joueur ' + JSON.stringify(p.id) + ' : vendable (garde de vente) obligatoire');
}
function exigerClub(c) {
  if (!c || typeof c !== 'object' || c.id === undefined) throw new TypeError('club attendu');
  for (const k of ['caisse', 'masse', 'limiteMasse', 'places']) if (!Number.isFinite(c[k])) throw new TypeError('club ' + JSON.stringify(c.id) + ' : ' + k + ' numérique attendu');
  if (typeof c.besoin !== 'function' && (!c.besoins || typeof c.besoins !== 'object')) throw new TypeError('club ' + JSON.stringify(c.id) + ' : besoins attendus');
}
// Besoin du club pour ce joueur : fonction besoin(joueur) (jeu branché : besoin réel du club) ou table par poste.
const besoinDe = (c, p) => typeof c.besoin === 'function' ? c.besoin(p) : (c.besoins[p.poste] ?? 0);

// Date limite (AAAA-MM-JJ) d'une échéance ouverte ce jour-là, sinon null.
function finOuverte(jour, e, promu = false) {
  exigerDate(jour);
  if (!e) return null;
  const debut = promu && e.debutPromus ? e.debutPromus : e.debut, fin = promu && e.finPromus ? e.finPromus : e.fin;
  const md = jour.slice(5), an = Number(jour.slice(0, 4));
  if (!dans(md, { debut, fin })) return null;
  return (md <= fin ? an : an + 1) + '-' + fin;
}

function palier(restants, R = REGLAGES) {
  if (restants <= 0) return 'dernier-jour';
  if (restants <= R.paliers.derniersJours) return 'derniers-jours';
  if (restants <= R.paliers.derniereSemaine) return 'derniere-semaine';
  return 'ouverte';
}

// Échéances ouvertes ce jour-là, de la plus proche à la plus lointaine :
// [{id, libelle, fin, finLabel, restants, palier, article}].
function echeances(jour, { promu = false } = {}, R = REGLAGES) {
  exigerDate(jour);
  const out = [];
  for (const e of R.echeances || []) {
    const fin = finOuverte(jour, e, promu);
    if (!fin) continue;
    const restants = jours(jour, fin);
    out.push({ id: e.id, libelle: e.libelle, fin, finLabel: VENTE.dateFr(fin), restants, palier: palier(restants, R), article: e.article });
  }
  return out.sort((a, b) => a.restants - b.restants || a.id.localeCompare(b.id));
}

// La clôture du jour `jour` (qui avance de `pas` jours) contient-elle le dernier jour de l'échéance `id` ?
// Rend la date limite ou null. Le jeu clôt par semaine (pas 7) ; un pas de 1 sert au temps qui défile jour par jour.
function dernierJourDansCloture(jour, id = 'mutations', pas = 7, { promu = false } = {}, R = REGLAGES) {
  exigerDate(jour);
  const e = (R.echeances || []).find(x => x.id === id), fin = finOuverte(jour, e, promu);
  if (!fin) return null;
  const n = jours(jour, fin);
  return n >= 0 && n < Math.max(1, pas) ? fin : null;
}

// Joueur que personne ne peut acheter : contrat qui s'achève (pré-contrat seulement), retraite annoncée, déjà engagé,
// invendable (garde de vente), bloqué.
const achetable = (p, saison) => !p.bloque && !p.retraiteAnnoncee && !p.engage && p.vendable === true && p.contractEnd > saison;
// L'acheteur peut-il conclure : caisse après l'indemnité ≥ réserve, masse + salaire ≤ limite, une place la saison suivante.
const peutAcheter = (c, p, montant, reserve) => c.caisse - montant >= reserve && c.masse + p.salaire <= c.limiteMasse && c.places >= 1;
const montantDe = (p, saison, RC) => CAL.indemnite(p.valeur, p.salaire, p.contractEnd, saison, RC);

// Offres de dernière minute reçues par le club joué. Rend [{playerId, nom, poste, clubId, club, montant, echeance,
// echeanceLabel}] : au plus offres.max, un club et un joueur au plus une fois, montant = indemnité ordinaire (plafonnée aux
// salaires repris ; pas de majoration de dernière minute : le plafond la rendrait sans effet).
function offresDerniereMinute({ graine, saison, fin, joueurs, clubs }, R = REGLAGES, RC = CAL.REGLAGES) {
  exigerDate(fin, 'fin');
  if (!Array.isArray(joueurs) || !Array.isArray(clubs)) throw new TypeError('joueurs et clubs obligatoires');
  joueurs.forEach(exigerJoueur); clubs.forEach(exigerClub);
  const O = R.offres;
  if (!O || !O.actives) return [];
  const candidats = joueurs.filter(p => achetable(p, saison)).sort((a, b) => b.valeur - a.valeur || String(a.id).localeCompare(String(b.id))).slice(0, O.candidats);
  const pris = new Set(), out = [];
  for (const p of candidats) {
    if (out.length >= O.max) break;
    if (tirage(graine, saison, 'dernier-jour', 'offre', p.id) >= O.chance) continue;
    const montant = montantDe(p, saison, RC);
    const c = clubs.filter(c => !pris.has(c.id) && besoinDe(c, p) >= O.besoinMin && peutAcheter(c, p, montant, O.reserveAcheteur))
      .sort(ordre(graine, saison, 'club', p.id))[0];
    if (!c) continue;
    pris.add(c.id);
    out.push({ playerId: p.id, nom: p.nom, poste: p.poste, clubId: c.id, club: c.nom, montant, echeance: fin, echeanceLabel: VENTE.dateFr(fin) });
  }
  return out;
}

// Rumeurs de dernière minute entre clubs gérés. joueurs : comme ci-dessus + {clubId, club}. Rend [{playerId, nom, poste,
// clubId, club, interesseId, interesse, vraie, texte}] ; « vraie » (piste prioritaire des tours du dernier jour) exige le
// tirage ET que l'intéressé puisse conclure (caisse, masse, place) ; une fausse dément au bilan.
function rumeursDerniereMinute({ graine, saison, joueurs, clubs }, R = REGLAGES, RC = CAL.REGLAGES) {
  if (!Array.isArray(joueurs) || !Array.isArray(clubs)) throw new TypeError('joueurs et clubs obligatoires');
  joueurs.forEach(exigerJoueur); clubs.forEach(exigerClub);
  const U = R.rumeurs;
  if (!U || !U.actives) return [];
  const candidats = joueurs.filter(p => achetable(p, saison)).sort((a, b) => b.valeur - a.valeur || String(a.id).localeCompare(String(b.id))).slice(0, U.candidats);
  const out = [], vus = new Set();
  for (const p of candidats) {
    if (out.length >= U.max) break;
    // Piste tirée vraie (tauxRealisation) : l'intéressé est pris parmi les clubs qui peuvent conclure ; aucun : rumeur fausse.
    const montant = montantDe(p, saison, RC), tiree = tirage(graine, saison, 'dernier-jour', 'vraie', p.id) < U.tauxRealisation;
    const possibles = clubs.filter(c => c.id !== p.clubId && !vus.has(c.id) && besoinDe(c, p) >= U.besoinMin);
    const capables = tiree ? possibles.filter(c => peutAcheter(c, p, montant, U.reserveAcheteur)) : [];
    const c = (capables.length ? capables : possibles).sort(ordre(graine, saison, 'rumeur', p.id))[0];
    if (!c) continue;
    vus.add(c.id);
    const vraie = capables.includes(c);
    out.push({ playerId: p.id, nom: p.nom, poste: p.poste, clubId: p.clubId, club: p.club, interesseId: c.id, interesse: c.nom, vraie,
      texte: c.nom + ' tente un dernier coup pour ' + p.nom + ' (' + p.poste + ', ' + p.club + ').' });
  }
  return out;
}

// Bilan du dernier jour : accords [{texte, montant, date}] conclus entre du et au compris.
function bilan(accords = [], { du = null, au = null } = {}) {
  if (du !== null) exigerDate(du, 'du');
  if (au !== null) exigerDate(au, 'au');
  const liste = accords.filter(a => (!du || a.date >= du) && (!au || a.date <= au));
  const top = [...liste].sort((a, b) => (b.montant || 0) - (a.montant || 0)).slice(0, 3);
  return { n: liste.length, total: liste.reduce((s, a) => s + (a.montant || 0), 0), top };
}

// Prochaine date limite (AAAA-MM-JJ) de chaque échéance à partir de `jour` (fin de la fenêtre en cours ou de la suivante) :
// pastilles des autres échéances de l'écran. [{id, libelle, fin, restants}].
function prochaines(jour, R = REGLAGES) {
  exigerDate(jour);
  const an = Number(jour.slice(0, 4));
  return (R.echeances || []).map(e => {
    const fin = [an, an + 1].map(a => a + '-' + e.fin).find(d => d >= jour);
    return { id: e.id, libelle: e.libelle, fin, restants: jours(jour, fin) };
  }).sort((a, b) => a.restants - b.restants || a.id.localeCompare(b.id));
}

// Code exécuté dans le moteur (après calendrier-mutations.cjs, worker.cjs brancherBudget). Seulement pour les carrières
// créées avec le marqueur S.dernierJourTransferts = {version:1} (worker.cjs, new_career) : sans lui, aucune fonction
// n'écrit rien et la vue est absente ; les carrières d'avant se rejouent à l'identique.
//  - djObserver (worker.cjs, après chaque commande qui avance le calendrier) : le dernier jour de la période (clôture qui le
//    contient : un jour en calendrier journalier, une semaine sinon), offres de dernière minute déposées dans les offres
//    reçues (expires = semaine en cours, echeance = dernier jour) et rumeurs ; le premier jour après, clôture : offres sans
//    réponse refusées d'elles-mêmes, vraies pistes conclues si elles tiennent encore, fausses démenties ;
//  - venteRepondre (sale_answer, commande existante) : réponse notée dans le fil ;
//  - calendrierVue : model.mutations.dernierJour (écran « Dernière minute ») ;
//  - djCourriers : courrier « transferts_dernier_jour » (club-mail.cjs) le jour de l'ouverture.
const BRANCHEMENT = `
const djR=()=>nativeDernierJour.REGLAGES;
const djMarque=()=>typeof calActif==='function'&&calActif()&&!!S.dernierJourTransferts&&typeof S.dernierJourTransferts==='object'&&S.dernierJourTransferts.version===1;
const djFin=()=>{const e=(djR().echeances||[]).find(x=>x.id==='mutations');return e?calAnneeFin(S.season)+'-'+e.fin:null;};
const djCourant=()=>{const c=djMarque()?S.dernierJourTransferts.courant:null;return c&&c.saison===S.season?c:null;};
function djFil(c,x){c.seq=(c.seq|0)+1;c.fil.push({id:'dj-'+c.seq,date:calJour()||c.fin,...x});}
const djLigne=x=>({playerId:x.playerId,nom:x.nom,poste:x.poste,de:club().name,deId:S.club,vers:x.club,versId:x.clubId,montant:x.montant,monClub:true});
const djJoueur=(p,c)=>({id:p.id,nom:p.name,poste:p.pos,valeur:Math.round(transferValue(p)),salaire:Number(p.salary)||0,contractEnd:Number.isFinite(p.contractEnd)?p.contractEnd:S.season,clubId:c.id,club:c.name});
// Acheteurs : tous les autres clubs ; caisse, masse et places de la saison suivante (calIASuivante), besoin réel du club pour
// ce joueur (recruitmentNeeds, calculé une fois par club).
function djClubs(parId){
 const memo=new Map(),besoins=c=>{let r=memo.get(c.id);if(!r){r=recruitmentNeeds(c);memo.set(c.id,r);}return r;};
 return S.clubs.filter(c=>c&&c.id!==S.club).map(c=>{const s=calIASuivante(c);return {id:c.id,nom:c.name,caisse:c.cash,masse:s.masse,limiteMasse:aiRosterWageLimit(c),places:s.places,
  besoin:j=>{const p=parId.get(j.id);return p?Math.max(0,...besoins(c).filter(n=>slotEligible(p,n.slot)).map(n=>n.score)):0;}};});
}
function djOuvrir(j,fin){
 setupEconomy();
 const c=S.dernierJourTransferts.courant={saison:S.season,fin,ouvert:j,clos:null,seq:0,offres:[],rumeurs:[],fil:[]};
 const e=S.economy,R=djR().rumeurs,graine=venteGraine(),own=club(),loans=venteLoans(),departs=venteDepartsConclus(),pris=new Set(e.offers.map(o=>o.playerId)),parId=new Map();
 // Joueurs du club joué : garde de vente du jeu (feuille de 23, familles de postes, piliers) et raisons de la liste
 // (prêt, accord, pré-contrat, retraite, fin de contrat) ; bloque : déjà une offre en cours.
 const miens=own.players.filter(p=>!p.espoirLoan).map(p=>{parId.set(p.id,p);return {...djJoueur(p,own),vendable:!venteRaisonListe(p,loans)&&!venteGarde(p,own,departs.get(own.id)??null),bloque:pris.has(p.id)};});
 // Autres clubs : les mieux notés (valeur calculée pour eux seuls) ; garde de vente de leur club, prêts, engagés, retraite.
 const prets=new Set((S.clubDirections?.loans||[]).map(l=>l.playerId).concat((typeof pretsProsSortants==='function'?pretsProsSortants(S):[]).map(l=>l.id)));
 const monde=S.clubs.filter(x=>x&&x.id!==S.club).flatMap(x=>x.players.filter(p=>!p.espoirLoan&&Number.isFinite(p.contractEnd)&&p.contractEnd>S.season).map(p=>({p,x})))
  .sort((a,b)=>(Number(b.p.rating)||0)-(Number(a.p.rating)||0)||(a.p.id<b.p.id?-1:a.p.id>b.p.id?1:0)).slice(0,R.candidatsMonde||80)
  .map(({p,x})=>{parId.set(p.id,p);return {...djJoueur(p,x),vendable:!venteGarde(p,x,departs.get(x.id)??null),bloque:prets.has(p.id),engage:calIAIndisponible(p.id),retraiteAnnoncee:calRetraite(p)};});
 const clubs=djClubs(parId);
 const offres=nativeDernierJour.offresDerniereMinute({graine,saison:S.season,fin,joueurs:miens,clubs});
 const rumeurs=nativeDernierJour.rumeursDerniereMinute({graine,saison:S.season,joueurs:monde,clubs});
 djFil(c,{type:'temps-fort'});
 for(const o of offres){
  const id='dj-'+S.season+'-'+o.playerId;
  e.offers.push({id,playerId:o.playerId,buyer:o.clubId,fee:o.montant,expires:e.week,spontaneous:true,plafondIndemnite:true,dernierJour:fin});
  const x={offerId:id,playerId:o.playerId,nom:o.nom,poste:o.poste,clubId:o.clubId,club:o.club,montant:o.montant,etat:'ouverte'};
  c.offres.push(x);djFil(c,{type:'offre',...djLigne(x)});
 }
 for(const r of rumeurs){
  c.rumeurs.push({playerId:r.playerId,nom:r.nom,poste:r.poste,clubId:r.clubId,club:r.club,interesseId:r.interesseId,interesse:r.interesse,piste:r.vraie?'vraie':'fausse',suite:null});
  djFil(c,{type:'rumeur',playerId:r.playerId,nom:r.nom,poste:r.poste,de:r.club,deId:r.clubId,vers:r.interesse,versId:r.interesseId,montant:0,monClub:false});
 }
 return c;
}
// Clôture (premier jour après la date limite) : rien n'est plus possible ce jour-là.
function djClore(c,j){
 c.clos=j;const e=S.economy;
 for(const x of c.offres){
  if(x.etat!=='ouverte')continue;
  if(e&&e.offers.some(o=>o.id===x.offerId)){e.offers=e.offers.filter(o=>o.id!==x.offerId);x.etat='expiree';djFil(c,{date:c.fin,type:'expiree',...djLigne(x)});}
  else{const a=typeof venteAccord==='function'?venteAccord(x.playerId):null;x.etat=a&&a.buyer===x.clubId?'acceptee':'refusee';}
 }
 const R=djR().rumeurs,departs=venteDepartsConclus();
 for(const r of c.rumeurs){
  if(r.suite!==null)continue;
  const s=S.clubs[r.clubId],b=S.clubs[r.interesseId],p=s?s.players.find(q=>q.id===r.playerId):null;
  const ligne={playerId:r.playerId,nom:r.nom,poste:r.poste,de:r.club,deId:r.clubId,vers:r.interesse,versId:r.interesseId,monClub:false};
  if(r.piste==='fausse'){r.suite='dementi';calActu(r.interesse+' dément tout intérêt pour '+r.nom+' ('+String(r.poste||'').toLowerCase()+' de '+r.club+').');djFil(c,{date:c.fin,type:'dementi',...ligne,montant:0});continue;}
  // Vraie piste : conclue si elle tient encore (joueur au club, libre, garde de vente du vendeur, caisse, masse, place).
  const montant=p?nativeCalendrierMutations.indemnite(transferValue(p),p.salary,p.contractEnd??S.season,S.season,calR()):0;
  const salaire=p?nativeCalendrierMutations.plafonnerSalaire(Math.round(p.salary*(R.majorationSalaire||1)/100)*100,CONTRACT_MAX_WEEKLY_WAGE):0;
  if(!p||!b||b.id===S.club||s.id===S.club||calIAIndisponible(p.id,p)||venteGarde(p,s,departs.get(s.id)??null)||b.cash-montant<R.reserveAcheteur||!calIAPeutAcheter(b,salaire)){r.suite='sans-suite';continue;}
  const annees=Math.max(1,Math.min(p.age<=27?3:p.age<=30?2:1,typeof careerContractYears==='function'?careerContractYears(p)-1:3));
  const a=calIANouvelAccord(b,s,p,montant,salaire,annees);a.date=c.fin;
  if(Array.isArray(S.mondeTransferts)&&S.mondeTransferts[0]?.playerId===p.id)S.mondeTransferts[0].date=c.fin;
  r.suite='signe';djFil(c,{date:c.fin,type:'accord',...ligne,montant,rumeur:true});
 }
}
// Après chaque commande qui avance le calendrier (worker.cjs).
function djObserver(){
 if(!djMarque()||S.live)return false;
 const j=calJour(),fin=djFin();if(!j||!fin)return false;
 const c=djCourant();
 if(c){if(!c.clos&&j>c.fin){djClore(c,j);return true;}return false;}
 if(!nativeDernierJour.dernierJourDansCloture(j,'mutations',S.worldMode?.day!==undefined?1:7))return false;
 djOuvrir(j,fin);return true;
}
// Réponse du manager à une offre de dernière minute (sale_answer) : notée dans le fil.
function djApresReponse(p,r){
 const c=djCourant();if(!c||c.clos||!r||!r.saleAnswer||!p)return;
 const x=c.offres.find(o=>o.offerId===p.offerId);if(!x||x.etat!=='ouverte')return;
 if(p.action==='accept'){x.etat='acceptee';djFil(c,{type:'accepte',...djLigne(x)});}
 else if(p.action==='decline'){x.etat='refusee';djFil(c,{type:'refuse',...djLigne(x)});}
 else if(p.action==='counter'){const o=S.economy.offers.find(y=>y.id===x.offerId);if(o)x.montant=o.fee;else{x.etat='retiree';djFil(c,{type:'retiree',...djLigne(x)});}}
}
if(typeof venteRepondre==='function'){const djRepondreV1=venteRepondre;venteRepondre=function(p){const r=djRepondreV1.apply(this,arguments);djApresReponse(p,r);return r;};}
// Une offre du dernier jour n'est plus acceptable après la date limite (même avant la clôture, en cadence hebdomadaire).
if(typeof venteRaisonAccepter==='function'){const djRaisonV1=venteRaisonAccepter;venteRaisonAccepter=function(o){const j=calJour();if(o&&typeof o.dernierJour==='string'&&j&&j>o.dernierJour)return 'Cette offre n’est plus disponible.';return djRaisonV1.apply(this,arguments);};}
// ---- Vue (model.mutations.dernierJour) ----
const DJ_TITRES={'temps-fort':'TEMPS FORT',offre:'OFFRE',rumeur:'RUMEUR',accord:'ACCORD',accepte:'ACCORD',refuse:'REFUSÉE',expiree:'SANS RÉPONSE',retiree:'RETIRÉE',dementi:'DÉMENTI'};
function djTexte(x){
 const poste=String(x.poste||'').toUpperCase();
 switch(x.type){
  case 'temps-fort':return {titre:'Dernier jour des transferts',sous:'MINUIT'};
  case 'offre':return {titre:x.vers+' pour '+x.nom,sous:poste+' · '+String(x.de||'').toUpperCase()};
  case 'rumeur':return {titre:x.vers+' sur '+x.nom+' ?',sous:poste+' · '+String(x.de||'').toUpperCase()};
  case 'dementi':return {titre:x.vers+' dément pour '+x.nom,sous:poste+' · '+String(x.de||'').toUpperCase()};
  case 'accord':return {titre:x.de+' ↔ '+x.vers,sous:poste+' · '+String(x.nom||'').toUpperCase()};
  case 'accepte':return {titre:x.de+' ↔ '+x.vers,sous:poste+' · '+String(x.nom||'').toUpperCase()};
  default:return {titre:x.vers+' pour '+x.nom,sous:poste+' · '+String(x.de||'').toUpperCase()};
 }
}
function djVue(){
 if(!djMarque())return null;
 const j=calJour(),fin=djFin();if(!j||!fin)return null;
 const c=djCourant(),m=nativeDernierJour.echeances(j).find(x=>x.id==='mutations'),restants=m?m.restants:null;
 const echeances=nativeDernierJour.prochaines(j).filter(x=>x.id!=='mutations').map(x=>({id:x.id,libelle:x.libelle,fin:x.fin,restants:x.restants}));
 const base={available:true,today:j,fin,finLabel:calDateFr(fin),restants,etat:c?(c.clos?'clos':'dernier-jour'):m?m.palier:'ferme',echeances};
 if(!c)return {...base,offres:[],fil:[],bilan:null};
 const ventes=typeof venteVue==='function'?venteVue().offers:[];
 const offres=c.offres.map(x=>{const v=ventes.find(o=>o.id===x.offerId),p=player(x.playerId);
  return {offerId:x.offerId,playerId:x.playerId,nom:x.nom,poste:x.poste,age:p?p.age:null,contractEnd:p?p.contractEnd??null:null,clubId:x.clubId,club:x.club,montant:v?v.fee:x.montant,
   etat:x.etat==='ouverte'&&!v?'refusee':x.etat,accept:v?v.accept:{available:false,reason:''},echeance:c.fin};});
 // Accords conclus pendant la dernière semaine (clubs gérés, achats du club joué) ; ceux des rumeurs sont déjà au fil.
 const du=nativeCalendrierMutations.decaler(c.fin,-6),dejaVus=new Set(c.fil.filter(x=>x.type==='accord').map(x=>x.playerId));
 const ia=calIAListe('accordsIA').filter(a=>a.saison===S.season&&a.date>=du&&a.date<=c.fin&&!dejaVus.has(a.playerId))
  .map(a=>({id:'ia:'+a.id,date:a.date,type:'accord',playerId:a.playerId,nom:a.nom,poste:a.pos,de:a.vendeur,deId:a.vendeurId,vers:a.acheteur,versId:a.acheteurId,montant:a.montant,monClub:a.vendeurId===S.club||a.acheteurId===S.club}));
 const achats=(typeof venteEtat==='function'?venteEtat().accords:[]).filter(a=>a.sens==='achat'&&a.clubId===S.club&&a.conclu>=du&&a.conclu<=c.fin)
  .map(a=>({id:'achat:'+a.id,date:a.conclu,type:'accord',playerId:a.playerId,nom:a.joueur,poste:'',de:S.clubs[a.seller]?.name||a.vendeur||'',deId:a.seller,vers:club().name,versId:S.club,montant:a.fee,monClub:true}));
 const fil=[...c.fil,...ia,...achats].map((x,i)=>({...x,ordre:i})).sort((a,b)=>b.date.localeCompare(a.date)||b.ordre-a.ordre)
  .map(x=>({id:x.id,date:x.date,type:x.type,etiquette:DJ_TITRES[x.type]||'',...djTexte(x),montant:x.montant||0,monClub:!!x.monClub,filtre:x.type==='rumeur'||x.type==='dementi'?'rumeurs':x.type==='accord'||x.type==='accepte'?'accords':'autre',playerId:x.playerId??null,clubId:x.versId??null}));
 const accords=fil.filter(x=>x.filtre==='accords'&&x.date===c.fin).map(x=>({texte:x.titre,montant:x.montant,date:x.date}));
 return {...base,offres,fil,bilan:c.clos?nativeDernierJour.bilan(accords,{du:c.fin,au:c.fin}):null};
}
if(typeof calendrierVue==='function'){const djVueV1=calendrierVue;calendrierVue=function(){const v=djVueV1.apply(this,arguments);if(v&&v.available){const d=djVue();if(d)v.dernierJour=d;}return v;};}
// Courrier « transferts_dernier_jour » (club-mail.cjs), le jour de l'ouverture seulement. Lecture seule.
function djCourriers(s,d){
 const st=s&&s.dernierJourTransferts,c=st&&st.version===1?st.courant:null;
 if(!c||c.saison!==s.season||c.ouvert!==d)return [];
 const n=c.offres.length,vars={fin:calDateFr(c.fin),offres:n>1?'Deux offres sont tombées pour nos joueurs :':n===1?'Une offre est tombée pour un de nos joueurs :':'Personne n’a fait d’offre pour nos joueurs, mais les autres clubs s’agitent.',suite:n?'Sans réponse de notre part, '+(n>1?'ces offres tomberont':'cette offre tombera')+' d’elle'+(n>1?'s':'')+'-même'+(n>1?'s':'')+' à minuit.':''};
 c.offres.slice(0,2).forEach((x,i)=>{vars['offre_'+'ab'[i]]=x.club+' : '+nativeVenteJoueurs.euros(x.montant)+' pour '+x.nom;});
 for(const k of ['offre_a','offre_b'])vars[k]??='';
 return [{key:'dj:'+c.saison,vars}];
}
`;

module.exports = Object.freeze({ REGLAGES, isoValide, echeances, prochaines, finOuverte, palier, dernierJourDansCloture, offresDerniereMinute, rumeursDerniereMinute, bilan, achetable, peutAcheter, BRANCHEMENT });
