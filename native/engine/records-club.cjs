'use strict';
// Écran Club > Histoire > Records (07/12/2026, maquette C) : tableau « Record | À ton arrivée | Aujourd'hui | Qui s'en
// approche ». Contrat : docs/records-club-contrat.md (champ `model.recordsClub`).
//
// Fonction pure (aucune écriture, aucun tirage) qui assemble :
//  - les records d'avant carrière (records-historiques.json : chiffres recoupés, noms inventés ; clubs par index du
//    Monde, sélections par code) ;
//  - le relevé de la carrière (records-club-etat.cjs, clubLife.recordsClubReleve) : saisons passées de la mémoire du
//    club et saison en cours.
// Un joueur du jeu déjà connu avant la carrière (même identifiant) cumule : ses chiffres de carrière s'ajoutent à son
// total d'avant. Sinon il part de ses seuls chiffres de carrière. Rien n'est inventé : inconnu = null.
const { seasonLabel } = require('./club-palmares.cjs');

const ANNEE_CARRIERE = 2026; // saison 1 = 2026-27 (année de fin 2027)
const A_PORTEE = 0.8; // « à portée » : au moins 80 % du record
const JOUEURS = Object.freeze([['matchs', 2], ['essais', 3], ['points', 4]]);
let historiques = null;
const donnees = () => historiques ??= require('./records-historiques.json');

const array = x => Array.isArray(x) ? x : [];
const entier = x => Number.isSafeInteger(x) ? x : null;
const libelle = saison => seasonLabel(ANNEE_CARRIERE + saison);

const tenant = (id, nom, valeur, periode, extra = {}) => ({ id: id == null ? null : String(id), nom: nom || null, valeur, periode: periode ?? null, ...extra });
const memeTenant = (a, b) => a.valeur === b.valeur && a.id === b.id && a.nom === b.nom && (a.pour ?? null) === (b.pour ?? null);

// Une ligne du tableau. `etat` : "avecToi" si le record a changé pendant la carrière (rose), "avant" sinon (gris), null
// si aucun record connu. `tombe` : record d'avant carrière battu (ou prolongé par son tenant) avec toi.
// `dejaDetenu` : sans record vérifié, la marque est toujours à celui qui la détenait avant la carrière (gris).
function ligne(id, groupe, arrivee, aujourdhui, approche, plusPetit = false, dejaDetenu = false) {
  const avecToi = !!aujourdhui && !dejaDetenu && (!arrivee || !memeTenant(aujourdhui, arrivee));
  let proche = null;
  if (approche && aujourdhui) {
    const ecart = plusPetit ? approche.valeur - aujourdhui.valeur : aujourdhui.valeur - approche.valeur;
    const ratio = plusPetit ? aujourdhui.valeur / Math.max(1, approche.valeur) : aujourdhui.valeur > 0 ? approche.valeur / aujourdhui.valeur : 0;
    const r = Math.round(Math.max(0, Math.min(1, ratio)) * 1000) / 1000;
    proche = { ...approche, ecart, ratio: r, aPortee: r >= A_PORTEE };
  }
  return { id, groupe, arrivee, aujourdhui, etat: aujourdhui ? (avecToi ? 'avecToi' : 'avant') : null, tombe: avecToi && !!arrivee, approche: proche };
}

// Valeurs d'avant carrière connues par identifiant de joueur (légendes et records) ; joueurs connus avant la carrière et
// leur année d'arrivée au club quand elle est donnée (légende, sinon début des années d'un record).
function bases(entree) {
  const out = { matchs: new Map(), essais: new Map(), points: new Map(), debut: new Map(), connus: new Set() };
  for (const l of array(entree?.legendes)) {
    if (!l?.id) continue;
    const id = String(l.id);
    out.connus.add(id);
    for (const k of ['matchs', 'essais', 'points']) if (entier(l[k]) !== null) out[k].set(id, l[k]);
    if (entier(l.de) !== null) out.debut.set(id, l.de);
  }
  for (const k of ['matchs', 'essais', 'points']) {
    const r = entree?.records?.[k];
    if (!r?.id) continue;
    const id = String(r.id);
    out.connus.add(id);
    if (entier(r.valeur) !== null) out[k].set(id, Math.max(r.valeur, out[k].get(id) ?? 0));
    const annee = /^\d{4}/.exec(r.annees ?? '');
    if (annee && !out.debut.has(id)) out.debut.set(id, Number(annee[0]));
  }
  return out;
}

