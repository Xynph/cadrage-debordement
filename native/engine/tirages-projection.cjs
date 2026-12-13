'use strict';
// Cérémonies de tirage au sort servies à l'écran (`model.tirages`) : coupes continentales (maquette A) et Mondial
// (maquette C), choix de Léo du 08/12/2026. Lecture seule : les poules sont celles que le moteur a DÉJÀ tirées
// (world-career.cjs annualEurope, international-edition-calendar.cjs worldCupGroups) ; la cérémonie ne fait que les
// dérouler boule par boule (tirages-ceremonie.cjs `derouler`). Rien n'est écrit dans la partie ni dans le journal.
// Une poule qui ne se laisse pas dérouler (ancien tirage de la Coupe Accession, données inattendues) : pas de
// cérémonie, jamais d'erreur. `tirer` n'est jamais appelé ici.
const T = require('./tirages-ceremonie.cjs');
const { nameOf } = require('./competition-identities.cjs');
const competitions = require('./international-competitions.cjs');
const classement = require('./classement-mondial.json'); // seulement les codes de drapeaux

const LIGUES_ELITE = ['elite', 'prem', 'urc'];
const LIGUES_ACCESSION = ['urc', 'elite', 'prem', 'guest'];
const POLITIQUE_ACCESSION = 'balanced-challenge-v1';
const PREMIER_MONDIAL_TIRE = 2031; // 2027 : poules réelles figées, connues avant la carrière.
const DERNIER_MONDIAL = 2201;

function sur(fn) { try { return fn(); } catch { return null; } }

// Poules écartées par une règle au moment où la boule tombe (pour les pastilles de la maquette A). Le moteur ayant
// tiré les poules en une fois, seules les règles sont connues : jamais d'« impasse » inventée.
function ecarter(spec, deroule) {
  const ligueDe = id => spec.equipes[id]?.ligue, bouclierDe = id => spec.equipes[id]?.bouclier;
  const chapeauDe = new Map(spec.chapeaux.flatMap((c, i) => c.map(id => [String(id), i])));
  const separe = c => spec.unParChapeau === true || (Array.isArray(spec.unParChapeau) && spec.unParChapeau.includes(c));
  const max = l => typeof spec.maxParLigue === 'number' ? spec.maxParLigue : spec.maxParLigue?.[l] ?? Infinity;
  const poules = Array.from({ length: spec.poules }, () => []);
  return deroule.boules.map(b => {
    const ecartees = [];
    const c = chapeauDe.get(String(b.equipe)), l = ligueDe(b.equipe), bo = bouclierDe(b.equipe);
    for (let p = 0; p < spec.poules; p++) {
      if (p === b.poule || poules[p].length >= spec.taille) continue;
      // Poule qui a déjà une boule du même chapeau : évident à l'écran, pas de pastille.
      if (separe(c) && poules[p].some(x => chapeauDe.get(String(x)) === c)) continue;
      if (l != null && poules[p].filter(x => ligueDe(x) === l).length >= max(l)) ecartees.push({ poule: p, motif: 'ligue', ligue: l, max: max(l) });
      else if (spec.bouclierUnique && bo && poules[p].some(x => bouclierDe(x) === bo)) ecartees.push({ poule: p, motif: 'bouclier' });
    }
    poules[b.poule].push(b.equipe);
    return { ...b, ecartees };
  });
}

function ceremonie(spec, poules, graine) {
  const d = T.derouler(poules, spec, graine);
  return { boules: ecarter(spec, d), poules: d.poules, chapeaux: spec.chapeaux.map(c => c.slice()), taille: spec.taille };
}

// `entree` : CDWorldCareer.tirageEurope(S) (lecture seule de la saison en cours), ou null.
function europe(entree) {
  if (!entree || !entree.coupes || !Array.isArray(entree.clubs)) return [];
  const clubs = Object.fromEntries(entree.clubs.map(c => [c.id, c]));
  const sortie = [];
  for (const [competitionId, coupe] of Object.entries(entree.coupes)) {
    // Ancien tirage de la Coupe Accession (avant la politique équilibrée) : il ne suit pas les quotas, pas de cérémonie.
    if (competitionId === 'challenge' && coupe.politique !== POLITIQUE_ACCESSION) continue;
    const spec = sur(() => competitionId === 'champions'
      ? T.specElite({ clubs, participants: coupe.participants, protegees: coupe.protegees })
      : T.specAccession({ clubs, participants: coupe.participants }));
    if (!spec) continue;
    const graine = 'europe:' + competitionId + ':' + entree.season;
    const c = sur(() => ceremonie(spec, coupe.pools, graine));
    if (!c) continue;
    const ligues = competitionId === 'champions' ? LIGUES_ELITE : LIGUES_ACCESSION;
    const presentes = ligues.filter(l => coupe.participants.some(id => clubs[id]?.leagueId === l));
    sortie.push({
      id: competitionId + ':' + entree.season, genre: 'europe', competitionId, nom: nameOf(competitionId),
      saison: entree.season, annee: entree.annee, depuis: /^\d{4}-\d{2}-\d{2}$/.test(entree.connu || '') ? entree.connu : entree.annee + '-06-01',
      engage: coupe.participants.includes(entree.club), premier: coupe.premier ?? null,
      chapeauxNoms: competitionId === 'champions' && coupe.protegees.length ? ['tetes', ...presentes] : presentes,
      ligues: Object.fromEntries(coupe.participants.map(id => [id, clubs[id]?.leagueId ?? null])),
      ...c,
    });
  }
  return sortie;
}

