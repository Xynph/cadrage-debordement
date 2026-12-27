'use strict';
// Une suite qui prépare sa situation passe quelle que soit la graine (docs/tests-robustes-20261114.md, § 6). Preuve :
//   node tests/helpers/graines.cjs tests/<suite>.cjs [--graines 1,2,3,4,5] [-- options de node, ex. --test-name-pattern=Brassard]
// rejoue la suite une fois par graine, l'une après l'autre, et rend 1 si l'une est rouge. CD_GRAINE_ESSAI remplace la graine
// écrite dans la suite (helpers/carriere-monde.cjs, ou `graine(4242)` ci-dessous) ; sans elle, rien ne change.
const graine = defaut => /^\d+$/.test(process.env.CD_GRAINE_ESSAI || '') ? Number(process.env.CD_GRAINE_ESSAI) : defaut;
module.exports = { graine, GRAINES: [7, 99, 2026, 31337, 827381] };

if (require.main === module) {
  const { spawnSync } = require('node:child_process');
  const args = process.argv.slice(2), sep = args.indexOf('--'), node = sep < 0 ? [] : args.splice(sep).slice(1);
  const i = args.indexOf('--graines'), graines = i < 0 ? module.exports.GRAINES : args.splice(i, 2)[1].split(',').map(Number);
  let rouges = 0;
  for (const suite of args) for (const g of graines) {
    const debut = Date.now();
    const r = spawnSync(process.execPath, [...node, suite], { encoding: 'utf8', windowsHide: true, maxBuffer: 1 << 28, env: { ...process.env, CD_GRAINE_ESSAI: String(g) } });
    const ok = r.status === 0; if (!ok) rouges++;
    console.log(`${ok ? 'VERTE' : 'ROUGE'} ${suite} graine ${g} ${Math.round((Date.now() - debut) / 1000)} s`);
    if (!ok) console.log((r.stdout + r.stderr).split('\n').filter(l => /Error|error:|not ok|✖|expected|actual/.test(l)).slice(0, 12).join('\n').slice(0, 2500));
  }
  process.exit(rouges ? 1 : 0);
}
