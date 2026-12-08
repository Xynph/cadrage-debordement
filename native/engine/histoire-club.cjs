'use strict';
// Écran Club > Histoire (07/12/2026) : salle des trophées et frise des saisons du club du manager.
// Contrat : docs/histoire-club-contrat.md (champ `model.histoireClub`).
//
// Fonction pure (aucune écriture) qui assemble :
//  - le palmarès déjà calculé (club-palmares.cjs : titres et finales d'avant carrière et de la carrière) ;
//  - les saisons d'avant carrière connues par club-history.json (données structurées seulement : compétition, rang,
//    titre, finale, année ; jamais la prose) ;
//  - les saisons archivées du Monde (rang, nombre de clubs, titre, finale) ;
//  - la mémoire du club (memoire-club.cjs, clubLife.memoireClub) : bilan, capitaine, meilleur marqueur, affluence,
//    objectifs de la direction. Une saison sans mémoire garde ces champs à null : rien n'est inventé.
const { seasonLabel } = require('./club-palmares.cjs');

const COUPES = Object.freeze(['champions', 'challenge']);
// Premières divisions dont les clubs disputent les coupes continentales.
const DIVISIONS_COUPES = Object.freeze(['elite', 'prem', 'urc']);
// Compétitions disparues citées par club-history.json (mêmes noms que l'écran, palmares_text.gd).
const HISTORIQUES = Object.freeze({
  'eng-third': 'Troisième division anglaise', 'jlo-d3': 'Troisième division japonaise',
  'jp-top-league': 'Ancienne élite japonaise', 'jp-company': 'Championnat national des entreprises',
  'jp-national': 'Championnat national du Japon', 'jp-top-challenge': 'Ancienne deuxième division japonaise',
  'sr-au': 'Championnat australien 2020–21', 'sr-nz': 'Championnat néo-zélandais 2020–21',
  'sr-trans-tasman': 'Championnat trans-tasman 2021',
});
// Leurs noms courts (colonne de la frise : le nom complet y serait coupé).
const COURTS = Object.freeze({
  'eng-third': 'D3 anglaise', 'jlo-d3': 'Japon D3', 'jp-top-league': 'Ancienne élite', 'jp-company': 'Japon entreprises',
  'jp-national': 'Japon national', 'jp-top-challenge': 'Ancienne D2', 'sr-au': 'Australie',
  'sr-nz': 'Nouvelle-Zélande', 'sr-trans-tasman': 'Trans-tasman',
});
const MAX_SAISONS = 10, MAX_COUPES = 5;
const ANNEE_CARRIERE = 2026; // saison 1 = 2026-27 : année de fin 2027

const array = x => Array.isArray(x) ? x : [];
const isId = (a, b) => a !== null && a !== undefined && Number(a) === Number(b);
const entier = x => Number.isSafeInteger(x) ? x : null;

function nomDe(identities, id) {
  const i = identities?.[id];
  const nom = typeof i?.name === 'string' && i.name ? i.name : HISTORIQUES[id] || String(id);
  const court = typeof i?.shortName === 'string' && i.shortName ? i.shortName : COURTS[id] || nom;
  return { nom, court };
}
const division = (identities, id) => ({ id: String(id), ...nomDe(identities, id) });