const editions = new Map();
function edition(annee) {
  if (!editions.has(annee)) editions.set(annee, sur(() => competitions.createEdition('rugby-world-cup-' + annee)));
  return editions.get(annee);
}

// Mondial d'une année tirée par le jeu (2031, 2035…) : poules du moteur relues dans les rencontres de poule.
const mondiaux = new Map();
function mondial(annee) {
  if (!mondiaux.has(annee)) mondiaux.set(annee, mondialCalcule(annee));
  return mondiaux.get(annee);
}
function mondialCalcule(annee) {
  const e = edition(annee), precedente = edition(annee - 4);
  if (!e || !precedente) return null;
  const parPoule = new Map();
  for (const f of e.fixtures) if (f.phase === 'pool') { if (!parPoule.has(f.pool)) parPoule.set(f.pool, new Set()); parPoule.get(f.pool).add(f.homeId).add(f.awayId); }
  const lettres = [...parPoule.keys()].sort();
  const rang = id => e.rankings.indexOf(id);
  const poules = lettres.map(l => [...parPoule.get(l)].sort((a, b) => rang(a) - rang(b)));
  const hote = e.hostCountryId && poules[0]?.includes(e.hostCountryId) ? e.hostCountryId : null;
  const spec = sur(() => T.specMondial({ classement: e.rankings, hote }));
  const c = spec && sur(() => ceremonie(spec, poules, 'mondial:' + annee));
  if (!c) return null;
  // Le jeu n'a pas de date de tirage : le courrier arrive le lendemain de la finale de l'édition précédente, jour où
  // le jeu annonce déjà l'hôte suivant (international-career.cjs announceNextHost).
  const finale = precedente.fixtures.map(f => f.date).sort().at(-1);
  const jour = new Date(Date.parse(finale) + 86400000).toISOString().slice(0, 10);
  const fin = e.fixtures.map(f => f.date).sort().at(-1);
  const drapeaux = Object.fromEntries((classement.nations || []).map(n => [n.id, n.flag]));
  const equipes = Object.fromEntries(e.teams.map(t => [t.id, { nom: t.name, drapeau: drapeaux[t.id] ?? null }]));
  return { id: 'mondial:' + annee, genre: 'mondial', competitionId: e.id, nom: String(e.name).replace(/\s*\d{4}$/, ''), annee, depuis: jour, jusqua: fin, hote, equipes, ...c };
}

// Le Mondial le plus récent dont le courrier est arrivé et qui n'est pas encore joué (une cérémonie à la fois).
function mondialDuJour(aujourdhui) {
  if (typeof aujourdhui !== 'string' || aujourdhui.length < 10) return [];
  const an = Number(aujourdhui.slice(0, 4));
  for (let annee = PREMIER_MONDIAL_TIRE; annee <= Math.min(DERNIER_MONDIAL, an + 4); annee += 4) {
    const m = mondial(annee);
    if (m && m.depuis <= aujourdhui && aujourdhui <= m.jusqua) return [structuredClone(m)];
  }
  return [];
}

function project(model, entreeEurope) {
  const aujourdhui = String(model?.meta?.calendarToday || '');
  // Sélectionneur seul : le club gardé par la partie n'est pas le sien, aucune coupe ne l'engage (ni courrier de tirage).
  const entree = entreeEurope && model?.international?.role === 'nation' ? { ...entreeEurope, club: null } : entreeEurope;
  return { europe: sur(() => europe(entree)) || [], mondial: sur(() => mondialDuJour(aujourdhui)) || [] };
}

module.exports = { project, europe, mondial, mondialDuJour, PREMIER_MONDIAL_TIRE };
