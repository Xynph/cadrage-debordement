'use strict';

const { hostDossier } = require('./international-hosts.cjs');
const worldRanking = require('./classement-mondial.json');

// `nommer(nation, ids, homonymes)` (facultatif, international-native.cjs) : prénoms et noms inventés du vivier.
function createInternationalCareer(competitions, callups, playerFacts = {}, nommer = null) {
 const facts = playerFacts.players ?? playerFacts;
 const historic = competitions.COMPETITION_IDS.map(id => competitions.createEdition(id));
 const templateCache = new Map(historic.map(edition => [edition.id, edition]));
 const hostCache = new Map();
 const ranking = historic.find(edition => edition.id === 'rugby-world-cup-2027')?.rankings ?? [];
 const nations = new Map(Object.entries(competitions.TEAM_NAMES ?? {}));
 for (const edition of historic) for (const team of edition.teams) nations.set(team.id, team.name);
 const lions = competitions.LIONS ?? null;
 const homeUnions = competitions.HOME_UNIONS ?? [];
 const extraFamily = id => typeof competitions.isExtraEdition === 'function' && competitions.isExtraEdition(id);
 const firstRecurringYear = 2028;
 const lastYear = 2201; // World mode supports up to 175 seasons from 2026.
 const day = 86400000;
 const compare = (a, b) => a < b ? -1 : a > b ? 1 : 0;
 const yearOf = date => Number(date.slice(0, 4));
 const worldCup = id => id.startsWith('rugby-world-cup-');
 const shift = (date, offset) => new Date(Date.parse(date) + offset * day).toISOString().slice(0, 10);
 const validDate = date => typeof date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(date) &&
  yearOf(date) >= 2026 && yearOf(date) <= lastYear && Number.isFinite(Date.parse(date)) && shift(date, 0) === date;
 const validId = id => typeof id === 'string' && /^[A-Za-z0-9][A-Za-z0-9._:-]{0,159}$/.test(id);
 const object = value => value && [Object.prototype, null].includes(Object.getPrototypeOf(value));
 const shape = (value, keys) => object(value) && Object.keys(value).length === keys.length &&
  keys.every(key => Object.hasOwn(value, key));
 const check = (condition, message) => { if (!condition) throw Error(message); };
 const involves = (fixture, nation) => fixture.homeId === nation || fixture.awayId === nation;
 const isActive = (camp, date) => camp.from <= date && date <= camp.through;
 const overlap = (a, b) => a.from <= b.through && b.from <= a.through;
 const sameResult = (a, b) => shape(a, Object.keys(b)) && Object.entries(b).every(([key, value]) => a[key] === value);
 const copy = value => JSON.parse(JSON.stringify(value));
 const campKey = camp => [camp.competitionId, camp.nation, camp.from].join('/');
 // Vivier de complément : seul le nom (affichage, jamais enregistré) change. `players` : joueurs des clubs, pour qu'aucun
 // sélectionnable de la nation ne porte le même nom qu'un joueur de complément.
 const plies = new Map();
 const plie = name => {
  let texte = plies.get(name);
  if (texte === undefined) {
   texte = String(name).normalize('NFKD').replace(/[̀-ͯ]/g, '').toLowerCase();
   if (plies.size >= 30000) plies.clear();
   plies.set(name, texte);
  }
  return texte;
 };
 // Joueurs des clubs : liste, ou fonction qui la rend (`advance`), appelée seulement si le jour en a besoin (convocations,
 // match, liste du sélectionneur) : la plupart des jours n'en lisent aucun.
 const joueurs = lecture => typeof lecture === 'function' ? lecture() : lecture;
 const pool = (nation, players = []) => {
  const rows = callups.nationalReservePool(nation, 91 - 2.05 * Math.max(0, ranking.indexOf(nation)));
  if (!nommer) return rows;
  const ids = rows.map(row => row.id), homonymes = [];
  let names = nommer(nation, ids, homonymes);
  for (let tour = 0; names && tour < 8; tour++) {
   const donnes = new Set(names.filter(Boolean).map(plie));
   const pris = players.filter(p => p.name && donnes.has(plie(p.name)) && knownEligibility(p.id, nation, p));
   if (!pris.length) break;
   homonymes.push(...pris.map(p => p.name));
   names = nommer(nation, ids, homonymes);
  }
  return names ? rows.map((row, i) => names[i] ? { ...row, name: names[i] } : row) : rows;
 };
 const addedPlayer = id => /^pack:/u.test(id);
 const isReserve = (id, nation) => new RegExp('^national-' + nation + '-(?:0[1-9]|[12][0-9]|3[0-3])$').test(id);
 const campSize = competitionId => worldCup(competitionId) ? 33 : 30;
 const archiveDate = date => (yearOf(date) - 1) + '-01-01';
 const dateLabel = new Intl.DateTimeFormat('fr-FR', { dateStyle: 'long', timeZone: 'UTC' });

 function calendar(state, fromYear, throughYear) {
  const editions = historic.filter(edition => edition.year >= fromYear && edition.year <= throughYear);
  if (state.version === 1) return editions;
  const add = id => {
   if (!templateCache.has(id)) templateCache.set(id, competitions.createEdition(id));
   editions.push(templateCache.get(id));
  };
  const firstYear = Math.max(fromYear, firstRecurringYear, yearOf(state.recurringFrom));
  if (firstYear <= throughYear) for (const id of competitions.editionIds(firstYear, Math.min(throughYear, lastYear))) add(id);
  // Calendrier complémentaire (tests, Nations Cup, PNC, Rugby Europe, Lions) : versions 3 et suivantes.
  if (state.extendedFrom && competitions.extraEditionIds) {
   const from = Math.max(fromYear, 2026, yearOf(state.extendedFrom));
   if (from <= throughYear) for (const id of competitions.extraEditionIds(from, Math.min(throughYear, lastYear))) add(id);
  }
  return editions.sort((a, b) => a.year - b.year);
 }

 function resultsFor(state, template) {
  const results = state.version === 1 ? state.results : state.results[template.year] ?? {};
  return Object.fromEntries(template.fixtures.filter(fixture => Object.hasOwn(results, fixture.id))
   .map(fixture => [fixture.id, results[fixture.id]]));
 }

 function hostFor(edition) {
  if (!hostCache.has(edition.id)) hostCache.set(edition.id, extraFamily(edition.id) ? null : hostDossier(edition));
  return hostCache.get(edition.id);
 }

 const family = edition => edition.id.replace(/-\d{4}$/, '');
 function previousEdition(state, edition) {
  return calendar(state, edition.year - 4, edition.year - 1)
   .filter(candidate => family(candidate) === family(edition)).at(-1);
 }

 function hostVisible(state, edition, date) {
  const host = hostFor(edition);
  if (!host) return false;
  if (host.announcementDate <= date) return true;
  const previous = previousEdition(state, edition);
  return !!previous && previous.fixtures.at(-1).date <= date &&
   Object.keys(resultsFor(state, previous)).length === previous.fixtures.length;
 }

 function hostMessage(edition, host, date, guide = false) {
  const countries = host.countries.map(country => country.name).join(', ');
  const location = host.city ? ' Finale à ' + host.city + (host.stadium ? ' · ' + host.stadium : '') + '.' : '';
  const dates = ' Du ' + dateLabel.format(Date.parse(host.opens)) + ' au ' + dateLabel.format(Date.parse(host.ends)) + '.';
  const body = (host.countries.length === 1 ? 'Pays hôte' : 'Pays hôtes') + ' · ' + countries + '.' + dates + location;
  const prefix = guide ? 'host-guide/' : 'host/';
  const title = guide ? 'Ton guide · ' + edition.name : 'Accueil · ' + edition.name;
  return message(prefix + edition.id, 'international_host', title, body, date);
 }

 function hostMail(state, from, to, includeToday) {
  return calendar(state, yearOf(from), yearOf(to) + 3).flatMap(edition => {
   const host = hostFor(edition);
   if (!host || host.announcementDate > to || host.announcementDate < from ||
    (!includeToday && host.announcementDate === from)) return [];
   return [hostMessage(edition, host, host.announcementDate, !!previousEdition(state, edition))];
  }).sort((a, b) => compare(a.date, b.date) || compare(a.id, b.id));
 }

 function announceNextHost(state, completed, date, mail) {
  if (completed.fixtures.some(fixture => !fixture.result)) return;
  const following = calendar(state, completed.year + 1, completed.year + 4)
   .find(edition => family(edition) === family(completed));
  const host = following && hostFor(following);
  if (host) mail.push(hostMessage(following, host, date));
 }

 function restore(state, templates) {
  return templates.map(template => competitions.restoreEdition(template.id, resultsFor(state, template)));
 }

 function storeResult(state, edition, fixtureId, result) {
  (state.results[edition.year] ??= {})[fixtureId] = result;
 }

 // Classement mondial World Rugby (30/11/2026, classement-mondial.json : 114 nations, points publics au
 // 30/11/2026 valables au début de la carrière). Méthode officielle d'échange de points à chaque test joué :
 // écart plafonné à 10, plus d'avantage du terrain depuis le 1er juillet 2026, x1,5 au-delà de 15 points
 // d'écart au score, x2 en Coupe du monde ; nation absente de la liste : 30 points. Les Lions ne sont pas
 // classés. L'historique simulé à la création ne compte pas (la liste réelle vaut au début de la carrière).
 // `state.rankings` ne garde que les nations qui ont joué depuis ; les autres restent à leurs points de départ.
 const startPoints = new Map(worldRanking.nations.map(row => [row.id, row.points]));
 const rules = worldRanking.rules;
 const basePoints = nation => startPoints.get(nation) ?? rules.newNationPoints;
 const pointsOf = (state, nation) => state.rankings && Object.hasOwn(state.rankings, nation) ? state.rankings[nation] : basePoints(nation);
 function rate(state, edition, fixture, result) {
  if (!state.rankings || !fixture?.homeId || !fixture.awayId || [fixture.homeId, fixture.awayId].includes(lions)) return;
  const home = pointsOf(state, fixture.homeId), away = pointsOf(state, fixture.awayId);
  const cap = rules.gapCap;
  const gap = Math.max(-cap, Math.min(cap, home + (fixture.neutralVenue ? 0 : rules.homeAdvantage) - away));
  const outcome = Math.sign(result.home - result.away);
  let change = outcome > 0 ? 1 - gap / cap : outcome < 0 ? -1 - gap / cap : -gap / cap;
  if (Math.abs(result.home - result.away) > rules.bigWinMargin) change *= rules.bigWinFactor;
  if (worldCup(edition.id)) change *= rules.worldCupFactor;
  const round = value => Math.round(Math.max(0, Math.min(150, value)) * 100) / 100;
  state.rankings[fixture.homeId] = round(home + change);
  state.rankings[fixture.awayId] = round(away - change);
 }
 function rankingPoints(state, ids) {
  return Object.fromEntries(ids.map(id => [id, pointsOf(state, id)]));
 }

 function pastThreshold(state, edition) {
  if (extraFamily(edition.id)) return state.extendedFrom;
  return edition.year < firstRecurringYear ? state.historyBefore : state.recurringFrom;
 }

 function seedHistory(state, templates, through) {
  for (const template of templates) {
   let edition = template;
   for (const fixture of template.fixtures) {
    if (fixture.date >= through) continue;
    const result = competitions.simulateResult(edition, fixture.id, { seed: state.seed });
    edition = competitions.recordResult(edition, fixture.id, result);
    storeResult(state, edition, fixture.id, result);
   }
  }
 }

 function archiveHistory(state, through) {
  const cutoff = archiveDate(through);
  state.callups = state.callups.filter(camp => camp.through >= cutoff);
  state.appearances = state.appearances.filter(row => {
   if (row.date >= cutoff) return true;
   const nation = state.archivedCaps[row.nation] ??= {};
   for (const id of row.playedIds) {
    const bucket = nation[callups.capBucket(id)] ??= {};
    bucket[id] = (Object.hasOwn(bucket, id) ? bucket[id] : 0) + 1;
   }
   return false;
  });
 }

 function windows(editions) {
  return editions.flatMap(edition => edition.teams.flatMap(team => {
   const forTeam = edition.fixtures.filter(fixture => involves(fixture, team.id));
   if (!forTeam.length) return [];
   const cup = worldCup(edition.id);
   const options = cup ? { worldCup: true, openingDate: edition.fixtures[0].date } : undefined;
   const periods = callups.releasePeriods(forTeam, options);
   if (cup) {
    const poolStage = edition.fixtures.filter(fixture => fixture.phase === 'pool');
    if (poolStage.some(fixture => !fixture.result)) {
     const through = shift(poolStage.map(fixture => fixture.date).sort().at(-1), 1);
     periods[0].through = through;
    }
   }
   return periods.map(period => ({ competitionId: edition.id, nation: team.id, ...period }));
  })).sort((a, b) => compare(a.from, b.from) || compare(campKey(a), campKey(b)));
 }

 function knownEligibility(id, nation, player = null) {
  if (nation === lions) return homeUnions.some(union => knownEligibility(id, union, player));
  if (typeof playerFacts.eligible === 'function') return playerFacts.eligible(id, nation, player);
  const documented = Object.hasOwn(facts, id) ? facts[id] : null;
  return documented?.seniorNation ? documented.seniorNation === nation :
   documented?.eligibilityNations?.includes(nation) === true;
 }

 // Les sélections avec les Lions n'attachent pas un joueur à une nation (règle 8).
 function representedNations(state) {
  const represented = new Map();
  for (const [nation, buckets] of Object.entries(state.archivedCaps ?? {})) {
   if (nation === lions) continue;
   for (const bucket of Object.values(buckets)) for (const id of Object.keys(bucket)) represented.set(id, nation);
  }
  for (const row of state.appearances) if (row.nation !== lions) for (const id of row.playedIds) represented.set(id, row.nation);
  return represented;
 }

 function mayRepresent(represented, id, nation) {
  if (!represented.has(id)) return true;
  return nation === lions ? homeUnions.includes(represented.get(id)) : represented.get(id) === nation;
 }

 function message(id, kind, title, body, date, nation) {
  return { id, kind, title, body, date, action: 'international', nation };
 }

 // Annonce de la liste (22/12/2026) : jours entre l'annonce du sélectionneur et le premier jour du rassemblement.
 const ANNONCE_JOURS = 10;

 // Joueurs que `nation` peut appeler pour `camp` au jour `date`, dans l'ordre du staff (mêmes règles que openCamps).
 function callable(state, camp, date, squad, represented, excludedIds = []) {
  return callups.availableCallups({
   players: squad, nation: camp.nation, date,
   unavailableIds: [...excludedIds, ...state.callups.filter(row => overlap(row, camp)).flatMap(row => row.playerIds)],
   isEligible: (player, id) => knownEligibility(player.id, id, player) && mayRepresent(represented, player.id, id),
  });
 }

 // Premier jour du rassemblement : la liste annoncée, chaque forfait (blessé, suspendu, parti, pris ailleurs) remplacé par le
 // premier choix du staff à la même famille de postes, sinon le premier choix tout court.
 function confirmList(state, camp, date, squad, represented, annonce) {
  const available = callable(state, camp, date, squad, represented);
  const free = new Set(available.map(player => player.id)), byId = new Map(squad.map(player => [player.id, player]));
  const taken = new Set(annonce.playerIds.filter(id => free.has(id)));
  const forfaits = [];
  const playerIds = annonce.playerIds.map(id => {
   if (free.has(id)) return id;
   const rest = available.filter(player => !taken.has(player.id));
   const next = rest.find(player => player.fam === byId.get(id)?.fam) ?? rest[0];
   check(next, 'Groupe international incomplet.');
   taken.add(next.id);
   forfaits.push([byId.get(id)?.name ?? null, next.name]);
   return next.id;
  });
  return { playerIds, forfaits };
 }

 // Liste en cours d'annonce : celle déjà tenue tant que son rassemblement n'a pas commencé, sinon la proposition du staff
 // pour le prochain rassemblement de `nation` s'il commence dans ANNONCE_JOURS jours au plus. null sinon (rassemblement en
 // cours compris : la suivante attend sa fin).
 function announceList(state, editions, date, lecture, nation, annonce) {
  if (!nation) return null;
  const future = windows(editions).filter(camp => camp.nation === nation && camp.from > date);
  if (annonce && annonce.nation === nation) {
   const camp = future.find(row => campKey(row) === campKey(annonce));
   if (camp) {
    // Joueur sorti du jeu depuis l'annonce (retraite, départ du monde suivi) : remplacé tout de suite par le premier choix
    // du staff, la liste garde sa taille. Blessés et suspendus restent : ils sont remplacés au premier jour (confirmList).
    const players = joueurs(lecture), squad = [...players, ...pool(nation, players)], connus = new Set(squad.map(player => player.id));
    if (annonce.playerIds.every(id => connus.has(id))) return { ...camp, playerIds: annonce.playerIds };
    const rest = callable(state, camp, date, squad, representedNations(state), annonce.playerIds);
    return { ...camp, playerIds: annonce.playerIds.map(id => {
     if (connus.has(id)) return id;
     const next = rest.shift();
     check(next, 'Groupe international incomplet.');
     return next.id;
    }) };
   }
  }
  const camp = future[0];
  if (!camp || shift(camp.from, -ANNONCE_JOURS) > date || state.callups.some(row => row.nation === nation && isActive(row, date))) return null;
  const represented = representedNations(state), players = joueurs(lecture);
  // Liste donnée dix jours avant : choisie sur le niveau et la forme en club, pas sur la condition du jour de l'annonce
  // (elle aura changé au premier jour ; un joueur fatigué ce jour-là n'est pas écarté).
  const frais = player => Number.isFinite(player.condition) ? { ...player, condition: 100 } : player;
  return { ...camp, playerIds: callups.selectCallups({
   players: [...players, ...pool(nation, players)].map(frais), nation, date, size: campSize(camp.competitionId),
   unavailableIds: state.callups.filter(row => overlap(row, camp)).flatMap(row => row.playerIds),
   isEligible: (player, id) => knownEligibility(player.id, id, player) && mayRepresent(represented, player.id, id),
  }) };
 }

 function openCamps(state, editions, date, lecture, managedNation, clubPlayerIds, mail, notifyActive = false, annonce = null) {
  const active = windows(editions).filter(camp => isActive(camp, date));
  const priority = camp => camp.nation === lions ? -1 : Number(camp.nation !== managedNation);
  active.sort((a, b) => compare(a.from, b.from) || priority(a) - priority(b) || compare(campKey(a), campKey(b)));
  let represented;
  for (const camp of active) {
   if (state.callups.some(row => campKey(row) === campKey(camp))) continue;
   represented ??= representedNations(state);
   const players = joueurs(lecture);
   const unavailableIds = state.callups.filter(row => overlap(row, camp)).flatMap(row => row.playerIds);
   const confirmed = annonce && camp.nation === managedNation && campKey(annonce) === campKey(camp)
    ? confirmList(state, camp, date, [...players, ...pool(camp.nation, players)], represented, annonce) : null;
   const playerIds = confirmed ? confirmed.playerIds : callups.selectCallups({
    players: [...players, ...pool(camp.nation, players)], nation: camp.nation, date,
    size: campSize(camp.competitionId), unavailableIds,
    isEligible: (player, nation) => knownEligibility(player.id, nation, player) && mayRepresent(represented, player.id, nation),
   });
   state.callups.push({ ...camp, playerIds });
   if (date !== camp.from && !notifyActive) continue;
   const key = campKey(camp);
   const nation = nations.get(camp.nation);
   if (camp.nation === managedNation) mail.push({ ...message(
    'camp/' + key, 'international_callup', 'Ton rassemblement international',
    'La sélection de ' + nation + ' est prête pour la fenêtre.', date, camp.nation
   ), ...(confirmed?.forfaits.length ? { forfaits: confirmed.forfaits } : {}) });
   const released = playerIds.filter(id => clubPlayerIds.has(id)).length;
   if (released) mail.push(message(
    'club-release/' + key, 'international_release', 'Convocations de ton club',
    released + (released === 1 ? ' joueur rejoint ' : ' joueurs rejoignent ') + nation + '.',
    date, camp.nation
   ));
  }
 }

 function refreshWindows(state, editions) {
  const current = new Map(windows(editions).map(camp => [campKey(camp), camp]));
  state.callups = state.callups.map(camp => {
   const period = current.get(campKey(camp));
   return period && period.through !== camp.through ? { ...camp, through: period.through } : camp;
  });
 }

 // Joueurs de la liste élite qui ont déjà joué 9 des 11 derniers tests de la France (le test à venir est le 12e).
 function capped(state, players, fixture, chosen) {
  const listed = players.filter(player => player.listeElite).map(player => player.id);
  if (!listed.length) return new Set();
  const last = state.appearances.filter(row => row.nation === 'FRA' && row.date < fixture.date)
   .sort((a, b) => compare(a.date, b.date) || compare(a.fixtureId, b.fixtureId)).slice(-11);
  const manual = new Set(chosen.filter(Boolean));
  return new Set(listed.filter(id => !manual.has(id) && last.filter(row => row.playedIds.includes(id)).length >= 9));
 }

 function nationalSheet(state, fixture, nation, players, preferredLineup = [], preferredReserves = []) {
  const camp = state.callups.find(row => row.competitionId === fixture.competitionId &&
   row.nation === nation && isActive(row, fixture.date));
  check(camp, 'Rassemblement international introuvable.');
  const reserves = pool(nation, players);
  const squad = [...players, ...reserves];
  // Protocole FFR-LNR 2026-27 (liste de 33, rapport RugbyPass : https://www.rugbypass.com/fr/news/liste-33-joueurs-xv-de-france-2027/) :
  // le XV de France fait jouer ces joueurs au maximum 9 fois sur les 12 tests de la saison. Fenêtre glissante de
  // 12 tests, bancs compris ; ligne directrice : ignorée pour un choix manuel du sélectionneur et si la feuille
  // ne peut pas être complétée sans eux.
  const rested = nation === 'FRA' ? capped(state, players, fixture, [...preferredLineup, ...preferredReserves]) : new Set();
  const options = { players: squad, calledIds: camp.playerIds.filter(id => !rested.has(id)), preferredLineup, preferredReserves };
  // Choix manuels gardés à leur place ; un renfort du vivier choisi (proposé quand les convoqués ne suffisent pas)
  // élargit aussi la liste, comme une feuille incomplète.
  const kept = sheet => sheet.complete && preferredLineup.every((id, i) => !id || sheet.lineup[i] === id) &&
   preferredReserves.every((id, i) => !id || sheet.reserves[i] === id);
  let sheet = callups.selectInternationalSheet(options);
  if (!kept(sheet) && rested.size) {
   options.calledIds = camp.playerIds;
   sheet = callups.selectInternationalSheet(options);
  }
  if (!kept(sheet)) {
   options.calledIds = [...new Set([...camp.playerIds, ...reserves.map(player => player.id)])];
   sheet = callups.selectInternationalSheet(options);
  }
  check(kept(sheet), 'Composition internationale invalide.');
  const byId = new Map(squad.map(player => [player.id, player]));
  return { sheet, byId, campIds: camp.playerIds, calledIds: options.calledIds };
 }

 // `imposed` (direct de la sélection dirigée, selection-direct.cjs) : feuilles, joueurs entrés et score du match joué au
 // moteur de match, recopiés tels quels (mêmes invariants que le score simulé : canonicalResult).
 function playFixture(state, edition, fixture, players, preferredNation = null, lineup, reserves, imposed = null) {
  const sides = [fixture.homeId, fixture.awayId].map(nation => {
   if (imposed) {
    const side = imposed.sides[nation];
    check(side && Array.isArray(side.lineup) && Array.isArray(side.reserves) && Array.isArray(side.playedIds), 'Feuille du direct invalide.');
    return { nation, sheet: { lineup: side.lineup.slice(), reserves: side.reserves.slice() }, strength: null, playedIds: side.playedIds.slice() };
   }
   const { sheet, byId } = nationalSheet(state, fixture, nation, players,
    nation === preferredNation ? lineup : undefined, nation === preferredNation ? reserves : undefined);
   const strength = sheet.lineup.reduce((sum, id, slot) => {
    const player = byId.get(id);
    return sum + (player.positionRatings?.[slot+1] ?? player.rating) * (0.5 + 0.005 * (player.condition ?? 100));
   }, 0) / 15;
   // Score-only simulation marks which bench players take the field.
   const seedText = state.seed + '/' + fixture.id + '/' + nation;
   const hash = [...seedText].reduce((value, letter) => Math.imul(value ^ letter.charCodeAt(0), 16777619), 2166136261) >>> 0;
   const playedIds = sheet.lineup.concat(sheet.reserves.slice(0, 4 + hash % 5));
   return { nation, sheet, strength, playedIds };
  });
  let result = imposed ? imposed.result : competitions.simulateResult(edition, fixture.id, {
   seed: state.seed, homeStrength: sides[0].strength, awayStrength: sides[1].strength,
  });
  const updated = competitions.recordResult(edition, fixture.id, result);
  // Score imposé : rangé sous sa forme canonique (winnerId, null pour un nul hors couperet), celle que relit `validate`.
  if (imposed) result = updated.fixtures.find(row => row.id === fixture.id).result;
  for (const { nation, sheet, playedIds } of sides) callups.recordInternationalAppearances(state.appearances, {
   fixtureId: fixture.id, date: fixture.date, nation, ...sheet, playedIds, completed: true,
  });
  storeResult(state, edition, fixture.id, result);
  state.rankings ??= {};
  rate(state, edition, updated.fixtures.find(row => row.id === fixture.id), result);
  return updated;
 }

 function initial(today, seed = 0) {
  check(validDate(today) && Number.isSafeInteger(seed), 'Date ou graine internationale invalide.');
  const state = { version: 3, date: today, historyBefore: today, recurringFrom: today, extendedFrom: today, seed, results: {}, appearances: [], callups: [], archivedCaps: {}, rankings: {} };
  seedHistory(state, calendar(state, 2026, yearOf(today)), today);
  return state;
 }

 function upgrade(state) {
  if (state.version === 3) return state;
  if (state.version === 2) {
   validate(state);
   // Calendrier complémentaire ajouté le 13/11/2026 : l'historique de l'année en
   // cours est rejoué sans participation, comme pour les éditions récurrentes.
   const next = { ...copy(state), version: 3, extendedFrom: state.date };
   const year = yearOf(state.date);
   seedHistory(next, calendar(next, year, year).filter(edition => extraFamily(edition.id)), state.date);
   return next;
  }
  validate(state);
  const next = { ...copy(state), version: 2, recurringFrom: state.date, results: {}, archivedCaps: {} };
  for (const template of historic) for (const [id, result] of Object.entries(resultsFor(state, template))) {
   storeResult(next, template, id, result);
  }
  const year = yearOf(state.date);
  if (year >= firstRecurringYear) seedHistory(next, calendar(next, year, year), state.date);
  archiveHistory(next, state.date);
  return upgrade(next);
 }

 function validate(state, { date } = {}) {
  const legacy = state?.version === 1;
  const extended = state?.version === 3;
  const keys = ['version', 'date', 'historyBefore', 'seed', 'results', 'appearances', 'callups'];
  check(shape(state, legacy ? keys : keys.concat('recurringFrom', 'archivedCaps', ...(extended ? ['extendedFrom'] : []),
   ...(!legacy && Object.hasOwn(state, 'rankings') ? ['rankings'] : []))) &&
   (!Object.hasOwn(state, 'rankings') || object(state.rankings) && Object.keys(state.rankings).length <= 400 &&
    Object.entries(state.rankings).every(([id, points]) => (nations.has(id) || startPoints.has(id)) && Number.isFinite(points) && points >= 0 && points <= 150)) &&
   (!extended || validDate(state.extendedFrom) && state.historyBefore <= state.extendedFrom && state.extendedFrom <= state.date) &&
   (legacy || [2, 3].includes(state.version) && validDate(state.recurringFrom) &&
    state.historyBefore <= state.recurringFrom && state.recurringFrom <= state.date && object(state.archivedCaps)) &&
   validDate(state.date) && validDate(state.historyBefore) &&
   state.historyBefore <= state.date && (date === undefined || state.date === date) &&
   Number.isSafeInteger(state.seed) && object(state.results) &&
   Array.isArray(state.callups) && state.callups.length <= 2000 &&
   Array.isArray(state.appearances) && state.appearances.length <= 2000 &&
   callups.validateInternationalAppearances(state.appearances), 'Historique international invalide.');
  const templates = calendar(state, 2026, legacy ? 2027 : yearOf(state.date));
  const fixtureYears = new Map(templates.flatMap(edition => edition.fixtures.map(fixture => [fixture.id, edition.year])));
  if (legacy) check(Object.keys(state.results).every(id => fixtureYears.has(id)), 'Résultat international invalide.');
  else for (const [year, rows] of Object.entries(state.results)) {
   check(object(rows) && Object.keys(rows).length > 0 &&
    Object.keys(rows).every(id => String(fixtureYears.get(id)) === year), 'Résultat international invalide.');
  }
  const editions = restore(state, templates);
  const all = editions.flatMap(edition => edition.fixtures);
  const byId = new Map(all.map(fixture => [fixture.id, fixture]));
  const expectedHistory = { seed: state.seed, results: {} };
  const core = templates.filter(edition => !extraFamily(edition.id));
  seedHistory(expectedHistory, core.filter(edition => edition.year < firstRecurringYear), state.historyBefore);
  if (!legacy) seedHistory(expectedHistory, core.filter(edition => edition.year >= firstRecurringYear), state.recurringFrom);
  if (extended) seedHistory(expectedHistory, templates.filter(edition => extraFamily(edition.id)), state.extendedFrom);
  const cutoff = legacy ? '2026-01-01' : archiveDate(state.date);
  const archiveMatches = new Map();
  for (const edition of editions) for (const fixture of edition.fixtures) {
   const { id, date, result } = fixture;
   const threshold = pastThreshold(state, edition);
   const saved = legacy ? state.results[id] : state.results[edition.year]?.[id];
   check(date >= state.date || result, 'Résultat international antérieur manquant.');
   check(!result || date <= state.date && sameResult(saved, result), 'Résultat international invalide.');
   if (date < threshold) check(result && sameResult(result, expectedHistory.results[edition.year]?.[id]), 'Historique international reconstruit invalide.');
   else if (result && date < cutoff) for (const nation of [fixture.homeId, fixture.awayId]) {
    archiveMatches.set(nation, (archiveMatches.get(nation) ?? 0) + 1);
   }
  }
  const expectedCamps = new Map(windows(editions.filter(edition => edition.year >= yearOf(cutoff))).map(camp => [campKey(camp), camp]));
  const seen = new Set();
  const assignments = new Map();
  const campsBySide = new Map();
  const rosterKeys = ['competitionId', 'nation', 'from', 'through', 'playerIds'];
  for (const camp of state.callups) {
   check(shape(camp, rosterKeys) && nations.has(camp.nation), 'Rassemblement international invalide.');
   const key = campKey(camp), expected = expectedCamps.get(key);
   check(expected && !seen.has(key) && camp.from <= state.date && camp.through === expected.through && camp.through >= cutoff &&
    Array.isArray(camp.playerIds) && camp.playerIds.length === campSize(camp.competitionId) &&
    new Set(camp.playerIds).size === camp.playerIds.length && camp.playerIds.every(id => validId(id) &&
     (isReserve(id, camp.nation) || addedPlayer(id) || knownEligibility(id, camp.nation))), 'Rassemblement international invalide.');
   seen.add(key);
   const side = camp.competitionId + '/' + camp.nation;
   if (!campsBySide.has(side)) campsBySide.set(side, []);
   campsBySide.get(side).push(camp);
   for (const id of camp.playerIds) {
    if (isReserve(id, camp.nation)) continue;
    const previous = assignments.get(id) ?? [];
    check(!previous.some(row => overlap(row, camp)), 'Deux convocations internationales simultanées.');
    assignments.set(id, previous.concat(camp));
   }
  }
  const recordedSides = new Set();
  const represented = new Map();
  for (const [nation, buckets] of Object.entries(state.archivedCaps ?? {})) {
   check(object(buckets) && archiveMatches.has(nation), 'Archives des sélections invalides.');
   const matches = archiveMatches.get(nation);
   let total = 0;
   for (const [group, bucket] of Object.entries(buckets)) {
    check(object(bucket), 'Archives des sélections invalides.');
    for (const [id, count] of Object.entries(bucket)) {
     check(validId(id) && group === callups.capBucket(id) && Number.isInteger(count) && count >= 1 && count <= matches &&
      (nation === lions || !represented.has(id)) && (isReserve(id, nation) || addedPlayer(id) || knownEligibility(id, nation)), 'Archives des sélections invalides.');
     total += count;
     if (nation !== lions) represented.set(id, nation);
    }
   }
   check(total >= matches * 15 && total <= matches * 23, 'Archives des sélections invalides.');
   archiveMatches.delete(nation);
  }
  check(archiveMatches.size === 0, 'Archives des sélections manquantes.');
  for (const row of state.appearances) {
   const fixture = byId.get(row.fixtureId);
   const template = fixture && templateCache.get(fixture.competitionId);
   const camp = (campsBySide.get(fixture?.competitionId + '/' + row.nation) ?? []).find(camp => isActive(camp, row.date));
   check(fixture?.result && fixture.date === row.date && row.date >= cutoff && row.date >= pastThreshold(state, template) &&
    involves(fixture, row.nation) && camp && row.playedIds.every(id => isReserve(id, row.nation) ||
    camp.playerIds.includes(id) && mayRepresent(represented, id, row.nation)),
   'Participation internationale invalide.');
   if (row.nation !== lions) for (const id of row.playedIds) represented.set(id, row.nation);
   recordedSides.add(row.fixtureId + '/' + row.nation);
  }
  for (const fixture of all) {
   if (!fixture.result || fixture.date < cutoff || fixture.date < pastThreshold(state, templateCache.get(fixture.competitionId))) continue;
   check([fixture.homeId, fixture.awayId].every(nation => recordedSides.has(fixture.id + '/' + nation)),
    'Participation internationale manquante.');
  }
  return true;
 }

 // `annonce` : liste déjà annoncée (ou null) ; absente (undefined) = carrière sans annonce, rien n'est calculé ni rendu.
 function advance(state, { from, to, players = [], managedNation = null, clubPlayerIds = [], notifyActive = false, annonce }) {
  check(validDate(from) && validDate(to) && from === state.date && from <= to &&
   (managedNation === null || nations.has(managedNation)), 'Avance internationale invalide.');
  const next = copy(upgrade(state));
  const editions = restore(next, calendar(next, yearOf(from) - 1, yearOf(to)));
  const dates = [...new Set([from, to, ...editions.flatMap(edition => edition.fixtures.map(fixture => fixture.date)),
   ...windows(editions).map(camp => camp.from)])].filter(date => from <= date && date <= to).sort();
  const mail = hostMail(next, from, to, notifyActive && from === to);
  const club = new Set(clubPlayerIds);
  const editionsByYear = new Map();
  for (const [index, edition] of editions.entries()) {
   if (!editionsByYear.has(edition.year)) editionsByYear.set(edition.year, []);
   editionsByYear.get(edition.year).push(index);
  }
  let currentYear = yearOf(from);
  for (const date of dates) {
   const year = yearOf(date);
   if (year !== currentYear) {
    archiveHistory(next, date);
    currentYear = year;
   }
   const indices = editionsByYear.get(year) ?? [];
   openCamps(next, indices.map(index => editions[index]), date, players, managedNation, club, mail, notifyActive && date === from, annonce ?? null);
   if (date === to) break;
   for (const i of indices) {
    const edition = editions[i];
    for (const { id } of edition.fixtures.filter(fixture => fixture.date === date)) {
     const fixture = editions[i].fixtures.find(row => row.id === id);
     if (fixture.result) continue;
     if (managedNation !== null && involves(fixture, managedNation)) {
      const error = Error('Joue ton match international avant de changer de jour.');
      Object.assign(error, { code: 'INTERNATIONAL_MATCH_PENDING', date, fixtureId: fixture.id });
      throw error;
     }
     check(fixture.homeId && fixture.awayId, 'Rencontre internationale encore sans équipes.');
     editions[i] = playFixture(next, editions[i], fixture, joueurs(players));
     refreshWindows(next, [editions[i]]);
     announceNextHost(next, editions[i], date, mail);
    }
   }
  }
  next.date = to;
  archiveHistory(next, to);
  mail.sort((a, b) => compare(a.date, b.date));
  return { state: next, mail, ...(annonce === undefined ? {} : { annonce: announceList(next, editions, to, players, managedNation, annonce) }) };
 }

 function play(state, { date, fixtureId, managedNation, players = [], lineup = [], reserves = [], imposed = null }) {
  check(validDate(date) && date === state.date && nations.has(managedNation), 'Match international indisponible.');
  check(Array.isArray(lineup) && lineup.length <= 15 && Array.isArray(reserves) && reserves.length <= 8 &&
   [...lineup, ...reserves].every(id => id == null || validId(id)), 'Composition internationale invalide.');
  const next = copy(upgrade(state));
  const editions = restore(next, calendar(next, yearOf(date), yearOf(date)));
  const i = editions.findIndex(edition => edition.fixtures.some(fixture => fixture.id === fixtureId));
  const fixture = editions[i]?.fixtures.find(fixture => fixture.id === fixtureId);
  check(fixture?.date === date && fixture.homeId && fixture.awayId && involves(fixture, managedNation),
   'Match international indisponible.');
  if (fixture.result) return { state, mail: [] };
  openCamps(next, editions, date, players, managedNation, new Set(), []);
  editions[i] = playFixture(next, editions[i], fixture, players, managedNation, lineup, reserves, imposed);
  refreshWindows(next, [editions[i]]);
  const result = next.results[yearOf(date)][fixture.id];
  const mail = [message('result/' + fixture.id, 'international_result', 'Résultat international',
   nations.get(fixture.homeId) + ' ' + result.home + ' – ' + result.away + ' ' + nations.get(fixture.awayId) + '.' +
   (typeof imposed?.compteRendu === 'string' && imposed.compteRendu ? ' ' + imposed.compteRendu : ''),
   date, managedNation)];
  announceNextHost(next, editions[i], date, mail);
  return { state: next, mail };
 }

 // Carrière déjà lancée : un joueur ajouté rangé dans le mauvais pays quitte la liste, et la sélection qu'il y a prise
 // passe à son remplaçant (sinon il resterait lié à ce pays pour toute la carrière).
 function repairCallups(state, players) {
  const added = new Map(players.filter(p => addedPlayer(p.id) && p.nationCode).map(p => [p.id, p]));
  if (!added.size) return state;
  const wrong = (id, nation) => added.has(id) && !knownEligibility(id, nation, added.get(id));
  if (!state.callups.some(camp => camp.playerIds.some(id => wrong(id, camp.nation)))) return state;
  const represented = representedNations(state);
  for (const [id, nation] of represented) if (wrong(id, nation)) represented.delete(id);
  const lists = state.callups.map(camp => ({ ...camp, playerIds: [...camp.playerIds] }));
  let appearances = state.appearances;
  for (const camp of lists) {
   for (const [index, id] of camp.playerIds.entries()) {
    if (!wrong(id, camp.nation)) continue;
    const next = callups.selectCallups({
     players: [...players, ...pool(camp.nation, players)], nation: camp.nation, date: state.date,
     size: campSize(camp.competitionId), unavailableIds: lists.filter(row => overlap(row, camp)).flatMap(row => row.playerIds),
     isEligible: (candidate, nation) => knownEligibility(candidate.id, nation, candidate) && mayRepresent(represented, candidate.id, nation),
    })[0];
    if (!next) continue;
    camp.playerIds[index] = next;
    appearances = appearances.map(row => row.nation === camp.nation && isActive(camp, row.date) && row.playedIds.includes(id) ?
     { ...row, playedIds: row.playedIds.map(played => played === id ? next : played) } : row);
   }
  }
  return { ...state, callups: lists, appearances };
 }

 // Groupe du sélectionneur (22/12/2026) : rassemblement en cours de `nation`, convoqués déjà alignés pendant ce
 // rassemblement (ils restent) et joueurs que le staff pourrait appeler à la place d'un autre, dans son ordre de choix.
 // Mêmes règles que la convocation automatique (openCamps). Lecture seule ; null hors rassemblement, sauf liste annoncée
 // (`annonce`), retouchée de la même façon avant le premier jour.
 function group(state, { nation, players = [], excludedIds = [], annonce = null }) {
  const camp = state.callups.find(row => row.nation === nation && isActive(row, state.date)) ?? annonce;
  if (!camp) return null;
  const played = new Set(state.appearances.filter(row => row.nation === nation && isActive(camp, row.date)).flatMap(row => row.playedIds));
  const squad = [...players, ...pool(nation, players)];
  const candidates = callable(state, camp, state.date, squad, representedNations(state), [...excludedIds, ...camp.playerIds]);
  return { camp, played: camp.playerIds.filter(id => played.has(id)), candidates, byId: new Map(squad.map(player => [player.id, player])) };
 }

 // Un convoqué sort, un joueur appelable prend sa place : le groupe garde sa taille. Rend {state, annonce} : l'un ou
 // l'autre change (rassemblement en cours, ou liste annoncée).
 function swapCallup(state, { nation, players = [], excludedIds = [], annonce = null, outId, inId }) {
  const current = group(state, { nation, players, excludedIds, annonce });
  check(current, 'Aucun rassemblement en cours.');
  check(current.camp.playerIds.includes(outId), 'Ce joueur n’est pas dans le groupe.');
  check(!current.played.includes(outId), 'Ce joueur a déjà joué pendant ce rassemblement.');
  check(current.candidates.some(player => player.id === inId), 'Ce joueur ne peut pas être appelé.');
  const camp = { ...current.camp, playerIds: current.camp.playerIds.map(id => id === outId ? inId : id) };
  if (current.camp === annonce) return { state, annonce: camp };
  return { state: { ...state, callups: state.callups.map(row => row === current.camp ? camp : row) }, annonce };
 }

 // Pressentis (30/11/2026) : pour la prochaine fenêtre (premières périodes qui commencent dans les 14 jours
 // suivant la plus proche), rang de chaque joueur du club dans la liste que le moteur choisirait aujourd'hui
 // (même tri que les convocations réelles : feuille de match puis forme, mêmes règles d'éligibilité).
 function prospects(state, editions, date, players, clubPlayerIds, annonce = null) {
  const club = new Set(clubPlayerIds);
  const future = windows(editions).filter(camp => camp.from > date && !state.callups.some(row => campKey(row) === campKey(camp)));
  if (!club.size || !future.length) return [];
  const limitDate = shift(future[0].from, 13);
  const represented = representedNations(state);
  const rows = [];
  for (const camp of future.filter(row => row.from <= limitDate)) {
   const unavailableIds = state.callups.filter(row => overlap(row, camp)).flatMap(row => row.playerIds);
   // Sélection dirigée, liste annoncée : c'est elle, plus une estimation.
   const ids = annonce && campKey(annonce) === campKey(camp) ? annonce.playerIds : callups.selectCallups({
    players: [...players, ...pool(camp.nation, players)], nation: camp.nation, date, size: 33, unavailableIds,
    isEligible: (player, nation) => knownEligibility(player.id, nation, player) && mayRepresent(represented, player.id, nation),
   });
   ids.forEach((id, rank) => { if (club.has(id)) rows.push({ playerId: id, nation: camp.nation, competitionId: camp.competitionId,
    from: camp.from, through: camp.through, rank, size: campSize(camp.competitionId), worldCup: worldCup(camp.competitionId) }); });
  }
  return rows;
 }

 // Listes encore à annoncer qui peuvent prendre un joueur du club (écran Disponibilités, 08/12/2026) : les fenêtres
 // sans liste, et les jours qu'ajouterait une rencontre dont les équipes restent à désigner (phase finale : un
 // rassemblement prolongé, ou un nouveau). Tant qu'un jour y figure, ses absents ne sont pas connus. Lecture seule.
 function pendingLists(state, editions, shown, clubPlayerIds, players = []) {
  const club = new Set(clubPlayerIds), byId = new Map(players.map(player => [player.id, player]));
  if (!club.size) return [];
  const represented = representedNations(state);
  const eligible = new Map();
  const mayCall = nation => {
   if (!eligible.has(nation)) eligible.set(nation, [...club].some(id => knownEligibility(id, nation, byId.get(id)) && mayRepresent(represented, id, nation)));
   return eligible.get(nation);
  };
  const announced = new Map(state.callups.filter(camp => camp.from <= shown).map(camp => [campKey(camp), camp]));
  const current = windows(editions);
  const rows = current.filter(camp => camp.through >= shown && !announced.has(campKey(camp)) && mayCall(camp.nation))
   .map(camp => ({ from: camp.from, through: camp.through }));
  for (const edition of editions) {
   const open = edition.fixtures.filter(fixture => !fixture.homeId || !fixture.awayId);
   if (!open.length) continue;
   const options = worldCup(edition.id) ? { worldCup: true, openingDate: edition.fixtures[0].date } : undefined;
   for (const team of edition.teams) {
    const known = current.filter(camp => camp.competitionId === edition.id && camp.nation === team.id);
    const forTeam = edition.fixtures.filter(fixture => involves(fixture, team.id));
    for (const period of callups.releasePeriods([...forTeam, ...open], options)) {
     let from = period.from, previous = null;
     // Jours en plus de ceux déjà au calendrier : après un rassemblement, c'est sa prolongation (une liste déjà
     // annoncée sans joueur du club ne peut plus en prendre) ; sinon une liste nouvelle.
     const add = through => {
      if (through < from || through < shown) return;
      const camp = previous && announced.get(campKey(previous));
      if (camp ? !camp.playerIds.some(id => club.has(id)) : !mayCall(team.id)) return;
      rows.push(previous ? { from, through, extension: true } : { from, through });
     };
     for (const row of known.filter(row => row.through >= period.from && row.from <= period.through)) {
      add(shift(row.from, -1));
      if (shift(row.through, 1) > from) from = shift(row.through, 1);
      previous = row;
     }
     add(period.through);
    }
   }
  }
  return rows;
 }

 function archivedTemplates(state, year) {
  const results = state.results[year] ?? {};
  return calendar(state, year, year).filter(template =>
   template.fixtures.every(fixture => Object.hasOwn(results, fixture.id)));
 }

 function editionView(state, edition, date) {
  return {
   id: edition.id, year: edition.year, name: edition.name, teams: edition.teams, fixtures: edition.fixtures,
   standings: competitions.standings(edition), outcome: competitions.editionOutcome(edition),
   ...(hostVisible(state, edition, date) ? { host: hostFor(edition) } : {}),
  };
 }

 function archivedEdition(state, id) {
  const current = upgrade(state);
  const year = Number(/-(\d{4})$/.exec(id)?.[1]);
  if (!(year >= 2026 && year < yearOf(current.date) - 1)) return null;
  const template = archivedTemplates(current, year).find(edition => edition.id === id);
  if (!template) return null;
  const edition = competitions.restoreEdition(id, resultsFor(current, template));
  return editionView(current, edition, current.date);
 }

 // `today` (avant-saison : jour du jeu antérieur à la date de la carrière) : rien de daté de ce jour ou plus tard
 // n'est montré comme joué ou arrivé. Lecture seule : seule la copie est filtrée (résultats copiés avant d'en retirer),
 // aucun tirage en plus.
 function project(state, { date = state.date, today = null, players = [], managedNation = null, clubPlayerIds = [], annonce = null } = {}) {
  const upgraded = upgrade(state);
  const early = !!today && today < date;
  const shown = early ? today : date;
  const snapshot = { ...upgraded, callups: copy(upgraded.callups), appearances: copy(upgraded.appearances),
   ...(early ? { results: copy(upgraded.results) } : {}) };
  const year = yearOf(date);
  const announced = calendar(snapshot, year + 2, year + 4)
   .filter(edition => hostVisible(snapshot, edition, shown));
  const templates = [...calendar(snapshot, year - 1, year + 1), ...announced];
  if (early) for (const edition of templates) for (const fixture of edition.fixtures) {
   if (fixture.date >= shown) delete snapshot.results[edition.year]?.[fixture.id];
  }
  const editions = restore(snapshot, templates);
  openCamps(snapshot, editions, date, players, managedNation, new Set(), []);
  const competitionViews = editions.map(edition => editionView(snapshot, edition, shown));
  const archivedEditions = Object.keys(snapshot.results).map(Number).filter(resultYear => resultYear < year - 1)
   .flatMap(resultYear => archivedTemplates(snapshot, resultYear).map(template => {
    const { id, year, name } = template;
    return { id, year, name, ...(hostVisible(snapshot, template, date) ? { hasHost: true } : {}) };
   }));
  const fixtureList = editions.flatMap(edition => edition.fixtures)
   .sort((a, b) => compare(a.date, b.date) || compare(a.kickoffLocal, b.kickoffLocal));
  const own = managedNation ? fixtureList.filter(fixture => involves(fixture, managedNation)) : [];
  // Avant-saison : le calendrier de la sélection n'avance pas, aucune rencontre n'est à jouer ce jour-là.
  const currentFixture = early ? null : own.find(fixture => fixture.date === date && fixture.homeId && fixture.awayId) ?? null;
  let nextFixture = own.find(fixture => (early ? fixture.date >= shown : fixture.date > date) && !fixture.result) ?? null;
  if (managedNation && !nextFixture) for (let nextYear = year + 2; nextYear <= Math.min(lastYear, year + 4); nextYear++) {
   const future = calendar(snapshot, nextYear, nextYear).flatMap(edition => edition.fixtures)
    .filter(fixture => involves(fixture, managedNation)).sort((a, b) => compare(a.date, b.date));
   if (future.length) { nextFixture = future[0]; break; }
  }
  // Un rassemblement n'est montré qu'à partir de son premier jour (les sélections restent calculées à `date`).
  const arrived = early ? snapshot.callups.filter(camp => camp.from <= shown) : snapshot.callups;
  const active = arrived.find(camp => camp.nation === managedNation && isActive(camp, shown));
  let squad = [], sheet = null;
  if (active) {
   const selection = nationalSheet(snapshot, currentFixture ?? { competitionId: active.competitionId, date: shown },
    managedNation, players);
   sheet = selection.sheet;
   // Le repos limite la suggestion automatique, les convoqués restent proposés en choix manuel.
   const selectableIds = new Set([...selection.campIds, ...selection.calledIds]);
   squad = Array.from(selectableIds, id => selection.byId.get(id)).filter(Boolean);
  }
  return {
   date, competitions: competitionViews, archivedEditions, fixtures: fixtureList, callups: arrived,
   releaseWindows: windows(editions), rankingPoints: rankingPoints(snapshot, [...new Set([...startPoints.keys(), ...nations.keys()])].filter(id => id !== lions)),
   prospects: prospects(snapshot, editions, date, players, clubPlayerIds, annonce),
   pendingLists: pendingLists(snapshot, editions, shown, clubPlayerIds, players),
   appearances: snapshot.appearances, currentFixture, nextFixture, squad: squad.map(player => ({
    id: player.id, name: player.name, pos: player.pos, fam: player.fam, age: player.age,
    rating: player.rating, condition: player.condition, injury: player.injury,
    nationalReserve: !!player.nationalReserve,
   })), sheet, choicesBySlot: sheet ? callups.selectInternationalChoices(squad) : null,
  };
 }

 // Feuille probable d'une nation (fiche d'une sélection). LECTURE SEULE : mêmes choix que les convocations (openCamps)
 // et que la feuille de match (nationalSheet), sur des copies de surface ; rien n'est écrit, aucun tirage.
 function probableSheet(state, { nation, date = state.date, players = [], preferredLineup = [], preferredReserves = [], annonce = null }) {
  check(validDate(date) && nations.has(nation), 'Sélection inconnue.');
  const current = upgrade(state);
  const editions = restore(current, calendar(current, yearOf(date), Math.min(lastYear, yearOf(date) + 1)));
  const fixture = editions.flatMap(edition => edition.fixtures)
   .filter(row => involves(row, nation) && row.date >= date && !row.result)
   .sort((a, b) => compare(a.date, b.date))[0] ?? null;
  let camp = current.callups.find(row => row.nation === nation && isActive(row, date)) ?? null;
  let callups_ = current.callups;
  let target = camp && { competitionId: camp.competitionId, date };
  if (!camp) {
   if (!fixture) return null;
   const period = windows(editions).find(row => row.nation === nation && row.competitionId === fixture.competitionId &&
    isActive(row, fixture.date)) ?? { competitionId: fixture.competitionId, nation, from: fixture.date, through: fixture.date };
   const represented = representedNations(current);
   const playerIds = annonce && campKey(annonce) === campKey(period) ? annonce.playerIds : callups.selectCallups({
    players: [...players, ...pool(nation)], nation, date, size: campSize(period.competitionId),
    unavailableIds: current.callups.filter(row => overlap(row, period)).flatMap(row => row.playerIds),
    isEligible: (player, id) => knownEligibility(player.id, id, player) && mayRepresent(represented, player.id, id),
   });
   camp = { ...period, playerIds };
   callups_ = [...current.callups, camp];
   target = { competitionId: period.competitionId, date: fixture.date };
  }
  const { sheet, byId } = nationalSheet({ ...current, callups: callups_ }, target, nation, players, preferredLineup, preferredReserves);
  return { called: current.callups.includes(camp), playerIds: camp.playerIds, lineup: sheet.lineup, byId };
 }

 function currentFixture(state, nation) {
  if (!nation) return null;
  const year = yearOf(state.date);
  const active = calendar(state, year, year).filter(edition => edition.fixtures.some(fixture => fixture.date === state.date));
  return restore(state, active).flatMap(edition => edition.fixtures)
   .find(fixture => fixture.date === state.date && !fixture.result && involves(fixture, nation)) ?? null;
 }

 // Feuilles des deux camps de la rencontre du jour (direct de la sélection dirigée) : même composition que la simulation
 // (nationalSheet), la sélection dirigée gardant les choix du sélectionneur ; joueurs du vivier compris (`renforts`).
 function sheets(state, { date, fixtureId, managedNation, players = [], lineup = [], reserves = [] }) {
  check(validDate(date) && date === state.date && nations.has(managedNation), 'Match international indisponible.');
  const next = copy(upgrade(state));
  const editions = restore(next, calendar(next, yearOf(date), yearOf(date)));
  const fixture = editions.flatMap(edition => edition.fixtures).find(row => row.id === fixtureId);
  check(fixture?.date === date && fixture.homeId && fixture.awayId && !fixture.result && involves(fixture, managedNation),
   'Match international indisponible.');
  openCamps(next, editions, date, players, managedNation, new Set(), []);
  return { fixture: copy(fixture), sides: [fixture.homeId, fixture.awayId].map(nation => {
   const { sheet, byId } = nationalSheet(next, fixture, nation, players,
    nation === managedNation ? lineup : undefined, nation === managedNation ? reserves : undefined);
   const ids = [...sheet.lineup, ...sheet.reserves];
   return { nation, lineup: sheet.lineup.slice(), reserves: sheet.reserves.slice(),
    renforts: ids.filter(id => byId.get(id)?.nationalReserve).map(id => copy(byId.get(id))) };
  }) };
 }

 // Joueurs entrés en jeu d'une rencontre jouée, par sélection : identifiant, et nom pour ceux du vivier (absents des clubs).
 function feuilleJouee(state, fixtureId, players = []) {
  return Object.fromEntries((state.appearances ?? []).filter(row => row.fixtureId === fixtureId).map(row => {
   const reserves = row.playedIds.some(id => isReserve(id, row.nation)) ? new Map(pool(row.nation, players).map(p => [p.id, p])) : new Map();
   return [row.nation, row.playedIds.map(id => reserves.has(id) ? { id, name: reserves.get(id).name, pos: reserves.get(id).pos, age: reserves.get(id).age } : { id })];
  }));
 }

 return Object.freeze({ initial, upgrade, feuilleJouee, repairCallups, group, swapCallup, validate, advance, play, sheets, project, probableSheet, currentFixture, archivedEdition,
  rankingPoints: (state, ids) => rankingPoints(state, ids) });
}

module.exports = { createInternationalCareer };
