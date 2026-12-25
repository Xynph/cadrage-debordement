'use strict';
// Banc v1 et carrière d'avant le lot (décision du directeur, 04/12/2026) : une vraie partie Monde du jeu de base
// (fixture de reprise-base-dettes-monde.cjs, moteur eb853747e) reprend son journal puis continue sur le lot.
// Les rencontres déjà au calendrier gardent l'ancien banc, match du club et matchs de l'IA compris : la suite de la
// partie retrouve la graine de la partie d'origine. Les rencontres mises au calendrier ensuite par le lot ont la
// Règle 3 (huit remplacements définitifs), et leurs matchs de l'IA aussi.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test } = require('node:test');
const { FILE } = require('../native/engine/action-journal.cjs');
const M = require('./helpers/carriere-monde.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'reprise-dettes-base-eb853747e.json.br'))).toString('utf8'));
const marques = jeu => JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ total: S.worldMode.fixtures.length,
  marquees: S.worldMode.fixtures.filter(f => f.bancVersion !== undefined).length, direct: S.live ? S.live.bancVersion ?? 0 : null })`));

test('Ancienne carrière continuée sur le lot : ancien banc pour son calendrier, Règle 3 pour les rencontres ajoutées', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-ancienne-carriere-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  fs.mkdirSync(profil(racine), { recursive: true });
  fs.writeFileSync(path.join(profil(racine), 'donnees.json'), fixture.donnees);
  fs.writeFileSync(path.join(profil(racine), FILE), fixture.journal);
  const jeu = M.ouvrir({ dataDir: racine, ...fixture.options, testVm: true, leanModel: true });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.equal(notice?.alert, false, notice?.text);
    assert.equal(jeu.bridge.vm.seed(), fixture.continue1.graine, 'journal du jeu de base repris à l’identique');
    // Témoin enregistré avant attributionMatch et realismeMatchs : la suite se joue avec l'attribution d'alors.
    jeu.bridge.vm.run('globalThis.nativeAncienAttribution=true;globalThis.nativeAncienRealisme=true');
    const depart = marques(jeu);
    assert.equal(depart.marquees, 0, 'calendrier d’avant le lot sans version du banc');
    // Suite de la partie d'origine : le match du club, déjà au calendrier, part avec l'ancien banc.
    let direct = null;
    for (const { command, payload } of fixture.suite) {
      jeu.call(command, payload);
      if (command === 'begin_match') direct = marques(jeu).direct;
    }
    assert.equal(direct, 0, 'match du club : ancien banc');
    assert.equal(marques(jeu).marquees, 0, 'aucune rencontre ancienne passée en banc v1');
    assert.equal(jeu.bridge.vm.seed(), fixture.continue2.graine, 'suite de la partie (matchs de l’IA compris) identique à l’origine');

    // Calendrier complété par le lot : résultats valides posés semaine après semaine jusqu'aux rencontres suivantes.
    const bilan = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const calendrier = (${worldCareer.toString()})(CDWorldCareer.edition(S), CDWorldCareer.active,
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const anciennes = new Set(S.worldMode.fixtures.map(f => f.id));
      const ia = () => CDWorldCareer.fixtures(S).find(f => ![f.homeId, f.awayId].includes(S.club));
      const regime = f => createRugbyMatch([f.homeId, f.awayId], null, true).bancVersion ?? 0;
      const premiere = ia(), ancienMatch = regime(premiere);
      let neuve = null;
      for (let garde = 0; garde < 60 && !neuve; garde++) {
        for (const f of CDWorldCareer.fixtures(S)) {
          const homeWins = f.homeId < f.awayId, stats = [makeStats(), makeStats()];
          for (const st of stats) st.conversions = st.conversionAttempts = 1;
          stats[homeWins ? 0 : 1].goals = stats[homeWins ? 0 : 1].goalAttempts = 1;
          const r = { pair: [f.homeId, f.awayId], score: homeWins ? [10, 7] : [7, 10], tries: [1, 1], stats, weather: 'Sec', duration: 80 };
          if (f.phase !== 'league' && f.phase !== 'pool') {
            r.winner = homeWins ? f.homeId : f.awayId;
            r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
          }
          S.history.push(CDWorldCareer.multiplex(S).entry(f, r));
        }
        S.worldMode.week++;
        calendrier.planStages(S);
        calendrier.sync(S);
        neuve = CDWorldCareer.fixtures(S).find(f => !anciennes.has(f.id) && ![f.homeId, f.awayId].includes(S.club)) || null;
      }
      const ajoutees = S.worldMode.fixtures.filter(f => !anciennes.has(f.id));
      return { anciennes: anciennes.size, anciennesMarquees: S.worldMode.fixtures.filter(f => anciennes.has(f.id) && f.bancVersion !== undefined).length,
        ajoutees: ajoutees.length, ajouteesMarquees: ajoutees.filter(f => f.bancVersion === 1).length,
        ancienMatch, nouveauMatch: neuve ? regime(neuve) : null, neuve: neuve && neuve.competitionId + ':' + neuve.phase };
    })())`));
    assert.equal(bilan.anciennesMarquees, 0, 'rencontres d’avant le lot : ancien banc');
    assert.ok(bilan.ajoutees > 0 && bilan.ajouteesMarquees === bilan.ajoutees, 'rencontres ajoutées par le lot en banc v1 : ' + JSON.stringify(bilan));
    assert.equal(bilan.ancienMatch, 0, 'match de l’IA d’une rencontre ancienne : ancien banc');
    assert.equal(bilan.nouveauMatch, 1, 'match de l’IA d’une rencontre ajoutée : banc v1');
    t.diagnostic(`Graine ${jeu.bridge.vm.seed()} ; ${bilan.anciennes} rencontres anciennes sans version, ${bilan.ajouteesMarquees}/${bilan.ajoutees} ajoutées en Règle 3 (${bilan.neuve}).`);
  } finally { jeu.bridge.close(); }
});
