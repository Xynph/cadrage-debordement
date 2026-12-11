'use strict';
// Amical d'un club de Division fédérale française (Nationale, 11/12/2026) : le banc suit le règlement de la division,
// comme en championnat (FFR 2026-27, règle 3) : pilier manquant, feuille à 22 proposée et jouée ; l'adversaire reste
// à 23. Carrière Monde, départ « Reprise des premiers clubs », feuille « Je fais moi-même ».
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

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-banc-22-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

test('Division fédérale française : feuille à 22 en amical (pilier manquant), adversaire à 23', { timeout: 900000 }, () => {
  const jeu = A.ouvrir(path.join(racine, 'nationale'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 88, start: 'premiers-clubs', detailedLeagues: [], feuille: 'manuel' });
    model = settleClubMeetings(model, jeu.call);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    assert.equal(A.lire(jeu, 'CDWorldCareer.leagueId(S,S.club)'), 'nationale');
    const date = A.lire(jeu, 'S.reprise.amicaux.matchs[0].date');
    for (let i = 0; i < 80 && model.meta.calendarToday < date; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    assert.equal(model.meta.calendarToday, date);
    assert.equal(model.next.competitionId, 'amical');
    model = jeu.call('auto_lineup');
    // Plus aucun pilier gauche valide hors du titulaire : la place 17 reste vide.
    jeu.bridge.vm.run(`(()=>{const c=S.clubs[S.club],starter=S.lineup[0];
     for(const p of c.players)if(p.id!==starter&&(p.pos==='Pilier gauche'||p.nationaleQualifications?.includes('Pilier gauche')))p.injury=3;
     S.reserves[1]=null;})()`);
    model = jeu.call('snapshot');
    assert.deepEqual(model.selection.reducedBench, { size: 22, vacantNumber: 17 }, 'feuille à 22 proposée');
    assert.equal(model.meta.calendarCadence.feuille.requis, 22);
    model = skipMatchTalk(jeu.call('begin_match', { reducedBench: true }), jeu.call);
    assert.ok(model.live, 'coup d’envoi à 22');
    assert.equal(model.live.nominationSize, 22);
    const feuilles = A.lire(jeu, 'S.live.sheets.map(sh=>[...sh.initial,...sh.bench].filter(Boolean).length)');
    const side = A.lire(jeu, 'S.live.userSide');
    assert.equal(feuilles[side], 22);
    assert.equal(feuilles[1 - side], 23, 'adversaire complet');
    assert.deepEqual(A.lire(jeu, 'S.live.nationaleReducedBench'), { vacantNumber: 17 });
    // Sauvegarde en plein amical à 22 : validée comme en championnat.
    jeu.bridge.vm.run('validateCareer(JSON.parse(JSON.stringify(S)))');
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    assert.ok(!model.live);
    assert.ok(A.lire(jeu, 'S.reprise.amicaux.matchs[0].r'), 'amical disputé à 22');
  } finally { try { jeu.bridge.close(); } catch { /* déjà fermé */ } }
});
