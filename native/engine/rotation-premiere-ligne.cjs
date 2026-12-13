'use strict';

// Repère sur l'effectif actuel. L'ordre des maillots est celui de la feuille (1, 2, 3, 16, 17, 18).
module.exports = function rotationPremiereLigne({ today, clubId, calendar, squad, selection, roster, tour, releaseOn, assignFront, currentFixtureId }) {
 const shift = date => new Date(Date.parse(date + 'T00:00:00Z') + 86400000).toISOString().slice(0, 10);
 const fixtures = calendar.filter(fixture => !fixture.played && fixture.date >= today).slice(0, 3);
 const horizon = fixtures.at(-1)?.date ?? today;
 const slots = selection.slots.filter(slot => [1, 2, 3].includes(slot.positionNumber));
 const absences = [];
 const rawById = new Map(roster.map(player => [player.id, player]));
 const players = squad.filter(player => player.qualifiedFrontRowPositions?.length);
 const tourById = new Map(tour.map(player => [player.id, player]));
 const injured = player => player.injury > 0;
 const suspended = player => rawById.get(player.id)?.suspension > 0;
 const release = (id, date) => {
  const summer = tourById.get(id);
  const camp = releaseOn(id, date);
  if (summer && date >= summer.from && date <= summer.through && (!camp || summer.through >= camp.through)) return summer;
  return camp;
 };
 // Deux camps sans jour libre ou des congés qui suivent un rassemblement forment une seule absence.
 function releaseEnd(id, camp) {
  let date;
  let uncertain = false;
  do {
   uncertain ||= camp.competitionId?.startsWith('rugby-world-cup-') === true;
   date = shift(camp.through);
   camp = release(id, date);
  } while (camp && camp.through >= date);
  return { date, uncertain };
 }
 function coverage(date, fixtureId, now = false) {
  const pool = [];
  for (const player of players) {
   const camp = release(player.id, date);
   if (camp) {
    const end = releaseEnd(player.id, camp);
    absences.push({ id: player.id, at: date, returnDate: end.uncertain ? null : end.date });
   }
   const loan = rawById.get(player.id)?.espoirLoan;
   const forFixture = typeof loan === 'string' ? loan : currentFixtureId;
   if (!camp && !injured(player) && !suspended(player) && (!player.calledUp || (fixtureId && forFixture === fixtureId))) pool.push(player);
  }
  const slotNumbers = slots.map(slot => slot.slot);
  const options = new Map(slots.map(slot => [
   slot.slot,
   pool.filter(player => player.qualifiedFrontRowPositions.includes(slot.positionNumber))
    .sort((a, b) => Number(b.id === slot.playerId) - Number(a.id === slot.playerId)),
  ]));
  const assigned = assignFront(options, slotNumbers);
  return [1, 2, 3].map(position => {
   const [starter, reserve] = slots.filter(slot => slot.positionNumber === position);
   const current = slot => options.get(slot.slot).some(player => player.id === slot.playerId) ? slot.playerId : null;
   return { position, starter: assigned.get(starter.slot) ?? null, reserve: assigned.get(reserve.slot) ?? null,
    ...(now ? { selectedStarter: current(starter), selectedReserve: current(reserve) } : {}) };
  });
 }
 const current = coverage(today, currentFixtureId, true);
 const games = fixtures.map(fixture => ({ id: fixture.id, date: fixture.date,
  opponentId: (fixture.home.id === clubId ? fixture.away : fixture.home).id,
  positions: coverage(fixture.date, fixture.id) }));
 const threshold = selection.fatigue?.threshold ?? 70;
 const fatigue = players.filter(player => player.condition < threshold).map(player => player.id);
 const medical = players.filter(player => injured(player) || suspended(player)).map(player => ({
  id: player.id, kind: injured(player) ? 'injury' : 'suspension',
 }));
 const releases = [];
 for (const item of absences) {
  const previous = releases.find(row => row.id === item.id && row.returnDate === item.returnDate);
  if (previous) {
   if (!previous.dates.includes(item.at)) previous.dates.push(item.at);
  } else releases.push({ id: item.id, returnDate: item.returnDate, dates: [item.at] });
 }
 const short = games.flatMap(game => game.positions).find(row => !row.reserve || !row.starter);
 const tired = current.find(row => fatigue.includes(row.selectedStarter) && row.selectedReserve &&
  !fatigue.includes(row.selectedReserve));
 return { today, current, games, medical, releases, fatigue,
  advice: short ? { position: short.position, kind: 'depth' } :
   tired && horizon > today ? { position: tired.position, kind: 'rest', id: tired.selectedStarter } : null };
};
