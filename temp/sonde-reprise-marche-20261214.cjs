'use strict';
// Borne haute du gain : part des commandes après lesquelles les lignes du marché sont identiques à celles d'avant.
const vm = require('node:vm'), rc = vm.runInContext;
vm.runInContext = (code, ctx, o) => rc(code, ctx, { ...o, timeout: Math.max(o?.timeout ?? 0, 600000) });
const R = process.env.RACINE || require('node:path').resolve(__dirname, '..') + '/';
const { ouvrirSaison } = require(R + 'tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require(R + 'tests/helpers/carriere-monde.cjs');
const { createHash } = require('node:crypto');
const a = process.argv.slice(2), opt = (n, d) => { const i = a.indexOf(n); return i >= 0 ? a[i + 1] : d; };
const graine = +opt('--graine', 7), saison = +opt('--saison', 2), maxTours = +opt('--tours', 200);
const { jeu, model: m0 } = ouvrirSaison({ graine, saison, carriere: { club: 29 }, options: { timing: true } });
const run = s => jeu.bridge.vm.run(s);
const handle = jeu.bridge.handle; let prev = 0; const st = {};
jeu.bridge.handle = req => {
  const r = handle(req);
  const k = +run("nativeStateVersions.computed()['marche-libres']||0");
  const c = (st[req.command] ||= { n: 0, same: 0 }); c.n++; if (k === prev) c.same++; prev = k;
  return r;
};
let model = m0;
for (let g = 0; g < maxTours && run('S.phase') !== 'ended'; g++) {
  model = jeu.regler(model);
  if (run('S.phase') === 'ended') break;
  model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
}
let n = 0, s = 0; for (const c of Object.values(st)) { n += c.n; s += c.same; }
console.log('commandes', n, 'identiques à la précédente', s, (100 * s / n).toFixed(1) + ' %');
console.log(JSON.stringify(Object.fromEntries(Object.entries(st).sort((x, y) => y[1].n - x[1].n))));
jeu.fermer();
