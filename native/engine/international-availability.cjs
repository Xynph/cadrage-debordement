'use strict';

// Read-only presentation of confirmed releases. Future windows never predict names.
// `pending` : listes encore à annoncer (international-career.pendingLists) ; leurs jours sortent en `unknown`.
const shift = (date, days) => new Date(Date.parse(date + 'T00:00:00Z') + days * 86400000).toISOString().slice(0, 10);
const compare = (a, b) => a < b ? -1 : a > b ? 1 : 0;

function projectAvailability({ date, clubManaged, clubId, players, callups, releaseWindows, editions, teams, clubReleaseFrom = camp => camp.from, pending = [] }) {
  const own = clubManaged ? players.filter(player => player.clubId === clubId) : [];
  const ownById = new Map(own.map(player => [player.id, player]));
  const nations = new Map(teams.map(team => [team.id, team.name]));
  const competitions = new Map(editions.map(edition => [edition.id, edition.name]));
  const details = camp => ({ nation: camp.nation, nationName: nations.get(camp.nation) ?? camp.nation,
    competitionId: camp.competitionId, competitionName: competitions.get(camp.competitionId) ?? camp.competitionId,
    from: clubReleaseFrom(camp), through: camp.through, returnDate: shift(camp.through, 1) });
  const active = new Map();
  // Convoqués que le club garde encore (jour de match avant la mise à disposition) : le départ est certain.
  const later = new Map();
  const confirmedByNation = new Map();
  for (const camp of callups) {
    if (camp.through < date) continue;
    const confirmed = camp.from <= date;
    const released = clubReleaseFrom(camp) <= date;
    if (!confirmed && !released) continue;
    const ids = confirmedByNation.get(camp.nation) ?? new Set();
    for (const id of camp.playerIds) {
      const player = ownById.get(id);
      if (!player) continue;
      if (confirmed) ids.add(id);
      if (!released) { if (!(later.get(id)?.from <= clubReleaseFrom(camp))) later.set(id, { id, name: player.name, pos: player.pos, ...details(camp) }); continue; }
      if (active.get(id)?.through >= camp.through) continue;
      active.set(id, { id, name: player.name, pos: player.pos, ...details(camp) });
    }
    if (ids.size) confirmedByNation.set(camp.nation, ids);
  }
  const absent = [...active.values()].sort((a, b) => compare(a.returnDate, b.returnDate) || compare(a.name, b.name) || compare(a.id, b.id));
  const byPosition = new Map();
  for (const player of own) {
    const position = player.pos;
    if (!byPosition.has(position)) byPosition.set(position, { position, total: 0, available: 0, called: 0, injured: 0 });
    const group = byPosition.get(position);
    group.total++;
    if (active.has(player.id)) group.called++;
    if (player.injury > 0) group.injured++;
    if (!active.has(player.id) && !(player.injury > 0) && !(player.suspension > 0)) group.available++;
  }
  const positions = [...byPosition.values()].filter(group => group.called > 0)
    .sort((a, b) => a.available - b.available || b.called - a.called || compare(a.position, b.position));
  const horizonDate = shift(date, 90);
  const groups = new Map();
  for (const window of releaseWindows) {
    if (window.from <= date || window.from > horizonDate) continue;
    const key = [window.competitionId, window.from, window.through].join('/');
    if (!groups.has(key)) groups.set(key, { competitionId: window.competitionId,
      competitionName: competitions.get(window.competitionId) ?? window.competitionId,
      from: window.from, through: window.through, nations: [] });
    const group = groups.get(key);
    if (!group.nations.some(nation => nation.id === window.nation)) group.nations.push({ id: window.nation, name: nations.get(window.nation) ?? window.nation });
  }
  const windows = [...groups.values()].sort((a, b) => compare(a.from, b.from) || compare(a.competitionId, b.competitionId) || compare(a.through, b.through));
  for (const window of windows) window.nations.sort((a, b) => compare(a.name, b.name));
  const returned = new Map();
  for (const camp of callups) {
    const returnDate = shift(camp.through, 1);
    if (returnDate > date || returnDate < shift(date, -6)) continue;
    for (const id of camp.playerIds) {
      const player = ownById.get(id);
      if (!player || active.has(id) || returned.get(id)?.returnDate >= returnDate) continue;
      returned.set(id, { id, name: player.name, pos: player.pos, ...details(camp) });
    }
  }
  const announced = [...later.values()].filter(item => !active.has(item.id))
    .sort((a, b) => compare(a.from, b.from) || compare(a.name, b.name) || compare(a.id, b.id));
  // Même règle de mise à disposition que pour les convoqués ; une prolongation, elle, ne laisse pas de jour au club.
  const unknown = [];
  const open = pending.map(row => ({ from: row.extension ? row.from : clubReleaseFrom(row), through: row.through }))
    .filter(row => clubManaged && row.through >= date && row.from <= row.through).sort((a, b) => compare(a.from, b.from));
  for (const row of open) {
    const last = unknown.at(-1);
    if (!last || row.from > shift(last.through, 1)) unknown.push(row);
    else if (row.through > last.through) last.through = row.through;
  }
  return { ...(announced.length ? { announced } : {}), ...(unknown.length ? { unknown } : {}), date, clubManaged: !!clubManaged, absentCount: absent.length, nextReturn: absent[0]?.returnDate ?? null,
    clubCallupCounts: Object.fromEntries([...confirmedByNation].map(([nation, ids]) => [nation, ids.size])),
    positions, players: absent, horizonDate, windows,
    returned: [...returned.values()].sort((a, b) => compare(b.returnDate, a.returnDate) || compare(a.id, b.id)) };
}

module.exports = { projectAvailability };
