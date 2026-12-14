'use strict';
// « Précédemment… » (14/12/2026) : contenu de la carte courte proposée à la reprise d'une carrière existante.
// Dernier résultat du club, ce qui attend (courrier, décision, match), un seul bouton « Continuer ».
//
// Module PUR, en lecture seule : il lit le modèle que l'interface a déjà (celui de `new_career` / `load`),
// n'écrit rien, n'ajoute aucun champ de sauvegarde (une ancienne carrière rechargée est identique au bit près),
// ne lit pas l'horloge (le jour vient de `meta.calendarToday`) et ne déplace aucune règle du moteur.
// L'affichage n'est PAS branché : maquettes dans docs/maquettes/precedemment/. Libellés : precedemment-textes.json.
//
// Quand la carte ne doit pas apparaître, `contenu` rend `{ afficher: false, raison }` :
//  - 'premiere-partie' : Gabi accueille déjà le joueur (guide/gabi_vestiaire.gd) ;
//  - 'action-obligatoire' : un courrier obligatoire barre déjà le chemin (bouton rouge « ACTION À FAIRE ») : on
//    n'empile pas un second écran par-dessus ;
//  - 'rien-a-dire' : ni résultat ni rendez-vous (carrière sans club, saison pas commencée, sélectionneur seul).
// La carte n'est jamais bloquante : `passable` est toujours vrai (Échap, clic ailleurs, bouton ou manette).
const TEXTES = require('./precedemment-textes.json');

const MAX_ATTENTES = 3;

const tableau = v => (Array.isArray(v) ? v : []);
const nombre = v => (Number.isFinite(v) ? v : 0);
const gabarit = (modele, vars = {}) => String(modele).replace(/\{(\w+)\}/g, (_, k) => (k in vars ? vars[k] : '{' + k + '}'));

// Jours entre deux dates ISO (AAAA-MM-JJ) : calcul UTC, sans horloge ni fuseau.
function joursEntre(debut, fin) {
  const a = Date.parse(String(debut) + 'T00:00:00Z'), b = Date.parse(String(fin) + 'T00:00:00Z');
  return Number.isFinite(a) && Number.isFinite(b) ? Math.round((b - a) / 86400000) : null;
}

// Noms des clubs connus du modèle (calendrier du championnat + club du joueur) : l'historique ne porte que des ids.
function nomsDesClubs(model) {
  const noms = new Map();
  const ajoute = c => { if (c && c.id != null && c.name) noms.set(c.id, c.name); };
  ajoute(model.club);
  for (const rencontre of tableau(model.calendar)) { ajoute(rencontre && rencontre.home); ajoute(rencontre && rencontre.away); }
  ajoute(model.next && model.next.home); ajoute(model.next && model.next.away);
  return noms;
}

// Dernier match terminé du club : le plus récent par date, à date égale le dernier de la liste (ordre de jeu).
function dernierMatch(model, noms) {
  const id = model.club && model.club.id;
  let meilleur = null;
  tableau(model.history).forEach((h, rang) => {
    if (!h || !Array.isArray(h.pair) || !Array.isArray(h.score) || !h.pair.includes(id)) return;
    if (!meilleur || String(h.date || '') >= String(meilleur.h.date || '')) meilleur = { h, rang };
  });
  if (!meilleur) return null;
  const { h } = meilleur, domicile = h.pair[0] === id, [pour, contre] = domicile ? h.score : [h.score[1], h.score[0]];
  const adversaireId = domicile ? h.pair[1] : h.pair[0];
  const issue = pour > contre ? 'victoire' : pour < contre ? 'defaite' : 'nul';
  const essais = Array.isArray(h.tries) ? (domicile ? h.tries : [h.tries[1], h.tries[0]]) : null;
  const rencontre = tableau(model.calendar).find(c => c && c.id === h.fixtureId);
  return {
    issue, domicile, adversaireId, adversaire: noms.get(adversaireId) || null,
    pour: nombre(pour), contre: nombre(contre), essaisPour: essais ? nombre(essais[0]) : null, essaisContre: essais ? nombre(essais[1]) : null,
    date: h.date || null, competition: rencontre ? rencontre.label : null,
  };
}

