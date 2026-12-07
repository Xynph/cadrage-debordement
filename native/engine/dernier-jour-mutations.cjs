'use strict';
// Dernier jour des mutations (prompts/CADRAGE-dernier-jour-20261207.md) : compte à rebours des dates limites réelles,
// offres de dernière minute reçues par le club joué, rumeurs de dernière minute entre clubs gérés, bilan de la journée.
// Module PUR et NON BRANCHÉ (réglage actif=false) : aucune fonction n'est appelée par le jeu ; les carrières existantes se
// rejouent à l'identique. Aucun hasard hors des tirages déterministes (graine + saison + clé), aucune écriture d'état.
// Règle réelle (LNR, Livre 4 2026/2027, version consolidée au 1er juillet 2026) : période des mutations du 1er mai au
// 30 juin à minuit (7 juillet pour les clubs promus, relégués ou en match d'accession, art. 4020) ; joueurs supplémentaires
// jusqu'au 31 janvier (art. 4036) ; joueurs sans club du 15 juillet au 31 décembre (art. 4039) ; jokers médicaux jusqu'au
// 6 avril (art. 4044) ; prêts jusqu'au 6 avril (art. 4054).
const REGLAGES = require('./dernier-jour-mutations.json');
const CAL = require('./calendrier-mutations.cjs');
const VENTE = require('./vente-joueurs.cjs');

const hash = VENTE.hash;
const isoValide = j => typeof j === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(j);
const dans = (md, p) => p.debut <= p.fin ? md >= p.debut && md <= p.fin : md >= p.debut || md <= p.fin;
const jours = (a, b) => Math.round((Date.parse(b + 'T00:00:00Z') - Date.parse(a + 'T00:00:00Z')) / 86400000);
// Tirage déterministe dans [0, 1).
const tirage = (...cle) => hash(cle.join(':')) % 100000 / 100000;

// Date limite (AAAA-MM-JJ) d'une échéance ouverte ce jour-là, sinon null.
function finOuverte(jour, e, promu = false) {
  if (!isoValide(jour) || !e) return null;
  const fin = promu && e.finPromus ? e.finPromus : e.fin, md = jour.slice(5), an = Number(jour.slice(0, 4));
  if (!dans(md, { debut: e.debut, fin })) return null;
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
  const e = (R.echeances || []).find(x => x.id === id), fin = finOuverte(jour, e, promu);
  if (!fin) return null;
  const n = jours(jour, fin);
  return n >= 0 && n < Math.max(1, pas) ? fin : null;
}

// Joueur que personne ne peut acheter : contrat qui s'achève (pré-contrat seulement), retraite annoncée, déjà engagé.
const achetable = (p, saison) => p && !p.bloque && !p.retraiteAnnoncee && !p.engage && Number(p.contractEnd ?? saison) > saison;

// Offres de dernière minute reçues par le club joué. joueurs : [{id, nom, poste, valeur, salaire (hebdo), contractEnd,
// bloque?, retraiteAnnoncee?, engage?}] ; clubs : [{id, nom, caisse, besoins: {poste: 0..100}}] (clubs gérés, sans le club
// joué). Rend [{playerId, nom, poste, clubId, club, montant, echeance, echeanceLabel}] : au plus offres.max, un club et un
// joueur au plus une fois, montant plafonné aux salaires repris (calendrier-mutations.indemnite).
function offresDerniereMinute({ graine, saison, fin, joueurs = [], clubs = [] }, R = REGLAGES, RC = CAL.REGLAGES) {
  const O = R.offres;
  if (!O || !O.actives || !isoValide(fin)) return [];
  const candidats = joueurs.filter(p => achetable(p, saison)).sort((a, b) => b.valeur - a.valeur || String(a.id).localeCompare(String(b.id))).slice(0, O.candidats);
  const pris = new Set(), out = [];
  for (const p of candidats) {
    if (out.length >= O.max) break;
    if (tirage(graine, saison, 'dernier-jour', 'offre', p.id) >= O.chance) continue;
    const m = O.majoration[0] + tirage(graine, saison, 'dernier-jour', 'majoration', p.id) * (O.majoration[1] - O.majoration[0]);
    const montant = CAL.indemnite(Math.round(p.valeur * m / 1000) * 1000, p.salaire, p.contractEnd, saison, RC);
    const acheteurs = clubs.filter(c => !pris.has(c.id) && ((c.besoins || {})[p.poste] ?? 0) >= O.besoinMin && c.caisse - montant >= O.reserveAcheteur)
      .sort((a, b) => hash(graine + ':' + saison + ':dernier-jour:club:' + p.id + ':' + a.id) - hash(graine + ':' + saison + ':dernier-jour:club:' + p.id + ':' + b.id));
    const c = acheteurs[0];
    if (!c) continue;
    pris.add(c.id);
    out.push({ playerId: p.id, nom: p.nom, poste: p.poste, clubId: c.id, club: c.nom, montant, echeance: fin, echeanceLabel: VENTE.dateFr(fin) });
  }
  return out;
}

