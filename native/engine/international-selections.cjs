'use strict';

// Données de l'écran Sélections (30/11/2026, décision de Léo : « ajoute-les au jeu si ça existe pas encore »).
// Fonctions pures et déterministes : aucun Math.random, l'aléa vient d'un hash stable graine/saison/nation.
// Règle d'incertitude : les chances sont des mots (estimation du staff), jamais un chiffre d'effet.

const compare = (a, b) => a < b ? -1 : a > b ? 1 : 0;
const shift = (date, days) => new Date(Date.parse(date + 'T00:00:00Z') + days * 86400000).toISOString().slice(0, 10);
const hash = text => [...String(text)].reduce((value, letter) => Math.imul(value ^ letter.charCodeAt(0), 16777619), 2166136261) >>> 0;
// Saison sportive : du 1er juillet au 30 juin.
const seasonYear = date => Number(date.slice(0, 4)) - (Number(date.slice(5, 7)) < 7 ? 1 : 0);
const seasonBounds = date => { const year = seasonYear(date); return { from: year + '-07-01', through: (year + 1) + '-06-30' }; };
const CHANCES = ['probable', 'possible', 'peu_probable'];
const JOB_STATUSES = ['offre', 'vacant', 'interim', 'en_place'];

// Classement mondial complet (114 nations de classement-mondial.json + toute sélection jouable absente) :
// points décroissants, égalité départagée par la position de départ. `playable` = sélection que l'on peut diriger.
function worldRankings(nations, points, teams = []) {
 const playable = new Map(teams.map(team => [team.id, team]));
 const teamName = id => playable.get(id)?.name && playable.get(id).name !== id ? playable.get(id).name : null;
 const list = nations.map(row => ({ id: row.id, name: teamName(row.id) ?? row.name,
  flag: playable.has(row.id) ? playable.get(row.id).flagCode ?? row.flag ?? null : row.flag ?? null }));
 for (const team of teams) if (!list.some(row => row.id === team.id)) list.push({ id: team.id, name: team.name, flag: team.flagCode ?? null });
 return list.map((row, index) => ({ ...row, points: points[row.id], index }))
  .sort((a, b) => b.points - a.points || a.index - b.index)
  .map((row, index) => ({ nation: row.id, name: row.name, flag: row.flag, rank: index + 1,
   points: Math.round(row.points * 100) / 100, playable: playable.has(row.id) }));
}

// Toutes les fenêtres de la saison en cours (passées, en cours, à venir), regroupées par compétition et période.
function seasonWindows(releaseWindows, date, names = {}, competitionNames = {}) {
 const { from, through } = seasonBounds(date);
 const groups = new Map();
 for (const window of releaseWindows) {
  if (window.through < from || window.from > through) continue;
  const key = [window.competitionId, window.from, window.through].join('/');
  if (!groups.has(key)) groups.set(key, { competitionId: window.competitionId,
   competition: competitionNames[window.competitionId] ?? window.competitionId, from: window.from, through: window.through,
   status: window.through < date ? 'passee' : window.from > date ? 'a_venir' : 'en_cours', nations: [] });
  const nations = groups.get(key).nations;
  if (!nations.some(row => row.id === window.nation)) nations.push({ id: window.nation, name: names[window.nation] ?? window.nation });
 }
 const rows = [...groups.values()].sort((a, b) => compare(a.from, b.from) || compare(a.competitionId, b.competitionId) || compare(a.through, b.through));
 for (const row of rows) row.nations.sort((a, b) => compare(a.name, b.name));
 return rows;
}

// Prochaine fenêtre de chaque sélection (début et FIN), au-delà des 90 jours et de la saison en cours : l'écran Sélections
// en tire la colonne RETOUR et la fin de fenêtre des Offres. Une fenêtre en cours compte (through >= date).
function nationWindows(releaseWindows, date, competitionNames = {}) {
 const next = {};
 for (const window of releaseWindows) {
  if (window.through < date) continue;
  const known = next[window.nation];
  if (known && (known.from < window.from || (known.from === window.from && known.through <= window.through))) continue;
  next[window.nation] = { competitionId: window.competitionId, competition: competitionNames[window.competitionId] ?? window.competitionId,
   from: window.from, through: window.through };
 }
 return next;
}