// Records de carrière d'un joueur pour le club (matchs, essais, points).
function recordJoueur(k, col, entree, releve, base) {
  const r = entree?.records?.[k];
  const arrivee = r && entier(r.valeur) !== null ? tenant(r.id, r.nom, r.valeur, r.annees, { poste: r.poste ?? null }) : null;
  const totaux = new Map(array(releve?.totaux).map(t => [t[0], t]));
  const valeur = id => {
    const t = totaux.get(id);
    if (t && t[col] === null) return null;
    return (base[k].get(id) ?? 0) + (t ? t[col] : 0);
  };
  // Période d'un total : depuis la vraie année d'arrivée ; joueur d'avant carrière sans année connue : aucune période.
  const periode = id => {
    const t = totaux.get(id);
    const debut = base.debut.get(id) ?? (t && !base.connus.has(id) ? ANNEE_CARRIERE + t[5] - 1 : null);
    if (debut === null) return null;
    // Parti : sa période se ferme aussitôt, même en pleine saison (comme aux Légendes) ; prêté : toujours au club.
    const enCours = !t || base.auClub.has(id);
    return debut + '-' + (enCours ? '' : ANNEE_CARRIERE + t[6]);
  };
  // Tenant d'avant : son total grandit s'il a joué pour le club pendant la carrière.
  let meilleur = arrivee;
  if (arrivee?.id && totaux.has(arrivee.id)) {
    const v = valeur(arrivee.id);
    if (v !== null && v > arrivee.valeur) meilleur = { ...arrivee, valeur: v, periode: periode(arrivee.id) };
  }
  const noms = new Map([...array(releve?.effectif), ...array(releve?.totaux)].map(([id, nom]) => [id, nom]));
  // Sans record vérifié : la plus haute marque connue d'avant la carrière, retraités compris, figure dès l'arrivée dans
  // « Aujourd'hui » (aucune valeur « à ton arrivée » : rien ne prouve que ce soit le record du club).
  let repere = null, ancienne = null;
  if (!arrivee) for (const l of array(entree?.legendes)) if (entier(l?.[k]) > (repere?.[k] ?? 0)) repere = l;
  if (repere) {
    const id = repere.id ? String(repere.id) : null;
    const auClub = noms.has(id);
    const annees = entier(repere.de) !== null ? repere.de + '-' + (repere.a ?? '') : null;
    meilleur = ancienne = tenant(id, auClub && noms.get(id) || repere.nom, auClub ? valeur(id) ?? repere[k] : repere[k],
      auClub ? periode(id) : annees, { poste: repere.poste ?? null });
  }
  for (const t of totaux.values()) {
    if (arrivee?.id && t[0] === arrivee.id) continue;
    const v = valeur(t[0]);
    if (v === null || v <= 0 || (meilleur && v <= meilleur.valeur)) continue;
    meilleur = tenant(t[0], t[1], v, periode(t[0]));
  }
  // Qui s'en approche : meilleur joueur encore au club, hors tenant du record.
  let approche = null;
  for (const [id, nom] of array(releve?.effectif)) {
    if (meilleur?.id === id) continue;
    const v = valeur(id);
    if (v === null || v <= 0 || (approche && v <= approche.valeur)) continue;
    approche = { id, nom: nom || totaux.get(id)?.[1] || null, valeur: v };
  }
  return ligne(k, 'joueurs', arrivee, meilleur, approche, false, !!ancienne && meilleur === ancienne);
}

// Record d'une saison (aucune valeur d'avant carrière) : meilleure saison, battue strictement ; qui s'en approche : la
// saison en cours si elle ne détient pas le record.
function recordSaison(id, groupe, saisons, lire, { plusPetit = false, approche: avecApproche = true } = {}) {
  let meilleur = null, actuelle = null;
  for (const s of saisons) {
    const v = lire(s);
    if (!v || entier(v.valeur) === null) continue;
    const t = tenant(v.id, v.nom, v.valeur, libelle(s.saison));
    if (s.enCours) actuelle = t;
    if (!meilleur || (plusPetit ? t.valeur < meilleur.valeur : t.valeur > meilleur.valeur)) meilleur = t;
  }
  const approche = avecApproche && actuelle && meilleur !== actuelle ? { id: actuelle.id, nom: actuelle.nom, valeur: actuelle.valeur, periode: actuelle.periode } : null;
  return ligne(id, groupe, null, meilleur, approche, plusPetit);
}