// Prochain rendez-vous sportif du club : `model.next`, avec le nombre de jours depuis `meta.calendarToday`.
function prochainMatch(model, noms) {
  const id = model.club && model.club.id, n = model.next;
  if (!n || !Array.isArray(n.pair) || !n.pair.includes(id)) return null;
  const domicile = n.pair[0] === id, adversaireId = domicile ? n.pair[1] : n.pair[0];
  const adversaire = (domicile ? n.away : n.home) || {};
  const jours = joursEntre(model.meta && model.meta.calendarToday, n.date);
  return { adversaireId, adversaire: adversaire.name || noms.get(adversaireId) || null, domicile, date: n.date || null, jours: jours == null ? null : Math.max(0, jours), competition: n.label || null };
}

// Actions OBLIGATOIRES lues dans le moteur (rendez-vous du club, décisions de préparation dues). L'interface connaît
// aussi le courrier obligatoire de sélection (ui/action_obligatoire.gd) : elle passe alors `options.actionsObligatoires`.
function obligatoires(model, options) {
  if (Number.isFinite(options.actionsObligatoires)) return Math.max(0, options.actionsObligatoires);
  const vie = model.clubLife || {}, reunions = vie.clubMeetings || {};
  const scene = reunions.scene && !reunions.scene.completed ? 1 : 0;
  return scene + tableau(reunions.queue).length + tableau(vie.reprise && vie.reprise.due).length;
}

function contenu(model, options = {}) {
  if (options.premierePartie) return { afficher: false, raison: 'premiere-partie' };
  if (!model || !model.club || model.club.id == null) return { afficher: false, raison: 'rien-a-dire' };
  if (obligatoires(model, options) > 0) return { afficher: false, raison: 'action-obligatoire' };
  const noms = nomsDesClubs(model), dernier = dernierMatch(model, noms), prochain = prochainMatch(model, noms);
  const attente = [];
  const courriers = nombre(model.clubLife && model.clubLife.clubMail && model.clubLife.clubMail.attente);
  if (courriers > 0) attente.push({ type: 'courrier', n: courriers });
  if (prochain) attente.push({ type: 'match', ...prochain });
  if (!dernier && attente.length === 0) return { afficher: false, raison: 'rien-a-dire' };
  attente.sort((a, b) => (a.type === 'match' ? 0 : 1) - (b.type === 'match' ? 0 : 1)); // le match d'abord
  const lignes = attente.slice(0, MAX_ATTENTES).map(a => ({ ...a, texte: texteAttente(a) }));
  return {
    afficher: true, passable: true, bloquant: false, titre: TEXTES.titre, bouton: TEXTES.bouton, passer: TEXTES.passer,
    dernier: dernier && { ...dernier, texte: texteResultat(dernier), score: dernier.pour + ' – ' + dernier.contre },
    attente: lignes,
  };
}

function texteResultat(d) {
  if (!d.adversaire) return null;
  return gabarit(TEXTES.ligne_resultat, { resultat: TEXTES.resultat[d.issue], lieu: TEXTES.lieu[d.domicile ? 'domicile' : 'exterieur'], adversaire: d.adversaire, score: d.pour + ' à ' + d.contre });
}

function texteAttente(a) {
  const T = TEXTES.attente;
  if (a.type === 'courrier') return gabarit(a.n === 1 ? T.courrier.un : T.courrier.plusieurs, { n: a.n });
  if (a.type === 'match') {
    if (!a.adversaire) return null;
    return gabarit(a.jours === 0 ? T.match.aujourdhui : a.jours === 1 ? T.match.demain : T.match.bientot, { adversaire: a.adversaire, n: a.jours });
  }
  return null;
}

module.exports = { contenu, joursEntre, dernierMatch, prochainMatch, obligatoires, TEXTES };
