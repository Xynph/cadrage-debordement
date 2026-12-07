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
  if (!c.besoins || typeof c.besoins !== 'object') throw new TypeError('club ' + JSON.stringify(c.id) + ' : besoins attendus');
}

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
    const c = clubs.filter(c => !pris.has(c.id) && (c.besoins[p.poste] ?? 0) >= O.besoinMin && peutAcheter(c, p, montant, O.reserveAcheteur))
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
    const c = clubs.filter(c => c.id !== p.clubId && !vus.has(c.id) && (c.besoins[p.poste] ?? 0) >= U.besoinMin).sort(ordre(graine, saison, 'rumeur', p.id))[0];
    if (!c) continue;
    vus.add(c.id);
    const vraie = tirage(graine, saison, 'dernier-jour', 'vraie', p.id) < U.tauxRealisation && peutAcheter(c, p, montantDe(p, saison, RC), U.reserveAcheteur);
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

// Branchement prévu (chantier dédié, derrière un marqueur de journal, voir le cadrage) :
//  1. calSemaine (calendrier-mutations.cjs) : si actif et dernierJourDansCloture(jour), offresDerniereMinute avec l'effectif
//     du club joué (vendable = venteGarde(p) === '') et les clubs gérés (caisse, masse et limite de la saison suivante,
//     places = calIASuivante, besoins = mémoire des besoins) ; offres déposées avec `expire: fin` ;
//  2. rumeursDerniereMinute dans les « Échos du mercato » de la dernière semaine ; vraies en tête des tours de marché ;
//  3. echeances(jour) pour le compte à rebours de l'écran Recrutement ;
//  4. marqueur de journal S.calendrierMutations.dernierJour = {version:1} posé à la création (nouvelles carrières).
const BRANCHEMENT = 'non branché';

module.exports = Object.freeze({ REGLAGES, isoValide, echeances, finOuverte, palier, dernierJourDansCloture, offresDerniereMinute, rumeursDerniereMinute, bilan, achetable, peutAcheter, BRANCHEMENT });
