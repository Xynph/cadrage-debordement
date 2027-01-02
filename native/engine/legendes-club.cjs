'use strict';
// Écran Club > Histoire > Légendes (07/12/2026, maquette A + scène d'adieux) : XV de légende, Panthéon, « Bientôt les
// adieux » et scène d'adieux d'un cadre. Contrat : docs/legendes-contrat.md (champ `model.legendesClub`).
//
// Fonction pure (aucune écriture, aucun tirage) qui assemble :
//  - les légendes d'avant carrière (records-historiques.json : noms inventés, chiffres connus, null sinon) ;
//  - les totaux de carrière pour le club (clubLife.recordsClubReleve, records-club-etat.cjs) ;
//  - la mémoire des joueurs (clubLife.memoireJoueurs, memoire-joueurs.cjs : identité, effectif, saisons, fin de saison) ;
//  - les capitaines (clubLife.memoireClub) et les titres de chaque saison (archives du Monde).
// Un joueur du jeu déjà légende avant la carrière (même identifiant) cumule, comme les records. Rien n'est inventé.
const { seasonLabel } = require('./club-palmares.cjs');
const { hommages } = require('./hommage-retraite.cjs');

const ANNEE_CARRIERE = 2026; // saison 1 = 2026-27 (année de fin 2027)
// Un joueur de la carrière n'est une légende (XV, Panthéon) qu'à partir de ce nombre de matchs officiels pour le club (total
// connu, matchs d'avant carrière compris). Les légendes d'avant carrière (données) le restent sans condition.
const LEGENDE_MATCHS = 50;
// « Les cadres » (personne sur le départ) : joueurs de l'effectif montrés.
const CADRES_AFFICHES = 2;
// Panthéon (joueurs de la carrière ; toutes les légendes d'avant carrière y sont déjà) : au moins un de ces seuils, chiffres
// pour le club, cumul d'avant compris, et jamais sous LEGENDE_MATCHS (50 matchs : le seuil avec titres).
const PANTHEON = Object.freeze({ matchs: 100, titres: 2, points: 1000, essais: 50 });
// XV de légende : score = matchs + POIDS_TITRE × titres (égalité : points, essais, nom).
const POIDS_TITRE = 25;
// Cadre (« Bientôt les adieux ») : au moins 80 matchs pour le club (cumul) ou 4 saisons enregistrées au club.
const CADRE = Object.freeze({ matchs: 80, saisons: 4 });