// Pressentis : rang du joueur dans la liste que le moteur choisirait aujourd'hui, bruité de ±2 places de façon stable.
// Probable = nettement dans le groupe (sous 70 % de sa taille), possible = jusqu'à la limite, peu probable = juste derrière.
function pressentis(prospects, { date, seed = 0, players = [], names = {}, competitionNames = {} }) {
 const byId = new Map(players.map(player => [player.id, player]));
 const best = new Map();
 for (const row of prospects) {
  const player = byId.get(row.playerId);
  if (!player) continue;
  const noise = hash([seed, seasonYear(date), row.nation, row.playerId].join('/')) % 5 - 2;
  const place = row.rank + noise;
  const chance = place < Math.floor(row.size * 0.7) ? 'probable' : place < row.size ? 'possible' : 'peu_probable';
  const days = Math.round((Date.parse(row.through) - Date.parse(row.from)) / 86400000) + 1;
  const min = Math.max(1, Math.round(days / 7) - 1), max = Math.ceil(days / 7) + (row.worldCup ? 4 : 0);
  const entry = { playerId: row.playerId, name: player.name, pos: player.pos, age: player.age ?? null, nation: row.nation,
   nationName: names[row.nation] ?? row.nation, competitionId: row.competitionId,
   competition: competitionNames[row.competitionId] ?? row.competitionId, from: row.from, through: row.through,
   chance, absenceWeeks: [min, max], returnFrom: shift(row.from, min * 7), returnThrough: shift(row.from, max * 7) };
  const previous = best.get(row.playerId);
  if (!previous || CHANCES.indexOf(chance) < CHANCES.indexOf(previous.chance)) best.set(row.playerId, entry);
 }
 return [...best.values()].sort((a, b) => CHANCES.indexOf(a.chance) - CHANCES.indexOf(b.chance) ||
  compare(a.from, b.from) || compare(a.name, b.name) || compare(a.playerId, b.playerId));
}

// Statut de base d'un poste pour la saison (stable) : ~10 % vacants, ~8 % intérims, le reste en place.
function baseStatus(seed, date, nation) {
 const roll = hash(['poste', seed, seasonYear(date), nation].join('/')) % 100;
 return roll < 10 ? 'vacant' : roll < 18 ? 'interim' : 'en_place';
}

// Postes de sélectionneur de toutes les sélections sauf celle que je dirige. Exigence et salaire suivent le rang
// mondial. `offres` (règle d'avant les candidatures du 07/12/2026, rejeu des anciens journaux) : les postes ouverts dont
// l'exigence est à ma portée deviennent des offres reçues (3 au plus).
function jobBoard({ teams, rankings, managedNation = null, seed = 0, date, reputation = 50, offres = true }) {
 // Exigence et salaire suivent la place parmi les sélections dirigeables (1 = la mieux classée).
 const playable = new Set(teams.map(team => team.id));
 const ordered = rankings.filter(row => playable.has(row.nation));
 const tierOf = new Map(ordered.map((row, index) => [row.nation, index + 1]));
 const rankOf = new Map(rankings.map(row => [row.nation, row.rank]));
 const count = Math.max(1, teams.length - 1);
 const rows = teams.filter(team => team.id !== managedNation).map(team => {
  const tier = tierOf.get(team.id) ?? teams.length;
  const rank = rankOf.get(team.id) ?? null;
  const noise = hash(['exigence', seed, seasonYear(date), team.id].join('/')) % 7 - 3;
  const reputationRequired = Math.max(0, Math.min(100, Math.round(92 - (tier - 1) * 60 / count) + noise));
  const middle = 1000 * Math.pow(0.9, tier - 1);
  const salaryMin = Math.max(5, Math.round(middle * 0.85 / 5) * 5), salaryMax = Math.max(salaryMin, Math.round(middle * 1.15 / 5) * 5);
  const top = tier <= 12;
  const status = baseStatus(seed, date, team.id);
  const gap = reputation - reputationRequired;
  return { nation: team.id, name: team.name, rank, tier, status, reputationRequired, salaryMin, salaryMax,
   contractMin: top ? 2 : 1, contractMax: top ? 4 : 3,
   chance: status === 'en_place' ? null : gap >= 5 ? 'elevees' : gap >= -5 ? 'moyennes' : 'faibles', offerReceived: false };
 });
 if (offres) rows.filter(row => row.status !== 'en_place' && row.reputationRequired <= reputation)
  .sort((a, b) => a.tier - b.tier).slice(0, 3)
  .forEach(row => { row.status = 'offre'; row.offerReceived = true; });
 return rows.sort((a, b) => JOB_STATUSES.indexOf(a.status) - JOB_STATUSES.indexOf(b.status) || a.tier - b.tier);
}

