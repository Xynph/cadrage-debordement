'use strict';
// Écran Club > Histoire > Anciens et recrues (07/12/2026, maquette C « Que sont-ils devenus ») : saison par saison, joueurs
// arrivés (temps de jeu, coût, Niveau) et partis (où ils sont aujourd'hui, Niveau connu, retraite), solde des transferts et
// verdicts. Contrat : docs/devenus-contrat.md (champ `model.devenusClub`).
//
// Fonction pure (aucune écriture, aucun tirage) sur la projection clubLife.memoireJoueurs (memoire-joueurs.cjs). Rien
// d'inventé : ce que le club n'a pas enregistré vaut null ; un Niveau d'un joueur des autres clubs n'est jamais que
// l'estimation du staff (milieu de sa dernière fourchette observée), jamais la vraie valeur.
const { seasonLabel } = require('./club-palmares.cjs');

const ANNEE_CARRIERE = 2026; // saison 1 = 2026-27 (année de fin 2027)
const MINUTES_MATCH = 80;
// Verdicts d'une recrue (temps de jeu pour le club depuis son arrivée, au moins une saison terminée au club) :
const BONNE_PIOCHE = 70; // ≥ 70 % : bonne pioche
const RATE = 25; //          < 25 % : raté ; entre les deux : correct
const XV = 15; // joueur parti « regretté » : Niveau connu au moins égal au 15e Niveau de l'effectif actuel

const array = x => Array.isArray(x) ? x : [];
const entier = x => Number.isSafeInteger(x) ? x : null;
const libelle = saison => seasonLabel(ANNEE_CARRIERE + saison);

function joueur(id, fiche) {
  const f = fiche || [];
  const out = { id, nom: f[0] || null, poste: f[1] ?? null, age: entier(f[2]) };
  if (f[3]) out.appearanceId = f[3];
  if (f[4]) out.appearanceBankVersion = f[4];
  if (f[5]) out.nationCode = f[5];
  return out;
}

// Temps de jeu (%) d'un joueur pour le club, des saisons `de` à `a` comprises ; saisons terminées seulement si `finies`.
function tempsDeJeu(saisons, id, de, a, enCours, finies) {
  let minutes = 0, dispo = 0, terminees = 0;
  for (const [saison, matchs, joueurs] of saisons) {
    if (saison < de || saison > a || (finies && saison === enCours)) continue;
    const j = joueurs.find(x => x[0] === id);
    if (!j) continue;
    minutes += j[1]; dispo += matchs * MINUTES_MATCH;
    if (saison !== enCours) terminees++;
  }
  return { pourcent: dispo > 0 ? Math.min(100, Math.round(minutes * 100 / dispo)) : null, terminees };
}

/**
 * @param {object} p
 * @param {object} p.releve  clubLife.memoireJoueurs (memoire-joueurs.cjs) ou null
 * @param {function} [p.nomClub] index de club du Monde → nom, sinon null
 * @returns {object|null} model.devenusClub
 */