const POSTES = Object.freeze([
  [1, 'Pilier gauche'], [2, 'Talonneur'], [3, 'Pilier droit'], [4, 'Deuxième ligne'], [5, 'Deuxième ligne'],
  [6, 'Troisième ligne aile'], [7, 'Troisième ligne aile'], [8, 'Numéro 8'], [9, 'Demi de mêlée'], [10, 'Demi d’ouverture'],
  [11, 'Ailier'], [12, 'Centre'], [13, 'Centre'], [14, 'Ailier'], [15, 'Arrière'],
]);
// Famille d'un poste (texte du jeu ou des données d'avant carrière) → maillots, puis maillots de repli.
const FAMILLES = Object.freeze({
  pilierG: [[1], [3]], pilierD: [[3], [1]], pilier: [[1, 3], []], talonneur: [[2], []], deuxieme: [[4, 5], []],
  troisieme: [[6, 7], [8]], huit: [[8], [6, 7]], demi: [[9], []], ouvreur: [[10], []], ailier: [[11, 14], []],
  centre: [[12, 13], []], arriere: [[15], []],
});
function famille(poste) {
  const p = String(poste ?? '').toLowerCase().replace(/[’']/g, '’').trim();
  if (!p) return null;
  if (p.startsWith('pilier gauche')) return 'pilierG';
  if (p.startsWith('pilier droit')) return 'pilierD';
  if (p.startsWith('pilier')) return 'pilier';
  if (p.startsWith('talonneur')) return 'talonneur';
  if (p.startsWith('deuxième ligne') || p.startsWith('deuxieme ligne')) return 'deuxieme';
  if (p.startsWith('numéro 8') || p.startsWith('n° 8') || p.startsWith('troisième ligne centre')) return 'huit';
  if (p.startsWith('troisième ligne') || p.startsWith('troisieme ligne')) return 'troisieme';
  if (p.startsWith('demi de mêlée')) return 'demi';
  if (p.startsWith('demi d’ouverture') || p.startsWith('ouvreur')) return 'ouvreur';
  if (p.startsWith('ailier')) return 'ailier';
  if (p.startsWith('centre')) return 'centre';
  if (p.startsWith('arrière') || p.startsWith('arriere')) return 'arriere';
  return null;
}

const array = x => Array.isArray(x) ? x : [];
const entier = x => Number.isSafeInteger(x) ? x : null;
const libelle = saison => seasonLabel(ANNEE_CARRIERE + saison);
const somme = (a, b) => a === null || b === null ? null : a + b;
const tri = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

/**
 * Cadres sur le départ : règle unique de « Bientôt les adieux » et du courrier d'adieux. Autonome (aucune référence
 * extérieure) : son texte est aussi injecté dans la VM du moteur (club-mail.cjs).
 * @param {object} releve   clubLife.memoireJoueurs
 * @param {Map<string,number|null>} matchs joueurs connus du club → matchs pour le club (null : total inconnu)
 * @param {{matchs:number,saisons:number}} cadre seuils (CADRE)
 * @returns {Array<[string,"retraite"|"finContrat"]>}
 */
function cadresPartants(releve, matchs, cadre) {
  const saisonsAuClub = new Map();
  for (const [, , joueurs] of releve.saisons || []) for (const [id] of joueurs) saisonsAuClub.set(id, (saisonsAuClub.get(id) || 0) + 1);
  const out = [];
  for (const [id, , finContrat, retraite] of releve.effectif || []) {
    const motif = retraite === releve.saison ? 'retraite' : finContrat !== null && finContrat <= releve.saison ? 'finContrat' : null;
    if (!motif || !matchs.has(id) || !((matchs.get(id) ?? 0) >= cadre.matchs || (saisonsAuClub.get(id) || 0) >= cadre.saisons)) continue;
    out.push([id, motif]);
  }
  return out;
}

/**
 * @param {object} p
 * @param {object} p.releve     clubLife.memoireJoueurs (memoire-joueurs.cjs) ou null
 * @param {object} [p.records]  clubLife.recordsClubReleve (totaux de carrière pour le club)
 * @param {object} [p.memoire]  clubLife.memoireClub (capitaines des saisons)
 * @param {object} [p.historiques] records-historiques.json (défaut : le fichier du moteur)
 * @param {Map<number,number>} [p.titres] saison → titres gagnés par le club cette saison (archives)
 * @param {function} [p.nation] identifiant de joueur du jeu → code de nation (ex. "FRA"), sinon null
 * @param {function} [p.nomClub] index de club → nom
 * @param {Array<string|null>} [p.feuille] feuille du moment (model.lineup, maillots 1 à 15) : titulaires des maillots sans légende
 * @returns {object|null} model.legendesClub
 */
function build({ releve = null, records = null, memoire = null, historiques = null, titres = new Map(), nation = () => null, nomClub = () => null, feuille = [] } = {}) {
  if (!releve || !Number.isSafeInteger(releve.club)) return null;
  const data = historiques || require('./records-historiques.json');
  const entree = data.clubs?.[String(releve.club)] ?? null;
  const saison = releve.saison;
  const fiches = new Map(array(releve.fiches).map(f => [f[0], f.slice(1)]));
  const effectif = new Map(array(releve.effectif).map(e => [e[0], e]));
  const totaux = new Map((records?.type === 'club' && records.club === releve.club ? array(records.totaux) : []).map(t => [t[0], t]));
  // Saisons jouées pour le club par joueur (minutes > 0) : titres et saisons au club.
  const joueesPar = new Map();
  for (const [s, , joueurs] of array(releve.saisons)) for (const [id, minutes] of joueurs) {
    if (minutes > 0) { if (!joueesPar.has(id)) joueesPar.set(id, new Set()); joueesPar.get(id).add(s); }
  }
  const capitaines = new Map();
  // Prêtés par le club et jeunes du centre : ils en font toujours partie. Départs notés (saison du dernier).
  const pretes = new Set([...array(releve.pretes), ...array(releve.centre)]);
  const departs = new Map(array(releve.mouvements).filter(m => m[1] === -1).map(m => [m[2], m[0]]));
  const auClub = id => effectif.has(id) || pretes.has(id);
  for (const s of array(memoire?.saisons)) if (s?.capitaine?.id) capitaines.set(s.capitaine.id, (capitaines.get(s.capitaine.id) ?? 0) + 1);
  const titresDe = id => { let n = 0; for (const s of joueesPar.get(id) ?? []) n += titres.get(s) ?? 0; return n; };

  // Tous les joueurs connus du club : légendes d'avant (par identifiant ou par nom) et joueurs de la carrière.
  const tous = [];
  const parId = new Map();
  for (const l of array(entree?.legendes)) {
    if (!l?.nom) continue;
    const x = { id: l.id ? String(l.id) : null, nom: l.nom, poste: l.poste ?? null, nation: l.nationalite ?? null, age: null,
      de: entier(l.de), a: entier(l.a), matchs: entier(l.matchs), essais: entier(l.essais), points: entier(l.points),
      titres: null, capitaine: 0, avant: true, avecToi: null };
    tous.push(x);
    if (x.id) parId.set(x.id, x);
  }
  for (const t of totaux.values()) {
    const [id, nom, matchs, essais, points, premiere, derniere] = t;
    const f = fiches.get(id) ?? [];
    // Parti : sa période se ferme aussitôt, même en pleine saison.
    const fin = auClub(id) ? null : ANNEE_CARRIERE + derniere;
    const carriere = { matchs, essais, points, saisons: (joueesPar.get(id) ?? new Set()).size || null };
    let x = parId.get(id);
    if (x) {
      x.matchs = x.matchs === null ? null : x.matchs + matchs;
      x.essais = x.essais === null ? null : x.essais + essais;
      x.points = somme(x.points, points);
      x.a = fin;
    } else {
      x = { id, nom: f[0] || nom || null, poste: null, nation: null, age: null, de: ANNEE_CARRIERE + premiere - 1,
        a: fin, matchs, essais, points, titres: null, capitaine: 0, avant: false, avecToi: null };
      tous.push(x); parId.set(id, x);
    }
    x.nom = f[0] || nom || x.nom;
    if (f[1]) x.poste = f[1];
    x.nation = f[5] || nation(id) || x.nation;
    x.age = entier(f[2]);
    if (f[3]) x.appearanceId = f[3];
    if (f[4]) x.appearanceBankVersion = f[4];
    x.titres = titresDe(id);
    x.capitaine = capitaines.get(id) ?? 0;
    x.avecToi = carriere;
  }
  // Légende d'avant encore à l'effectif sans match de carrière : identité du jour (poste, âge, visage).
  for (const id of effectif.keys()) {
    const x = parId.get(id), f = fiches.get(id);
    if (!x || totaux.has(id) || !f) continue;
    x.nom = f[0] || x.nom;
    if (f[1]) x.poste = f[1];
    x.age = entier(f[2]);
    if (f[3]) x.appearanceId = f[3];
    if (f[4]) x.appearanceBankVersion = f[4];
  }
  // Légende d'avant partie sans avoir rejoué : fermée à la saison de son départ noté.
  for (const x of tous) if (x.a === null && x.id && departs.has(x.id) && !auClub(x.id)) x.a = ANNEE_CARRIERE + departs.get(x.id);
  // Période : seulement ce qui est connu, jamais de tiret orphelin (« 2021- » = encore au club).
  const periode = x => x.de === null ? (x.a === null ? null : 'jusqu’en ' + x.a)
    : x.a !== null ? x.de + '-' + x.a : x.id && auClub(x.id) ? x.de + '-' : String(x.de);
  const vue = x => {
    const { avant, ...reste } = x;
    return { ...reste, periode: periode(x), etat: x.avecToi && x.avecToi.matchs > 0 ? 'avecToi' : 'avant' };
  };
  const ordre = (a, b) => (b.etat === 'avecToi') - (a.etat === 'avecToi') || (b.titres ?? -1) - (a.titres ?? -1) || (b.matchs ?? -1) - (a.matchs ?? -1) || tri(a.nom ?? "", b.nom ?? "");

  // Panthéon.
  const entre = x => x.avant || (x.matchs ?? 0) >= LEGENDE_MATCHS && ((x.matchs ?? 0) >= PANTHEON.matchs || (x.titres ?? 0) >= PANTHEON.titres
    || (x.points ?? 0) >= PANTHEON.points || (x.essais ?? 0) >= PANTHEON.essais);
  const pantheon = tous.filter(entre).map(vue).sort(ordre);

  // XV de légende : un joueur par maillot, meilleurs scores d'abord ; maillots de repli ensuite.
  const score = x => (x.matchs ?? 0) + POIDS_TITRE * (x.titres ?? 0);
  const candidats = tous.filter(x => famille(x.poste) && (x.matchs ?? 0) >= (x.avant ? 1 : LEGENDE_MATCHS))
    .sort((a, b) => score(b) - score(a) || (b.points ?? -1) - (a.points ?? -1) || (b.essais ?? -1) - (a.essais ?? -1) || tri(a.nom ?? "", b.nom ?? ""));
  const maillots = new Map(), pris = new Set();
  for (const passe of [0, 1]) for (const x of candidats) {
    if (pris.has(x)) continue;
    const n = FAMILLES[famille(x.poste)][passe].find(k => !maillots.has(k));
    if (n !== undefined) { maillots.set(n, x); pris.add(x); }
  }
  const xv = POSTES.map(([numero, poste]) => ({ numero, poste, joueur: maillots.has(numero) ? vue(maillots.get(numero)) : null }));
  // Maillot sans légende : le titulaire du moment (lecture seule, jamais compté dans le XV). Celui de la feuille ; sinon,
  // à son poste, le plus de minutes cette saison puis le meilleur Niveau (puis le repli de poste). Un joueur par maillot.
  const titulaires = new Map(), occupes = new Set([...maillots.values()].map(x => x.id).filter(Boolean));
  const minutes = new Map(array(array(releve.saisons).find(l => l[0] === saison)?.[2]).map(j => [j[0], j[1]]));
  const placer = (numero, id) => { titulaires.set(numero, id); occupes.add(id); };
  const libre = numero => !maillots.has(numero) && !titulaires.has(numero);
  for (const [numero] of POSTES) {
    const id = array(feuille)[numero - 1];
    if (libre(numero) && effectif.has(id) && fiches.has(id) && !occupes.has(id)) placer(numero, id);
  }
  const rangEffectif = [...effectif.values()].filter(e => fiches.has(e[0]) && famille(fiches.get(e[0])[1]))
    .sort((a, b) => (minutes.get(b[0]) ?? 0) - (minutes.get(a[0]) ?? 0) || (b[1] ?? -1) - (a[1] ?? -1) || tri(a[0], b[0]));
  for (const passe of [0, 1]) for (const [id] of rangEffectif) {
    if (occupes.has(id)) continue;
    const n = FAMILLES[famille(fiches.get(id)[1])][passe].find(libre);
    if (n !== undefined) placer(n, id);
  }
  for (const maillot of xv) {
    const id = titulaires.get(maillot.numero);
    if (id === undefined) continue;
    const f = fiches.get(id);
    maillot.titulaire = { id, nom: f[0], poste: f[1], nation: f[5] || nation(id) || null, age: entier(f[2]),
      ...(f[3] ? { appearanceId: f[3] } : {}), ...(f[4] ? { appearanceBankVersion: f[4] } : {}) };
  }

  // Bientôt les adieux : cadres de l'effectif dont la retraite est annoncée pour la fin de la saison ou dont le contrat
  // s'achève (sans prolongation).
  const connus = new Map([...parId].map(([id, x]) => [id, x.matchs]));
  const adieux = cadresPartants(releve, connus, CADRE).map(([id, motif]) => ({ ...vue(parId.get(id)), motif }));
  adieux.sort((a, b) => (b.matchs ?? -1) - (a.matchs ?? -1) || tri(a.nom ?? "", b.nom ?? ""));

  // Les cadres (montrés quand personne n'est sur le départ) : l'effectif au plus grand nombre de matchs pour le club.
  const cadres = [...effectif.values()].filter(e => (parId.get(e[0])?.matchs ?? 0) > 0)
    .sort((a, b) => parId.get(b[0]).matchs - parId.get(a[0]).matchs || (b[1] ?? -1) - (a[1] ?? -1) || tri(a[0], b[0]))
    .slice(0, CADRES_AFFICHES).map(e => vue(parId.get(e[0])));

  // Scène d'adieux : après le dernier match à domicile de la saison (plus aucun au calendrier), pour chaque cadre qui part.
  const dom = releve.dernierDomicile;
  const rang = x => x.matchs === null ? null : 1 + tous.filter(y => y !== x && (y.matchs ?? -1) > x.matchs).length;
  const carrieres = new Map(array(releve.carrieres).map(c => [c[0], c[1]]));
  // Retraite d'un joueur qui a compté avec le manager, une fois la saison du club finie (hommage-retraite.cjs).
  const avant = id => parId.get(id)?.avant ? parId.get(id).de : null;
  const tenus = id => {
    const x = parId.get(id), out = {};
    for (const k of ['matchs', 'essais', 'points']) {
      const r = entree?.records?.[k], autres = tous.filter(y => y !== x).map(y => y[k] ?? 0);
      if (x?.[k] && x[k] > Math.max(0, ...autres) && (!r || String(r.id) === id || x[k] > r.valeur)) out[k] = x[k];
    }
    return out;
  };
  const marquants = dom?.dernier || releve.finClub ? hommages({ partants: adieux, releve, memoire, libelle, nomClub, avant, records: tenus,
    joue: id => (array(dom?.minutes).find(m => m[0] === id)?.[1] ?? 0) > 0 }) : new Map();
  const scenes = dom?.dernier ? adieux.map(a => {
    const x = parId.get(a.id), minutes = array(dom.minutes).find(m => m[0] === a.id)?.[1] ?? null;
    return {
      cle: 'adieux:' + libelle(saison) + ':' + a.id,
      joueur: a,
      motif: a.motif,
      rangMatchs: rang(x),
      saisons: array(carrieres.get(a.id)).map(([s, matchs, essais, points]) => ({ saison: libelle(s), matchs, essais, points, titre: (titres.get(s) ?? 0) > 0 })),
      // Pas aligné : pas de « dernier match » (jamais « 0′ »).
      match: minutes === 0 ? null : { pour: dom.pour, contre: dom.contre, adversaire: dom.adversaire === null ? null : { id: dom.adversaire, nom: nomClub(dom.adversaire) ?? null }, affluence: dom.affluence, minutes },
      ...(marquants.has(a.id) ? { hommage: marquants.get(a.id) } : {}),
    };
  }) : [];

  return {
    club: releve.club,
    saison: libelle(saison),
    compteurs: { pantheon: pantheon.length, xvAvecToi: xv.filter(p => p.joueur?.etat === 'avecToi').length, adieux: adieux.length },
    xv,
    pantheon,
    adieux,
    cadres,
    scenes,
  };
}

module.exports = { build, famille, cadresPartants, LEGENDE_MATCHS, PANTHEON, POIDS_TITRE, CADRE, POSTES };
