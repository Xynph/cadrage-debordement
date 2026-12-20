'use strict';
// « Ce soir » (19/12/2026) : le moment de fin de journée après un match officiel, une fois le résultat validé et la
// partie sauvegardée. Une phrase de Gabi selon le résultat (victoire, large victoire, victoire serrée, série, nul,
// défaite apaisante…), le prochain adversaire « chargé » par ce qui vient de se passer (phase finale, derby, revanche,
// voisin de classement, série en jeu), la marque « Sauvegardé » et deux sorties : continuer ou s'arrêter.
//
// Module PUR, en lecture seule : il lit le modèle que l'interface a déjà, n'écrit rien (aucun champ de sauvegarde),
// ne lit pas l'horloge ni le hasard : le choix de la phrase est déterministe (empreinte du match) et la variante du
// match précédent est écartée pour ne jamais redire deux fois la même phrase de suite. Aucun chiffre caché : seuls
// des faits publics (score, série, classement voisin) servent à choisir. Mots : ce-soir-textes.json.
const TEXTES = require('./ce-soir-textes.json');

const ECART_LARGE = 20; // points d'écart : « large »
const ECART_SERRE = 5;  // points d'écart au plus : « serré »
const SERIE_VICTOIRES = 3;
const SERIE_DEFAITES = 2;

const tableau = v => (Array.isArray(v) ? v : []);
const gabarit = (modele, vars = {}) => String(modele).replace(/\{(\w+)\}/g, (_, k) => (k in vars ? vars[k] : '{' + k + '}'));
const empreinte = texte => { let h = 2166136261; for (const c of String(texte)) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619) >>> 0; } return h >>> 0; };
const motNombre = n => TEXTES.mots_nombre[n] ?? String(n);
const majuscule = s => s.charAt(0).toUpperCase() + s.slice(1);

// Matchs joués du club, du plus ancien au plus récent (le résultat est posé au calendrier dès le coup de sifflet final).
function matchsJoues(model) {
  const id = model.club && model.club.id, sortie = [];
  tableau(model.calendar).forEach((f, rang) => {
    if (!f || !f.played || !f.home || !f.away || (f.home.id !== id && f.away.id !== id)) return;
    const s = f.score;
    if (!Array.isArray(s) || s.length < 2 || !Number.isFinite(+s[0]) || !Number.isFinite(+s[1])) return;
    const domicile = f.home.id === id, pour = domicile ? +s[0] : +s[1], contre = domicile ? +s[1] : +s[0];
    const issue = pour > contre ? 'victoire' : pour < contre ? 'defaite' : Number.isSafeInteger(f.winner) ? (f.winner === id ? 'victoire' : 'defaite') : 'nul';
    const adversaire = domicile ? f.away : f.home;
    sortie.push({ rang, fixtureId: f.id ?? null, date: String(f.date || ''), issue, pour, contre, domicile, adversaireId: adversaire.id, adversaire: adversaire.name || null });
  });
  return sortie.sort((a, b) => (a.date < b.date ? -1 : a.date > b.date ? 1 : a.rang - b.rang));
}

// Série en cours au moment du match d'index `i` (inclus) : victoires de suite ou défaites de suite.
function serieA(matchs, i) {
  const dernier = matchs[i].issue;
  if (dernier === 'nul') return { sorte: null, n: 0 };
  let n = 0;
  for (let k = i; k >= 0 && matchs[k].issue === dernier; k--) n++;
  return { sorte: dernier === 'victoire' ? 'victoires' : 'defaites', n };
}

// Nature de la phrase de Gabi : l'écart d'abord pour les extrêmes, puis la série, puis le cas ordinaire.
function bassin(matchs, i) {
  const m = matchs[i], ecart = Math.abs(m.pour - m.contre), serie = serieA(matchs, i);
  if (m.issue === 'nul') return { cle: 'nul', serie };
  const gagne = m.issue === 'victoire', base = gagne ? 'victoire' : 'defaite';
  if (serie.sorte === (gagne ? 'victoires' : 'defaites') && serie.n >= (gagne ? SERIE_VICTOIRES : SERIE_DEFAITES)) return { cle: base + '_serie', serie };
  if (ecart >= ECART_LARGE) return { cle: base + '_large', serie };
  if (ecart <= ECART_SERRE) return { cle: base + '_serree', serie };
  return { cle: base, serie };
}

function indexVariante(cle, matchs, i) {
  const liste = TEXTES.gabi[cle], m = matchs[i];
  let idx = empreinte(cle + '|' + (m.fixtureId ?? m.date) + '|' + m.adversaireId) % liste.length;
  // Jamais la même phrase deux fois de suite : si le match précédent tombait dans le même bassin sur la même variante, on avance.
  if (i > 0) {
    const avant = bassin(matchs, i - 1);
    if (avant.cle === cle) {
      const p = matchs[i - 1];
      const idxAvant = empreinte(cle + '|' + (p.fixtureId ?? p.date) + '|' + p.adversaireId) % liste.length;
      if (idxAvant === idx) idx = (idx + 1) % liste.length;
    }
  }
  return idx;
}

