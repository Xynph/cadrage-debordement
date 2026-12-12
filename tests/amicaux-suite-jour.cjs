'use strict';
// Jour d'un amical (11/12/2026), carrière Monde, club 9, départ « Reprise des premiers clubs », feuille « Je fais moi-même » :
//  - internationaux encore en tournée d'été : « En sélection » sur la feuille, refusés ;
//  - amical joué : carton rouge sans suspension officielle, blessure enregistrée et annoncée, compté une seule fois.
// Météo de la veille et « Quitter » en plein amical : tests/amicaux-suite-veille.cjs ; saison 2 :
// tests/amicaux-saison2-touristes.cjs ; feuille à 22 : tests/amicaux-banc-22.cjs.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
// Vraie règle de la feuille (composition « comme FM ») : jamais la feuille historique du harnais.
process.env.CD_HARNAIS_FEUILLE_HISTORIQUE = '0';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-jour-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

const amicaux = jeu => A.lire(jeu, 'S.reprise.amicaux');
const officiel = jeu => A.lire(jeu, '[S.history.length,S.worldMode.fixtures.length,S.clubs[S.club].points,S.clubs[S.club].played,S.round]');

test('Amical : touristes en sélection, rouge sans suspension, blessure enregistrée, compté une fois', { timeout: 900000 }, () => {
  const jeu = A.ouvrir(path.join(racine, 'castres'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
    model = settleClubMeetings(model, jeu.call);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const date = amicaux(jeu).matchs[0].date;
    for (let i = 0; i < 80 && model.meta.calendarToday < date; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    assert.equal(model.meta.calendarToday, date);
    model = jeu.regler(model);
    assert.equal(model.next.competitionId, 'amical');

    // Internationaux de la tournée d'été : « En sélection » et refusés sur la feuille.
    const touristes = A.lire(jeu, `CDReprise.absentsAmical(S,${JSON.stringify(date)})`).flatMap(a => a.playerIds).filter(id => model.squad.some(p => p.id === id));
    assert.ok(touristes.length > 0, 'des internationaux encore en tournée');
    for (const id of touristes) assert.equal(model.squad.find(p => p.id === id).playerFacts?.onInternationalDuty, true, 'en sélection : ' + id);
    assert.equal(jeu.brut('set_lineup', { slot: 22, playerId: touristes[0] }).ok, false, 'touriste refusé sur la feuille');
    assert.ok(model.squad.filter(p => !touristes.includes(p.id)).every(p => p.playerFacts?.onInternationalDuty !== true), 'les autres restent disponibles');

    // Amical joué jusqu'au bout.
    const avant = officiel(jeu);
    model = jeu.call('auto_lineup');
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    assert.ok(model.live?.finished, 'match terminé');
    // Carton rouge et blessure (premier tirage des blessures forcé à la validation).
    const side = A.lire(jeu, 'S.live.userSide');
    const expulse = A.lire(jeu, `S.live.sheets[${side}].used.find(id=>(S.live.sheets[${side}].minutes[id]||0)>0)`);
    const discipline = A.lire(jeu, 'S.suspensionsCartons??null');
    jeu.bridge.vm.run(`S.live.sheets[${side}].sentOff=[...(S.live.sheets[${side}].sentOff||[]),${JSON.stringify(expulse)}];globalThis.__blessures=applyMatchInjuries;applyMatchInjuries=function(){const h=Math.random;let n=0;Math.random=()=>n++===0?0.001:h();try{return globalThis.__blessures.apply(this,arguments);}finally{Math.random=h;}};`);
    try { model = skipMatchTalk(jeu.call('finish_round'), jeu.call); }
    finally { jeu.bridge.vm.run('applyMatchInjuries=globalThis.__blessures;'); }
    model = jeu.regler(model);
    assert.ok(!model.live, 'amical validé');
    const r = amicaux(jeu).matchs[0].r;
    assert.ok(r && r.blesses.length > 0, 'blessures de l’amical enregistrées');
    const blesse = A.lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(r.blesses[0].id)})`);
    assert.ok(blesse.injury > 0 && blesse.injuryOrigin?.date === date, 'blessure avec son origine');
    assert.ok(A.lire(jeu, 'S.news').some(x => x.startsWith('Match amical 1/3 : ') && /Blessé/u.test(x)), 'courrier avec les blessés');
    assert.equal(A.lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(expulse)}).suspension||0`), 0, 'aucune suspension après un rouge en amical');
    assert.deepEqual(A.lire(jeu, 'S.suspensionsCartons??null'), discipline, 'aucun antécédent disciplinaire');
    assert.equal(A.lire(jeu, 'S.news').filter(x => /suspension/u.test(x)).length, 0, 'aucun courrier de suspension');
    assert.equal(model.meta.calendarCadence.matchReady, false, 'l’amical joué n’attend plus');
    const b = amicaux(jeu);
    assert.ok(b.matchs[0].r && b.matchs.slice(1).every(m => m.r === null), 'un seul amical disputé');
    assert.equal(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical 1/3 : ')).length, 1, 'un seul courrier pour l’amical');
    assert.deepEqual(officiel(jeu), avant, 'ni historique, ni classement, ni calendrier officiel');
  } finally { try { jeu.bridge.close(); } catch { /* déjà fermé */ } }
});