// Saisons d'avant carrière : une ligne par année où le club a un rang, un titre ou une finale de championnat ; une
// année sans fait de championnat mais avec une coupe gagnée ou en finale a sa ligne au nom de la coupe (le trophée de
// la salle mène ainsi à sa colonne).
function saisonsAvant(history) {
  const parAnnee = new Map();
  for (const r of array(history?.results)) {
    if (!r || typeof r.competition !== 'string' || COUPES.includes(r.competition) || !Number.isSafeInteger(r.year) || r.year > ANNEE_CARRIERE) continue;
    const titre = Number.isSafeInteger(r.titles) && r.titles > 0 || r.finish === 'final' && r.wonFinal === true;
    const finale = r.finish === 'final' && r.wonFinal !== true;
    const rang = Number.isSafeInteger(r.rank) && r.rank > 0 ? r.rank : null;
    if (!titre && !finale && rang === null) continue;
    const l = parAnnee.get(r.year) || { year: r.year, competition: r.competition, rang: null, titre: false, finale: false };
    if (l.competition !== r.competition && rang === null) continue; // une seule division par saison : celle du rang
    if (rang !== null) { l.competition = r.competition; l.rang = rang; }
    l.titre = l.titre || titre; l.finale = (l.finale || finale) && !l.titre;
    parAnnee.set(r.year, l);
  }
  for (const r of array(history?.results)) {
    if (!r || !COUPES.includes(r.competition) || !Number.isSafeInteger(r.year) || r.year > ANNEE_CARRIERE) continue;
    const titre = Number.isSafeInteger(r.titles) && r.titles > 0 || r.finish === 'final' && r.wonFinal === true;
    const finale = r.finish === 'final' && r.wonFinal !== true;
    const l = parAnnee.get(r.year);
    if (!titre && !finale || l && !COUPES.includes(l.competition)) continue;
    if (!l || titre && !l.titre) parAnnee.set(r.year, { year: r.year, competition: r.competition, rang: null, titre, finale });
  }
  return [...parAnnee.values()].sort((a, b) => a.year - b.year).map(l => ({ year: l.year, competition: l.competition, rang: l.rang, nbClubs: null, titre: l.titre, finale: l.finale, source: 'histoire' }));
}

// Saisons archivées du Monde : division du club, rang et taille du classement, titre et finale de ce championnat.
function saisonsCarriere(archives, clubId) {
  const out = [];
  for (const y of [...array(archives?.annualResults), ...array(archives?.seasons)]) {
    if (!Number.isSafeInteger(y?.season)) continue;
    let competition = null, rang = null, nbClubs = null;
    for (const [id, table] of Object.entries(y.standings || {})) {
      const i = Array.isArray(table) ? table.findIndex(c => isId(c, clubId)) : -1;
      if (i >= 0) { competition = id; rang = i + 1; nbClubs = table.length; break; }
    }
    if (competition === null) continue;
    const champions = Array.isArray(y.champions) ? Object.fromEntries(y.champions.map(c => [c.leagueId, c.clubId])) : (y.champions || {});
    const titre = isId(champions[competition], clubId);
    // En D2 japonaise, finalists garde le 2e du classement (barrage), pas un finaliste (club-palmares.cjs).
    const finale = !titre && competition !== 'jlo-d2' && isId(y.finalists?.[competition], clubId);
    out.push({ year: ANNEE_CARRIERE + y.season, season: y.season, competition, rang, nbClubs, titre, finale, source: 'carriere' });
  }
  return out.sort((a, b) => a.year - b.year);
}

const VIDE = { objectif: null, bilan: null, capitaine: null, marqueur: null, affluence: null };
function memoireDe(m) {
  if (!m) return VIDE;
  return { bilan: m.bilan ?? null, capitaine: m.capitaine ?? null, marqueur: m.marqueur ?? null, affluence: entier(m.affluence) };
}

function ligne(identities, l, extra) {
  return {
    saison: seasonLabel(l.year), division: division(identities, l.competition), rang: l.rang ?? null, nbClubs: l.nbClubs ?? null,
    titre: !!l.titre, finale: !!l.finale, enCours: false, ...VIDE, ...extra,
  };
}

