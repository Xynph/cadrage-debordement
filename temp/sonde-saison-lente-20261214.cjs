'use strict';
// Sonde jetable : durée par tour + phases + tailles des sections de S, une saison à partir d'un point de reprise.
const vm = require('node:vm'), rc = vm.runInContext;
vm.runInContext = (code, ctx, o) => rc(code, ctx, { ...o, timeout: Math.max(o?.timeout ?? 0, 600000) });
const fs = require('node:fs');
const R = '/home/user/cadrage-debordement/';
const { ouvrirSaison, jouerSaison, saisonSuivante } = require(R + 'tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require(R + 'tests/helpers/carriere-monde.cjs');
const a = process.argv.slice(2), opt = (n, d) => { const i = a.indexOf(n); return i >= 0 ? a[i + 1] : d; };
const graine = +opt('--graine', 7), saison = +opt('--saison', 1), sortie = opt('--sortie', null), tailles = a.includes('--tailles');
const { jeu, model: m0, garder } = ouvrirSaison({ graine, saison, carriere: { club: 29 }, options: { timing: true } });
const run = s => jeu.bridge.vm.run(s);
const handle = jeu.bridge.handle; let cmd = {}, ph = {};
jeu.bridge.handle = req => { const d = process.hrtime.bigint(); try { const r = handle(req); for (const [k, v] of Object.entries(r?.timing || {})) ph[k] = (ph[k] || 0) + v; return r; } finally { const c = (cmd[req.command] ||= { n: 0, ms: 0 }); c.n++; c.ms += Number(process.hrtime.bigint() - d) / 1e6; } };
const sizes = () => JSON.parse(run(`JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>{const j=JSON.stringify(S[k]);return [k,j===undefined?0:j.length]})))`));
const rep = { graine, saison, tours: [], tailles: {} };
if (tailles) rep.tailles.debut = sizes();
let model = m0;
for (let g = 0; g < 200 && run('S.phase') !== 'ended'; g++) {
  const t = Date.now(); cmd = {}; ph = {};
  model = jeu.regler(model);
  if (run('S.phase') === 'ended') break;
  model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
  const ms = Date.now() - t;
  rep.tours.push({ g, ms, sem: run('S.worldMode&&S.worldMode.week'), phase: run('S.phase'), cmd: Object.fromEntries(Object.entries(cmd).map(([k, v]) => [k, [v.n, Math.round(v.ms)]])), ph: Object.fromEntries(Object.entries(ph).map(([k, v]) => [k, Math.round(v)])) });
  if (tailles && g === 20) rep.tailles.milieu = sizes();
  if (g % 5 === 0) console.log('g', g, ms);
}
if (tailles) rep.tailles.fin = sizes();
rep.total = rep.tours.reduce((s, t) => s + t.ms, 0);
console.log('total', rep.total);
if (sortie) fs.writeFileSync(sortie, JSON.stringify(rep));
if (a.includes('--garder')) { saisonSuivante(jeu); garder(saison + 1); }
jeu.fermer();