// Tirage uniforme dans [0, 1) par empreinte (FNV puis mélange des bits).
const unite = text => { let h = hash(text); h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b) >>> 0; h ^= h >>> 13; return (h >>> 0) / 4294967296; };
const plusMois = (date, mois) => { const [y, m, d] = date.split('-').map(Number); return new Date(Date.UTC(y, m - 1 + mois, d)).toISOString().slice(0, 10); };
// Offre spontanée (décision de Léo, 07/12/2026 : « on doit postuler la plupart du temps, quelques rares offres arrivent ») :
// un seul jour tiré par saison (1er septembre - 31 mai), jamais dans les 3 premiers mois de la carrière (`debut`) ; chance
// croissante avec la réputation ; seulement un poste libre (vacant, intérim) sans candidature dont l'exigence est nettement
// sous la réputation (écart d'au moins 10) : le mieux classé. Rend le poste, ou null.
function offreSpontanee({ jobs, seed = 0, date, reputation = 50, debut = date }) {
 if (date < plusMois(debut, 3)) return null;
 const year = seasonYear(date);
 if (date !== shift(year + '-09-01', Math.floor(unite(['spontanee-jour', seed, year].join('/')) * 273))) return null;
 // Mesure (07/12/2026, 300 graines × 3 saisons) : une saison sur 10 environ avec une offre pour une réputation de 50,
 // 1 sur 5 à 72, 1 sur 3 à 84.
 if (unite(['spontanee', seed, year].join('/')) >= Math.min(0.6, 0.25 + 0.011 * Math.max(0, reputation - 72))) return null;
 return jobs.filter(job => ['vacant', 'interim'].includes(job.status) && !job.candidature && reputation - job.reputationRequired >= 10)
  .sort((a, b) => a.tier - b.tier)[0] ?? null;
}

// Article français de chaque sélection jouable : [article, pluriel]. Hong Kong n'en prend pas.
const ARTICLES = { ENG:["L'",0], FRA:['La ',0], IRE:["L'",0], ITA:["L'",0], SCO:["L'",0], WAL:['Le ',0], NZL:['La ',0], AUS:["L'",0], CHI:['Le ',0],
 HKG:['',0], RSA:["L'",0], GEO:['La ',0], ROU:['La ',0], ARG:["L'",0], FIJ:['Les ',1], ESP:["L'",0], CAN:['Le ',0], URU:["L'",0], POR:['Le ',0],
 JPN:['Le ',0], USA:['Les ',1], SAM:['Les ',1], TGA:['Les ',1], ZIM:['Le ',0] };
// « Le Japon te veut comme sélectionneur », « Les États-Unis te veulent… » : article et accord selon la nation.
// `feminin` : la carrière est tenue par une manager (identite-manager.cjs).
function offerTitle(nation, name, feminin = false) {
 const [article, plural] = ARTICLES[nation] ?? ['', 0];
 return `${article}${name} te ${plural ? 'veulent' : 'veut'} comme ${feminin ? 'sélectionneuse' : 'sélectionneur'}`;
}

module.exports = { offerTitle, ARTICLES, worldRankings, seasonWindows, nationWindows, pressentis, jobBoard, offreSpontanee, baseStatus, seasonBounds, CHANCES, JOB_STATUSES, hash };