// Salle des trophées : titres d'abord (nombre, puis le plus récent), puis finales sans titre (la plus récente),
// puis le championnat actuel et, pour une première division, les coupes continentales encore vierges.
function coupesDe(palmares, identities, divisionActuelle) {
  const parId = new Map();
  for (const t of array(palmares?.titles)) parId.set(t.competition, { id: t.competition, etat: 'titre', annee: t.lastYear || 0, nombre: t.count | 0 });
  for (const f of array(palmares?.finals)) {
    if (f.finish !== 'final' || parId.has(f.competition)) continue;
    parId.set(f.competition, { id: f.competition, etat: 'finale', annee: f.year || 0, nombre: 0 });
  }
  const titres = [...parId.values()].filter(c => c.etat === 'titre').sort((a, b) => b.nombre - a.nombre || b.annee - a.annee || a.id.localeCompare(b.id));
  const finales = [...parId.values()].filter(c => c.etat === 'finale').sort((a, b) => b.annee - a.annee || a.id.localeCompare(b.id));
  const vierges = [];
  if (divisionActuelle) vierges.push(divisionActuelle);
  if (DIVISIONS_COUPES.includes(divisionActuelle)) vierges.push(...COUPES);
  const liste = [...titres, ...finales, ...vierges.filter(id => !parId.has(id)).map(id => ({ id, etat: 'aucune', annee: 0, nombre: 0 }))];
  return liste.slice(0, MAX_COUPES).map(c => ({ id: String(c.id), nom: nomDe(identities, c.id).nom, etat: c.etat, saison: c.annee ? seasonLabel(c.annee) : null, nombre: c.nombre }));
}

/**
 * @param {object} p
 * @param {object} p.palmares   club.palmares (club-palmares.cjs)
 * @param {object} p.history    club-history.json du club (ou null)
 * @param {object} p.archives   model.archives
 * @param {object} p.memoire    clubLife.memoireClub (memoire-club.cjs) ou null
 * @param {number} p.clubId
 * @param {number} p.season     saison en cours (1 = 2026-27)
 * @param {object} p.courante   {leagueId, rang, nbClubs, titre, finale, terminee} de la saison en cours, ou null
 * @param {object} p.identities model.meta.competitionIdentities
 */
function build({ palmares = null, history = null, archives = null, memoire = null, clubId, season, courante = null, identities = {} } = {}) {
  const memo = memoire && isId(memoire.club, clubId) ? memoire : null;
  const parSaison = new Map(array(memo?.saisons).map(m => [m.saison, m]));
  const objectifs = memo?.objectifs || {};
  const passees = [
    ...saisonsAvant(history).map(l => ligne(identities, l, {})),
    ...saisonsCarriere(archives, clubId).filter(l => l.season < season).map(l => ligne(identities, l, {
      ...memoireDe(parSaison.get(l.season)), objectif: ['atteint', 'moyen', 'rate'].includes(objectifs[l.season]) ? objectifs[l.season] : null,
    })),
  ];
  const saisons = [...passees];
  // Saison close mais pas encore passée : elle se lit comme terminée (rang compté), sans être encore « archivée ».
  const terminee = courante?.terminee === true;
  if (courante && typeof courante.leagueId === 'string' && Number.isSafeInteger(season)) {
    saisons.push(ligne(identities, { year: ANNEE_CARRIERE + season, competition: courante.leagueId, rang: entier(courante.rang), nbClubs: entier(courante.nbClubs),
      titre: courante.titre === true, finale: courante.finale === true && courante.titre !== true }, { ...memoireDe(memo?.courant), ...(terminee ? { terminee: true } : { enCours: true }) }));
  }
  const rangs = (terminee ? saisons : passees).map(l => l.rang).filter(r => Number.isSafeInteger(r));
  const affluences = [...array(memo?.saisons).map(m => m.affluenceMax), memo?.courant?.affluenceMax].filter(n => Number.isSafeInteger(n) && n > 0);
  return {
    compteurs: {
      titres: palmares?.totalTitles | 0,
      finales: palmares?.totalFinals | 0,
      saisons: passees.length,
      meilleurRang: rangs.length ? Math.min(...rangs) : null,
      recordAffluence: affluences.length ? Math.max(...affluences) : null,
    },
    coupes: coupesDe(palmares, identities, courante?.leagueId ?? null),
    saisons: saisons.slice(-MAX_SAISONS),
  };
}

module.exports = { build, saisonsAvant, saisonsCarriere, coupesDe };
