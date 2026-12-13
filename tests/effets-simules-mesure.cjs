'use strict';
// Effets des matchs simulés (lot F1, 05/12/2026) : le suivi « de loin » fatigue et blesse comme le suivi en détail.
// Référence du moteur complet (mesure du 05/12/2026, temp/eclairage-matchs-fatigue-20261205.md, 3 656 équipes-matchs IA,
// 81 482 joueurs alignés, carrières Monde graine 4242) : 4,26 blessures pour 100 joueurs alignés, condition −32,1 pour
// 80 minutes. Avant ce lot, le suivi de loin en donnait 2,98 et −22,6 (598 équipes-matchs). Cible : ±15 %.
// Carrière Monde world-champ, club 102, graine 4242, tous les autres championnats suivis de loin, SEMAINES semaines.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');

const REFERENCE = { blessures100: 4.26, condition80: 32.1 }, TOLERANCE = .15;
const SEMAINES = Number(process.env.CD_EFFETS_SEMAINES) || 8;

test('Suivi de loin : blessures et fatigue à ±15 % du suivi en détail', { timeout: 1800000 }, () => {
  const jeu = M.ouvrir({ simulation: true, testVm: true });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, detailedLeagues: [] }));
    assert.ok(E.poserReleve(jeu), 'relevé posé');
    const depart = jeu.bridge.vm.run('S.worldMode.week');
    for (let g = 0; g < 3000 && jeu.bridge.vm.run('S.worldMode.week') - depart < SEMAINES; g++) model = E.avancer(jeu, model);
    const t = E.taux(E.lireReleve(jeu));
    console.log('# suivi de loin, ' + SEMAINES + ' semaines : ' + JSON.stringify(t));
    assert.ok(t.app > 3000, 'échantillon suffisant');
    for (const k of Object.keys(REFERENCE)) {
      const ecart = t[k] / REFERENCE[k] - 1;
      assert.ok(Math.abs(ecart) <= TOLERANCE, k + ' : ' + t[k].toFixed(2) + ' pour une référence de ' + REFERENCE[k] + ' (' + (100 * ecart).toFixed(1) + ' %)');
    }
  } finally { jeu.fermer(); }
});