function jourLisible(date) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(date || ''));
  if (!m) return null;
  const d = new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
  return TEXTES.jours[d.getUTCDay()] + ' ' + (+m[3]) + ' ' + TEXTES.mois[+m[2] - 1];
}

// Le prochain match : celui que le moteur annonce (model.next), sinon le premier non joué du calendrier après le dernier joué.
function prochain(model, dernierJoue) {
  const id = model.club.id, n = model.next;
  if (n && n.home && n.away && (n.home.id === id || n.away.id === id) && String(n.date || '') > dernierJoue.date) return n;
  const f = tableau(model.calendar).find(x => x && !x.played && x.home && x.away && (x.home.id === id || x.away.id === id) && String(x.date || '') > dernierJoue.date);
  return f || null;
}

// Le classement ne bouge qu'à la clôture de la journée : juste après le match, il n'a pas encore compté ce match.
// Un voisin de classement n'est annoncé que si la ligne du club a déjà ses matchs joués.
function classementAJour(model, matchs) {
  const rows = Array.isArray(model.league) ? model.league : [];
  const moi = rows.find(r => r && r.id === model.club.id);
  return !!moi && Number(moi.played) >= matchs.length;
}

// Ce qui charge le prochain match, par ordre d'importance : une seule étiquette principale, une seconde si elle ajoute.
function charges(model, matchs, i, suivant, serie) {
  const id = model.club.id, adv = suivant.home.id === id ? suivant.away : suivant.home, tags = [];
  const phase = String(suivant.phase || '');
  if (phase && phase !== 'league' && phase !== 'pool') tags.push('phase');
  if (suivant.derby) tags.push('derby');
  const dejaVus = matchs.filter(m => m.adversaireId === adv.id);
  if (dejaVus.some(m => m.issue === 'defaite')) tags.push('revanche');
  const monRang = Number(model.club.rank), rangAdv = Number(adv.rank);
  if (classementAJour(model, matchs) && Number.isFinite(monRang) && Number.isFinite(rangAdv) && monRang > 0 && rangAdv > 0 && Math.abs(monRang - rangAdv) === 1) tags.push(rangAdv < monRang ? 'devant' : 'derriere');
  if (serie.sorte === 'victoires' && serie.n >= 2) tags.push('serie_victoires');
  if (serie.sorte === 'defaites' && serie.n >= SERIE_DEFAITES) tags.push('serie_defaites');
  return { adv, tags };
}

function contenu(model) {
  if (!model || !model.club || model.club.id == null) return { afficher: false, raison: 'rien-a-dire' };
  const matchs = matchsJoues(model);
  if (!matchs.length) return { afficher: false, raison: 'aucun-match' };
  const i = matchs.length - 1, m = matchs[i], { cle, serie } = bassin(matchs, i), idx = indexVariante(cle, matchs, i);
  const ecart = Math.abs(m.pour - m.contre);
  const gabi = { cle: cle + ':' + idx, texte: gabarit(TEXTES.gabi[cle][idx], { serie_mot: majuscule(motNombre(serie.n)) }) };
  const suivant = prochain(model, m);
  let prochainMatch = null;
  if (suivant) {
    const { adv, tags } = charges(model, matchs, i, suivant, serie);
    const principale = tags[0] || 'neutre', liste = TEXTES.prochain[principale];
    const j = empreinte(principale + '|' + (suivant.id ?? suivant.date) + '|' + adv.id) % liste.length;
    const jour = jourLisible(suivant.date);
    prochainMatch = {
      adversaireId: adv.id, adversaire: adv.name || null, domicile: suivant.home.id === model.club.id, date: suivant.date || null, jour, charge: tags, etiquettes: tags.slice(0, 2).map(t => TEXTES.etiquettes[t]),
      texte: adv.name && jour ? majuscule(gabarit(liste[j], { adversaire: adv.name, jour })) : null,
    };
  }
  return {
    afficher: true, titre: TEXTES.titre,
    resultat: { issue: m.issue, pour: m.pour, contre: m.contre, adversaire: m.adversaire, date: m.date, domicile: m.domicile, ecart: ecart >= ECART_LARGE ? 'large' : ecart <= ECART_SERRE && m.issue !== 'nul' ? 'serre' : 'normal' },
    serie: { sorte: serie.sorte, n: serie.n },
    gabi, prochain: prochainMatch,
    sauvegarde: TEXTES.sauvegarde, libelles: { continuer: TEXTES.continuer, arreter: TEXTES.arreter, bloc_match: TEXTES.bloc_match, bloc_joueurs: TEXTES.bloc_joueurs, bloc_ensuite: TEXTES.bloc_ensuite, bloc_calendrier: TEXTES.bloc_calendrier, col_joueur: TEXTES.col_joueur, col_poste: TEXTES.col_poste, col_note: TEXTES.col_note, domicile: TEXTES.domicile, exterieur: TEXTES.exterieur },
  };
}

module.exports = { contenu, matchsJoues, bassin, TEXTES, ECART_LARGE, ECART_SERRE };
