'use strict';
// « Précédemment… » (14/12/2026) : contenu de la ligne du Bureau affichée à la reprise d'une carrière.
// Dernier résultat du club et courriers à traiter.
//
// Module PUR, en lecture seule : il lit le modèle que l'interface a déjà (celui de `new_career` / `load`),
// n'écrit rien, n'ajoute aucun champ de sauvegarde (une ancienne carrière rechargée est identique au bit près),
// ne lit pas l'horloge et ne déplace aucune règle du moteur.
// Libellés : precedemment-textes.json. Affichage : native/godot/ui/immersive08/office_precedemment.gd.
//
// Ligne « Précédemment » du Bureau (décision de Léo, 14/12/2026, proposition A) : une seule ligne, jamais bloquante.
// `contenu` rend `{ afficher: false, raison: 'rien-a-dire' }` quand il n'y a ni résultat ni courrier à traiter
// (carrière toute neuve) ; sinon le dernier résultat et/ou les courriers à traiter, rien d'autre.
// Armer/effacer (au chargement, au premier « Continuer ») est l'affaire de l'interface : rien n'est écrit dans la carrière.
const TEXTES = require('./precedemment-textes.json');
const friseSaison = require('./frise-saison.cjs');

const tableau = v => (Array.isArray(v) ? v : []);
const nombre = v => (Number.isFinite(v) ? v : 0);
const gabarit = (modele, vars = {}) => String(modele).replace(/\{(\w+)\}/g, (_, k) => (k in vars ? vars[k] : '{' + k + '}'));

// Noms des clubs connus du modèle (calendrier du championnat + club du joueur) : l'historique ne porte que des ids.
function nomsDesClubs(model) {
  const noms = new Map();
  const ajoute = c => { if (c && c.id != null && c.name) noms.set(c.id, c.name); };
  ajoute(model.club);
  for (const rencontre of tableau(model.calendar)) { ajoute(rencontre && rencontre.home); ajoute(rencontre && rencontre.away); }
  ajoute(model.next && model.next.home); ajoute(model.next && model.next.away);
  return noms;
}

// Dernier match joué du club, lu sur le calendrier (le résultat y est posé dès le coup de sifflet final ; l'historique
// de la ligue, lui, ne se complète qu'à la clôture de la semaine) : le plus récent par date, à date égale le dernier de
// la liste. Les essais viennent de l'historique quand il les a déjà ; la compétition porte l'étape du Calendrier
// (« J1 », « Demi-finale »), jamais un code interne.
function dernierMatch(model, noms) {
  const id = model.club && model.club.id;
  let meilleur = null;
  tableau(model.calendar).forEach((f, rang) => {
    if (!f || !f.played || !f.home || !f.away || (f.home.id !== id && f.away.id !== id)) return;
    const s = f.score;
    if (!Array.isArray(s) || s.length < 2 || !Number.isFinite(+s[0]) || !Number.isFinite(+s[1])) return;
    if (!meilleur || String(f.date || '') >= String(meilleur.f.date || '')) meilleur = { f, rang };
  });
  if (!meilleur) return null;
  const { f } = meilleur, domicile = f.home.id === id, [pour, contre] = domicile ? [+f.score[0], +f.score[1]] : [+f.score[1], +f.score[0]];
  const adversaireId = domicile ? f.away.id : f.home.id;
  // Égalité en phase finale : le vainqueur nommé par le moteur (tirs au but) tranche.
  const issue = pour > contre ? 'victoire' : pour < contre ? 'defaite' : Number.isSafeInteger(f.winner) ? (f.winner === id ? 'victoire' : 'defaite') : 'nul';
  const h = tableau(model.history).find(x => x && x.fixtureId === f.id && Array.isArray(x.tries));
  const essais = h ? (h.pair[0] === id ? h.tries : [h.tries[1], h.tries[0]]) : null;
  const nom = typeof f.label === 'string' ? f.label.split(' · ')[0] : '';
  return {
    issue, domicile, adversaireId, adversaire: noms.get(adversaireId) || (domicile ? f.away : f.home).name || null,
    pour: nombre(pour), contre: nombre(contre), essaisPour: essais ? nombre(essais[0]) : null, essaisContre: essais ? nombre(essais[1]) : null,
    date: f.date || null, competition: nom ? nom + ' · ' + friseSaison.etape(f) : null,
  };
}

// Courriers qui attendent une RÉPONSE du manager (statut 'nouveau' du courrier du club, ui : « à traiter »). Ce n'est
// pas le « non lu » de la Réception (marques côté interface) : le libellé dit donc « à traiter ».
function courriersEnAttente(model) {
  const boite = model.clubLife && model.clubLife.clubMail;
  return boite ? tableau(boite.mails).filter(m => m && m.status === 'nouveau').length : 0;
}

// Le moteur rend toujours la structure pour une carrière avec club (`afficher` dit s'il y a quelque chose à montrer) :
// l'interface compte elle-même les courriers à traiter (le même compte que « N à répondre » du Bureau) et remplit `modeles`.
function contenu(model) {
  if (!model || !model.club || model.club.id == null) return { afficher: false, raison: 'rien-a-dire' };
  const noms = nomsDesClubs(model), dernier = dernierMatch(model, noms);
  const attente = [];
  const courriers = courriersEnAttente(model);
  if (courriers > 0) attente.push({ type: 'courrier', n: courriers });
  const lignes = attente.map(a => ({ ...a, texte: texteAttente(a) }));
  return {
    afficher: !!dernier || attente.length > 0, titre: TEXTES.titre,
    dernier: dernier && { ...dernier, resultat: TEXTES.resultat[dernier.issue], texte: texteResultat(dernier), score: dernier.pour + ' – ' + dernier.contre, essaisTexte: texteEssais(dernier) },
    attente: lignes,
    modeles: { courrier: TEXTES.attente.courrier },
  };
}

function texteResultat(d) {
  if (!d.adversaire) return null;
  return gabarit(TEXTES.ligne_resultat, { resultat: TEXTES.resultat[d.issue], lieu: TEXTES.lieu[d.domicile ? 'domicile' : 'exterieur'], adversaire: d.adversaire, score: d.pour + ' à ' + d.contre });
}

function texteEssais(d) {
  if (d.essaisPour == null || d.essaisContre == null) return null;
  return gabarit(TEXTES.essais, { pour: d.essaisPour, mot: d.essaisPour > 1 ? TEXTES.essai.plusieurs : TEXTES.essai.un, contre: d.essaisContre });
}

function texteAttente(a) {
  const T = TEXTES.attente;
  if (a.type === 'courrier') return gabarit(a.n === 1 ? T.courrier.un : T.courrier.plusieurs, { n: a.n });
  return null;
}

module.exports = { contenu, dernierMatch, courriersEnAttente, TEXTES };