// Rumeurs de dernière minute entre clubs gérés. joueurs : [{id, nom, poste, clubId, club, valeur, contractEnd, ...}] ;
// clubs : comme ci-dessus. Rend [{playerId, nom, poste, clubId, club, interesseId, interesse, vraie, texte}] ; une rumeur
// « vraie » est une piste prioritaire pour les tours de marché du dernier jour, une fausse dément au bilan.
function rumeursDerniereMinute({ graine, saison, joueurs = [], clubs = [] }, R = REGLAGES) {
  const U = R.rumeurs;
  if (!U || !U.actives) return [];
  const candidats = joueurs.filter(p => achetable(p, saison)).sort((a, b) => b.valeur - a.valeur || String(a.id).localeCompare(String(b.id))).slice(0, U.candidats);
  const out = [], vus = new Set();
  for (const p of candidats) {
    if (out.length >= U.max) break;
    const interesses = clubs.filter(c => c.id !== p.clubId && !vus.has(c.id) && ((c.besoins || {})[p.poste] ?? 0) > 0)
      .sort((a, b) => hash(graine + ':' + saison + ':dernier-jour:rumeur:' + p.id + ':' + a.id) - hash(graine + ':' + saison + ':dernier-jour:rumeur:' + p.id + ':' + b.id));
    const c = interesses[0];
    if (!c) continue;
    vus.add(c.id);
    const vraie = tirage(graine, saison, 'dernier-jour', 'vraie', p.id) < U.tauxRealisation;
    out.push({ playerId: p.id, nom: p.nom, poste: p.poste, clubId: p.clubId, club: p.club, interesseId: c.id, interesse: c.nom, vraie,
      texte: c.nom + ' tente un dernier coup pour ' + p.nom + ' (' + p.poste + ', ' + p.club + ').' });
  }
  return out;
}

// Bilan du dernier jour : accords [{texte, montant, date}] conclus ce jour-là (ou dans la clôture qui le contient).
function bilan(accords = [], { du = null, au = null } = {}) {
  const liste = accords.filter(a => (!du || a.date >= du) && (!au || a.date <= au));
  const top = [...liste].sort((a, b) => (b.montant || 0) - (a.montant || 0)).slice(0, 3);
  return { n: liste.length, total: liste.reduce((s, a) => s + (a.montant || 0), 0), top };
}

// Branchement prévu (à faire dans un chantier dédié, derrière un marqueur de journal, voir le cadrage) :
//  1. calSemaine (calendrier-mutations.cjs) : si actif et dernierJourDansCloture(jour), appeler offresDerniereMinute avec
//     l'effectif du club joué et les clubs gérés (besoins = mémoire des besoins), déposer les offres dans la liste des
//     offres reçues avec `expire: fin` (refus automatique à la clôture suivante) ;
//  2. rumeursDerniereMinute dans les « Échos du mercato » de la dernière semaine ; les vraies passent en tête des tours de
//     marché (toursDerniereSemaine) ; les fausses démentent au bilan (`calMercatoEtat`) ;
//  3. echeances(jour) pour le compte à rebours de l'écran Recrutement (maquettes A/B/C) ;
//  4. marqueur de journal : S.calendrierMutations.dernierJour = {version:1, saison} posé à la création (nouvelles
//     carrières seulement), comme les autres marqueurs de règle.
const BRANCHEMENT = 'non branché : voir prompts/CADRAGE-dernier-jour-20261207.md';

module.exports = Object.freeze({ REGLAGES, echeances, finOuverte, palier, dernierJourDansCloture, offresDerniereMinute, rumeursDerniereMinute, bilan, achetable, BRANCHEMENT });
