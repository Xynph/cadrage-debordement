'use strict';
// « Précédemment… » (14/12/2026) : contenu de la ligne du Bureau affichée à la reprise d'une carrière.
// Dernier résultat du club (les courriers à traiter sont comptés par l'interface, voir plus bas).
//
// Module PUR, en lecture seule : il lit le modèle que l'interface a déjà (celui de `new_career` / `load`),
// n'écrit rien, n'ajoute aucun champ de sauvegarde (une ancienne carrière rechargée est identique au bit près),
// ne lit pas l'horloge et ne déplace aucune règle du moteur.
// Libellés : precedemment-textes.json. Affichage : native/godot/ui/immersive08/office_precedemment.gd.
//
// Ligne « Précédemment » du Bureau (décision de Léo, 14/12/2026, proposition A) : une seule ligne, jamais bloquante.
// `contenu` rend `afficher: false` quand le club n'a joué aucun match (carrière toute neuve), sans club `raison: 'rien-a-dire'`.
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
function dernierMatch(model, noms, enAttente) {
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
  // Semaine pas close : l'historique n'a pas encore le match ; ses essais sont dans le match terminé que le moteur garde (`enAttente`).
  const direct = !h && enAttente && Array.isArray(enAttente.pair) && Array.isArray(enAttente.tries) && enAttente.pair[0] === f.home.id && enAttente.pair[1] === f.away.id
    && Array.isArray(enAttente.score) && enAttente.score[0] === +f.score[0] && enAttente.score[1] === +f.score[1] ? enAttente : null;
  const essais = h ? (h.pair[0] === id ? h.tries : [h.tries[1], h.tries[0]]) : direct ? (f.home.id === id ? direct.tries : [direct.tries[1], direct.tries[0]]) : null;
  const nom = typeof f.label === 'string' ? f.label.split(' · ')[0] : '';
  return {
    issue, domicile, adversaireId, adversaire: noms.get(adversaireId) || (domicile ? f.away : f.home).name || null,
    pour: nombre(pour), contre: nombre(contre), essaisPour: essais ? nombre(essais[0]) : null, essaisContre: essais ? nombre(essais[1]) : null,
    date: f.date || null, competition: nom ? nom + ' · ' + friseSaison.etape(f) : null,
  };
}

// Le moteur rend toujours la structure pour une carrière avec club : le dernier résultat et les mots des courriers. Le compte de
// courriers à traiter est celui du bloc Messages du Bureau (« N à répondre ») : l'interface le fait elle-même, avec `modeles`
// (le moteur n'a pas encore la boîte du club au moment où il attache ce contenu).
function contenu(model, enAttente = null) {
  if (!model || !model.club || model.club.id == null) return { afficher: false, raison: 'rien-a-dire' };
  const noms = nomsDesClubs(model), dernier = dernierMatch(model, noms, enAttente);
  return {
    afficher: !!dernier, titre: TEXTES.titre,
    dernier: dernier && { ...dernier, resultat: TEXTES.resultat[dernier.issue], texte: texteResultat(dernier), score: dernier.pour + ' – ' + dernier.contre, essaisTexte: texteEssais(dernier) },
    modeles: { courrier: TEXTES.attente.courrier },
    bouge: ceQuiABouge(model),
  };
}

// « Ce qui a bougé » (progrès visibles, 19/12/2026) : ce que la semaine a changé chez NOS joueurs, lu sur le modèle rendu
// (caps de lettre posés par caps-joueurs.cjs, blessures de moins de sept jours). Trois lignes au plus, les plus nettes
// d'abord ; jamais un chiffre, jamais un adversaire, rien d'écrit. Vide = rien à dire.
const JOURS_BLESSURE = 7;
function ceQuiABouge(model) {
  const squad = tableau(model.squad).filter(p => p && p.name);
  const aujourdhui = model.meta && model.meta.calendarToday;
  const lignes = [];
  for (const p of squad) {
    const c = p.cap;
    if (c && (c.sens === 1 || c.sens === -1)) lignes.push({ genre: c.sens === 1 ? 'progres' : 'recul', joueur: p.name, id: p.id, poids: 100 * (c.sens === 1 ? 2 : 1) + nombre(c.crans) });
    else if (nombre(p.injury) > 0 && typeof p.injuryDate === 'string' && typeof aujourdhui === 'string') {
      const jours = (Date.parse(aujourdhui + 'T00:00:00Z') - Date.parse(p.injuryDate + 'T00:00:00Z')) / 86400000;
      if (jours >= 0 && jours < JOURS_BLESSURE) lignes.push({ genre: 'blessure', joueur: p.name, id: p.id, poids: 150 });
    }
  }
  lignes.sort((a, b) => b.poids - a.poids || (String(a.id) < String(b.id) ? -1 : 1));
  return lignes.slice(0, 3).map(l => ({ genre: l.genre, id: l.id, texte: gabarit(TEXTES.bouge[l.genre], { joueur: l.joueur }) }));
}

function texteResultat(d) {
  if (!d.adversaire) return null;
  return gabarit(TEXTES.ligne_resultat, { resultat: TEXTES.resultat[d.issue], lieu: TEXTES.lieu[d.domicile ? 'domicile' : 'exterieur'], adversaire: d.adversaire, score: d.pour + ' à ' + d.contre });
}

function texteEssais(d) {
  if (d.essaisPour == null || d.essaisContre == null) return null;
  return gabarit(TEXTES.essais, { pour: d.essaisPour, mot: d.essaisPour > 1 ? TEXTES.essai.plusieurs : TEXTES.essai.un, contre: d.essaisContre });
}

module.exports = { contenu, dernierMatch, ceQuiABouge, TEXTES };
