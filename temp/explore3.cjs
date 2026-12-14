'use strict';
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('../tests/helpers/carriere-monde.cjs');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-expl-'));
fs.cpSync(process.argv[2], dir, { recursive: true });
fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
const jeu = M.ouvrir({ testVm: true, deferredCommits: true, mandatoryPress: false, dataDir: dir });
const m = jeu.call('snapshot');
console.log('rowkeys', Object.keys(m.leagues[0].rows[0]).filter(k => k !== 'presentation').join(','));
for (const lg of m.leagues) { const R = lg.rows; const pf = R.reduce((a, r) => a + r.pf, 0), pa = R.reduce((a, r) => a + r.pa, 0); const mauvais = R.filter(r => r.points !== 4 * r.won + 2 * r.drawn + (r.bonus || 0)).length; console.log(lg.id, lg.phase, 'équipes', R.length, 'pf', pf, 'pa', pa, 'points≠4V+2N+bonus:', mauvais); }
jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true });
