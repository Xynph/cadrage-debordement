'use strict';
// Jetable (maquettes #1837) : carrière Monde menée à N journées de la fin du championnat ; exports + certitudes.
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('/home/user/cadrage-debordement/tests/helpers/carriere-monde.cjs');
const CERT = require(process.env.CERT_MODULE);
const [dir, club] = [process.argv[2], Number(process.argv[3] || 29)];
const gardes = (process.argv[4] || '4,3,2,1').split(',').map(Number); // journées restantes à photographier
const jeu = ouvrir({ seed: 4242, testVm: true, simulation: true });
function certitudes(model, leagueId) {
  const rows = model.league;
  const fx = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.worldMode.fixtures.filter(f=>f.competitionId==='${leagueId}'&&f.phase==='league').map(f=>[f.homeId,f.awayId,f.date]))`));
  const joues = new Map(rows.map(r => [r.id, r.played]));
  const parClub = new Map(rows.map(r => [r.id, []]));
  for (const f of fx.sort((a, b) => a[2].localeCompare(b[2]))) { parClub.get(f[0])?.push(f); parClub.get(f[1])?.push(f); }
  const restants = [];
  for (const f of fx) {
    const h = parClub.get(f[0]).indexOf(f) < joues.get(f[0]), a = parClub.get(f[1]).indexOf(f) < joues.get(f[1]);
    if (h !== a) throw new Error('match joué pour un seul club : ' + f);
    if (!h) restants.push({ homeId: f[0], awayId: f[1], date: f[2] });
  }
  const C = jeu.bridge.vm.run('typeof CDWorldCompetitions');
  const bareme = { victoire: 4, nul: 2, defaite: 0, bonusOffensif: true, bonusDefensif: true };
  const res = CERT.evaluer({ classement: rows.map(r => ({ clubId: r.id, points: r.points })), restants, bareme, zones: CERT.zonesDe(leagueId) });
  return { leagueId, restants, evalue: res };
}
try {
  let model = creer(jeu, club);
  for (let k = 0; k < 40; k++) {
    model = jusquAuMatch(jeu, model);
    const rows = model.league, n = rows.length, max = Math.max(...rows.map(r => r.played || 0)), reste = 2 * (n - 1) - max;
    console.error('match', k, 'date', model.meta.calendarToday, 'reste', reste, new Date().toISOString());
    if (gardes.includes(reste) && !fs.existsSync(path.join(dir, `r${reste}.json`))) {
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      fs.writeFileSync(path.join(dir, `r${reste}.json`), jeu.call('export').meta.exportText);
      fs.writeFileSync(path.join(dir, `r${reste}.cert.json`), JSON.stringify({ ...certitudes(model, model.meta.leagueId), date: model.meta.calendarToday, noms: Object.fromEntries(model.league.map(r => [r.id, r.name])), nous: model.club.id, next: model.next && { home: model.next.home?.id, away: model.next.away?.id, date: model.next.date } }, null, 1));
      console.error('EXPORT', reste);
      if (reste === Math.min(...gardes)) break;
    }
    model = jouerLeMatch(jeu, model);
    model = jusquALaSemaineSuivante(jeu, model);
  }
} finally { jeu.fermer(); }