function build({ releve = null, nomClub = () => null } = {}) {
  if (!releve || !Number.isSafeInteger(releve.club)) return null;
  const fiches = new Map(array(releve.fiches).map(f => [f[0], f.slice(1)]));
  const effectif = new Map(array(releve.effectif).map(e => [e[0], e]));
  // Prêtés par le club : toujours au club.
  const pretes = new Set(array(releve.pretes)), niveauxPretes = new Map(array(releve.pretesNiveaux));
  const ici = id => effectif.has(id) || pretes.has(id);
  const niveauDe = id => effectif.has(id) ? effectif.get(id)[1] : niveauxPretes.get(id) ?? null;
  const saisons = array(releve.saisons);
  const lieux = new Map(array(releve.partis).map(l => [l[0], l]));
  const mouvements = array(releve.mouvements);
  const enCours = releve.saison;
  // Seuil « regretté » : 15e meilleur Niveau de l'effectif actuel (Niveau connu de nos joueurs).
  const niveaux = [...effectif.values()].map(e => e[1]).filter(n => entier(n) !== null).sort((a, b) => b - a);
  const seuil = niveaux.length >= XV ? niveaux[XV - 1] : null;

  const parSaison = new Map();
  const ligne = saison => {
    if (!parSaison.has(saison)) parSaison.set(saison, { saison: libelle(saison), enCours: saison === enCours, arrives: [], partis: [], solde: null });
    return parSaison.get(saison);
  };
  const compteurs = { arrives: 0, partis: 0, bonnePioche: 0, correct: 0, rate: 0, regrette: 0 };
  const compter = v => { if (v) compteurs[v]++; };
  const debut = entier(releve.debut);
  if (debut !== null) for (let s = debut; s <= enCours; s++) ligne(s);

  for (const [saison, sens, id, semaine, montant, niveau, motif, destination] of mouvements) {
    const l = ligne(saison);
    if (montant !== null) l.solde = (l.solde ?? 0) + (sens === 1 ? -montant : montant);
    if (sens === 1) {
      // Fin du séjour : départ suivant de ce joueur, sinon aujourd'hui.
      const depart = mouvements.find(x => x[1] === -1 && x[2] === id && (x[0] > saison || x[0] === saison && x[3] >= semaine));
      const auClub = !depart && ici(id);
      const fin = depart ? depart[0] : enCours;
      const t = tempsDeJeu(saisons, id, saison, fin, enCours, false);
      const jugeable = !auClub || tempsDeJeu(saisons, id, saison, fin, enCours, true).terminees > 0;
      const verdict = !jugeable || t.pourcent === null ? null : t.pourcent >= BONNE_PIOCHE ? 'bonnePioche' : t.pourcent < RATE ? 'rate' : 'correct';
      compteurs.arrives++; compter(verdict);
      l.arrives.push({ ...joueur(id, fiches.get(id)), semaine, montant, origine: motif ?? null, niveauArrivee: niveau,
        niveau: auClub ? niveauDe(id) : depart ? depart[5] : null, auClub, tempsJeu: t.pourcent, verdict });
    } else {
      const lieu = lieux.get(id) ?? null, revenu = ici(id);
      const retraite = motif === 'retraite' || !!lieu?.[2];
      const club = !retraite && lieu && Number.isSafeInteger(lieu[1]) && lieu[1] >= 0 ? { id: lieu[1], nom: nomClub(lieu[1]) ?? null } : null;
      const ou = { club, libre: !retraite && !!lieu && lieu[1] === -1, retraite, revenu };
      const niveauActuel = revenu && niveauDe(id) !== null ? { valeur: niveauDe(id), estime: false } : lieu && entier(lieu[3]) !== null ? { valeur: lieu[3], estime: true } : null;
      // Coût du joueur : dernière arrivée connue avant ce départ.
      const arrivee = [...mouvements].reverse().find(x => x[1] === 1 && x[2] === id && (x[0] < saison || x[0] === saison && x[3] <= semaine));
      const cout = arrivee ? arrivee[4] : null;
      let verdict = null;
      if (!retraite) {
        if (!revenu && niveauActuel && seuil !== null && niveauActuel.valeur >= seuil) verdict = 'regrette';
        else if (montant !== null && montant > 0) verdict = cout !== null && montant < cout ? 'rate' : 'bonnePioche';
        else verdict = cout !== null && cout > 0 ? 'rate' : 'correct';
      }
      compteurs.partis++; compter(verdict);
      l.partis.push({ ...joueur(id, fiches.get(id)), semaine, montant, motif, niveauDepart: niveau, destinationDepart: Number.isSafeInteger(destination) && destination >= 0 ? destination : null, ou, niveauActuel, verdict });
    }
  }
  return {
    club: releve.club,
    saison: libelle(enCours),
    debut: debut === null ? null : libelle(debut),
    compteurs,
    saisons: [...parSaison.keys()].sort((a, b) => b - a).map(k => parSaison.get(k)),
  };
}

module.exports = { build, BONNE_PIOCHE, RATE, XV };