/**
 * @param {object} p
 * @param {object} p.releve  clubLife.recordsClubReleve (records-club-etat.cjs) ou null
 * @param {object} [p.historiques] records d'avant carrière (défaut : records-historiques.json)
 * @param {function} [p.nomClub] index de club du Monde → nom (adversaire), sinon null
 * @param {string[]} [p.pretes] joueurs du club hors effectif : prêtés et jeunes du centre (clubLife.memoireJoueurs.pretes et centre)
 * @returns {object|null} model.recordsClub
 */
function build({ releve = null, historiques: h = null, nomClub = () => null, pretes = [] } = {}) {
  if (!releve || (releve.type !== 'club' && releve.type !== 'selection')) return null;
  const data = h || donnees();
  const selection = releve.type === 'selection';
  const entree = (selection ? data.selections?.[releve.nation] : data.clubs?.[String(releve.club)]) ?? null;
  const rel = selection ? { saison: releve.saison, termine: false, effectif: [], totaux: [], saisons: [] } : releve;
  const saisons = array(rel.saisons);
  const base = bases(entree);
  base.auClub = new Set([...array(rel.effectif).map(e => e[0]), ...array(pretes)]);
  const adversaire = id => id == null ? null : { id, nom: Number.isSafeInteger(id) ? nomClub(id) ?? null : null };

  const joueurs = JOUEURS.map(([k, col]) => recordJoueur(k, col, entree, rel, base));
  joueurs.push(recordSaison('pointsSaison', 'joueurs', saisons, s => s.points && { id: s.points[0], nom: s.points[1], valeur: s.points[2] }));
  joueurs.push(recordSaison('essaisSaison', 'joueurs', saisons, s => s.essais && { id: s.essais[0], nom: s.essais[1], valeur: s.essais[2] }));

  // Équipe : plus large victoire (valeur = écart) et affluence record ont une valeur d'avant carrière (année civile).
  const v = entree?.records?.victoire;
  const arriveeVictoire = v && entier(v.pour) !== null && entier(v.contre) !== null
    ? tenant(null, null, v.pour - v.contre, entier(v.saison) !== null ? String(v.saison) : null, { pour: v.pour, contre: v.contre, adversaire: adversaire(v.adversaireId) }) : null;
  let victoire = arriveeVictoire;
  for (const s of saisons) {
    const g = s.largeVictoire;
    if (!g) continue;
    const ecart = g.pour - g.contre;
    if (victoire && (ecart < victoire.valeur || ecart === victoire.valeur && g.pour <= victoire.pour)) continue;
    victoire = tenant(null, null, ecart, libelle(s.saison), { pour: g.pour, contre: g.contre, adversaire: adversaire(g.adversaire) });
  }
  const a = entree?.records?.affluence;
  const arriveeAffluence = a && entier(a.valeur) !== null ? tenant(null, null, a.valeur, entier(a.saison) !== null ? String(a.saison) : null) : null;
  let affluence = arriveeAffluence;
  for (const s of saisons) if (entier(s.affluenceMax) !== null && (!affluence || s.affluenceMax > affluence.valeur)) affluence = tenant(null, null, s.affluenceMax, libelle(s.saison));
  // Moins encaissés et affluence moyenne : saisons terminées seulement (une saison entamée fausserait le record).
  const finies = saisons.filter(s => !s.enCours || rel.termine === true);
  const equipe = [
    ligne('largeVictoire', 'equipe', arriveeVictoire, victoire, null),
    ligne('affluence', 'equipe', arriveeAffluence, affluence, null),
    recordSaison('pointsMarques', 'equipe', saisons, s => s.matchs > 0 && { valeur: s.pour }),
    recordSaison('victoires', 'equipe', saisons, s => s.matchs > 0 && { valeur: s.victoires }),
    recordSaison('moinsEncaisses', 'equipe', finies, s => s.matchs > 0 && { valeur: s.contre }, { plusPetit: true, approche: false }),
    recordSaison('affluenceMoyenne', 'equipe', finies, s => entier(s.affluenceMoyenne) !== null && { valeur: s.affluenceMoyenne }, { approche: false }),
  ];
  const records = [...joueurs, ...equipe];
  const tombes = records.filter(r => r.tombe).length;
  return {
    type: releve.type,
    ...(selection ? { nation: releve.nation } : { club: releve.club }),
    saison: libelle(releve.saison),
    compteurs: { tombes, aPortee: records.filter(r => r.approche?.aPortee).length },
    libelleTombes: tombes + (tombes > 1 ? ' tombés' : ' tombé') + ' avec toi',
    records,
  };
}

module.exports = { build, A_PORTEE };
