'use strict';
// « Précédemment… » (14/12/2026) : contenu de la carte courte proposée à la reprise d'une carrière existante.
// Dernier résultat du club, ce qui attend (courriers à traiter), un seul bouton « Continuer ».
//
// Module PUR, en lecture seule : il lit le modèle que l'interface a déjà (celui de `new_career` / `load`),
// n'écrit rien, n'ajoute aucun champ de sauvegarde (une ancienne carrière rechargée est identique au bit près),
// ne lit pas l'horloge et ne déplace aucune règle du moteur.
// L'affichage n'est PAS branché : maquettes dans docs/maquettes/precedemment/. Libellés : precedemment-textes.json.
//
// Quand la carte ne doit pas apparaître, `contenu` rend `{ afficher: false, raison }` :
//  - 'premiere-partie' : Gabi accueille déjà le joueur (guide/gabi_vestiaire.gd) ;
//  - 'action-obligatoire' : un courrier obligatoire barre déjà le chemin (bouton rouge « ACTION À FAIRE ») : on
//    n'empile pas un second écran par-dessus ;
//  - 'actions-obligatoires-inconnues' : l'interface n'a pas fourni `options.actionsObligatoires` (voir plus bas) ;
//  - 'rien-a-dire' : ni résultat ni courrier à traiter (carrière sans club, saison pas commencée).
// Le prochain match n'est pas repris : le Bureau (compte à rebours) et Gabi le disent déjà.
// La carte n'est jamais bloquante : `passable` est toujours vrai (Échap, clic ailleurs, bouton ou manette).
const TEXTES = require('./precedemment-textes.json');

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

// Actions OBLIGATOIRES : seule l'interface les connaît toutes (ui/action_obligatoire.gd : rendez-vous, sélection,
// conférence, conversation, imprévu, doublon, dernier jour, courrier à trancher). Elle passe donc, OBLIGATOIREMENT,
// `options.actionsObligatoires` (= `ActionObligatoire.en_attente(model).size()`). Sans ce nombre, le module ne devine
// pas : pas de carte (jamais empilée sur le bouton rouge « ACTION À FAIRE »).
// Courriers qui attendent une RÉPONSE du manager (statut 'nouveau' du courrier du club, ui : « à traiter »). Ce n'est
// pas le « non lu » de la Réception (marques côté interface) : le libellé dit donc « à traiter ».
function courriersEnAttente(model) {
  const boite = model.clubLife && model.clubLife.clubMail;
  return boite ? tableau(boite.mails).filter(m => m && m.status === 'nouveau').length : 0;
}

function contenu(model, options = {}) {
  if (options.premierePartie) return { afficher: false, raison: 'premiere-partie' };
  if (!model || !model.club || model.club.id == null) return { afficher: false, raison: 'rien-a-dire' };
  if (!Number.isFinite(options.actionsObligatoires)) return { afficher: false, raison: 'actions-obligatoires-inconnues' };
  if (options.actionsObligatoires > 0) return { afficher: false, raison: 'action-obligatoire' };
  const noms = nomsDesClubs(model), dernier = dernierMatch(model, noms);
  const attente = [];
  const courriers = courriersEnAttente(model);
  if (courriers > 0) attente.push({ type: 'courrier', n: courriers });
  if (!dernier && attente.length === 0) return { afficher: false, raison: 'rien-a-dire' };
  const lignes = attente.map(a => ({ ...a, texte: texteAttente(a) }));
  return {
    afficher: true, passable: true, bloquant: false, titre: TEXTES.titre, bouton: TEXTES.bouton, passer: TEXTES.passer,
    dernier: dernier && { ...dernier, texte: texteResultat(dernier), score: dernier.pour + ' – ' + dernier.contre, essaisTexte: texteEssais(dernier) },
    attente: lignes,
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
