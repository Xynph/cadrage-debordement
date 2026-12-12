'use strict';
// Amical de saison 2 (11/12/2026), carrière Monde, club 9, feuille « Je fais moi-même » : la proposition du staff
// (auto_lineup) ne met jamais sur la feuille un international encore en tournée d'été (« En sélection »), et le coup
// d'envoi ouvre le direct sans recomposer à la main.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '0';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');
const { STOPS } = require('../native/engine/continuer.cjs');

const ignorer = Object.keys(STOPS).filter(k => !STOPS[k].mandatory);

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-saison2-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

test('Amical de saison 2 : la proposition du staff écarte les internationaux en tournée, coup d’envoi direct', { timeout: 900000 }, () => {
  const jeu = A.ouvrir(path.join(racine, 'castres'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
    model = jeu.regler(settleClubMeetings(model, jeu.call));
    // Saison 1 vécue : le quota JIFF est en place dès la première semaine officielle (jiff.cjs, beforeWeek).
    jeu.bridge.vm.run('CDJiff.beforeWeek(S)');
    assert.equal(A.lire(jeu, 'S.jiff?.version'), 1);
    cloreSaison(code => jeu.bridge.vm.run(code));
    // Bascule par le moteur, sans vivre les journées d'intersaison des sélections.
    jeu.bridge.vm.run('advanceSeason()');
    model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.meta.season, 2);
    if (A.lire(jeu, 'S.reprise.program') === null) model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const date = A.lire(jeu, 'S.reprise.amicaux.matchs[0].date');
    // « Continuer » jusqu'à l'amical (arrêts obligatoires seulement), comme le manager.
    for (let i = 0; i < 80 && model.meta.calendarToday < date; i++) model = jeu.regler(jeu.call('advance_until_event', { fromDate: jeu.regler(model).meta.calendarToday, stops: { messages: 'aucun', ignorer } }));
    assert.equal(model.meta.calendarToday, date);
    assert.equal(model.next.competitionId, 'amical');
    const touristes = A.lire(jeu, `CDReprise.absentsAmical(S,${JSON.stringify(date)})`).flatMap(a => a.playerIds).filter(id => model.squad.some(p => p.id === id));
    assert.ok(touristes.length > 0, 'des internationaux encore en tournée');
    model = jeu.call('auto_lineup');
    const feuille = [...model.lineup, ...model.reserves];
    assert.deepEqual(feuille.filter(id => touristes.includes(id)), [], 'aucun touriste dans la proposition du staff');
    assert.equal(feuille.filter(Boolean).length, 23);
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.ok(model.live, 'coup d’envoi sans recomposer');
    // Quota JIFF complété le jour de l'amical : seuls les touristes seraient JIFF hors de la feuille ; ils restent dehors.
    const complete = A.lire(jeu, `(()=>{const t=${JSON.stringify(touristes)},c=S.clubs[S.club],sh={lineup:S.lineup.slice(),bench:S.reserves.slice()};
     for(const p of c.players)CDJiff.setStatus(S,p.id,t.includes(p.id)?[1,0,5]:[0,0,0]);
     const r=CDJiff.comply(S,c,sh);return [...r.lineup,...r.bench].filter(id=>t.includes(id));})()`);
    assert.deepEqual(complete, [], 'quota JIFF complété sans touriste');
  } finally { try { jeu.bridge.close(); } catch { /* déjà fermé */ } }
});
