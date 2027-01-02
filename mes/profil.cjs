'use strict';
// node mes/profil.cjs <dossier> <sortie.txt> : temps propre, temps cumulé (sans double compte) et arbre (≥ 1,5 %) de tous les profils réunis.
const fs = require('node:fs'), path = require('node:path'); const [d, sortie, min = 0, max = 1e9] = process.argv.slice(2);
const propre = new Map(), cumul = new Map(), racine = { n: '(racine)', t: 0, e: new Map() }; let total = 0, nb = 0;
for (const f of fs.readdirSync(d).filter(x => x.endsWith('.cpuprofile')).sort()) {
  const p = JSON.parse(fs.readFileSync(path.join(d, f))), dur = (p.endTime - p.startTime) / 1000; if (dur < min || dur >= max) continue; nb++; const N = new Map(p.nodes.map(n => [n.id, n])), par = new Map(); for (const n of p.nodes) for (const c of n.children || []) par.set(c, n.id);
  const nom = n => { const c = n.callFrame; return (c.functionName || '(anonyme)') + ' ' + (c.url || '').split('/').slice(-1)[0] + ':' + (c.lineNumber + 1) + ':' + c.columnNumber; };
  const T = new Map(); p.samples.forEach((s, i) => T.set(s, (T.get(s) || 0) + (p.timeDeltas[i + 1] || 0) / 1000));
  for (const [s, ms] of T) { const ch = []; for (let x = s; x !== undefined; x = par.get(x)) ch.push(nom(N.get(x))); if (/^\((idle|program)\)/.test(ch[0])) continue; total += ms; propre.set(ch[0], (propre.get(ch[0]) || 0) + ms); for (const k of new Set(ch)) cumul.set(k, (cumul.get(k) || 0) + ms);
    let a = racine; a.t += ms; for (const k of ch.reverse().slice(1)) { let e = a.e.get(k); if (!e) a.e.set(k, e = { n: k, t: 0, e: new Map() }); e.t += ms; a = e; } } }
const out = ['profils ' + nb + ', total ' + Math.round(total) + ' ms, moyenne ' + Math.round(total / nb)], haut = (m, k) => [...m].sort((a, b) => b[1] - a[1]).slice(0, k).map(([n, t]) => String(Math.round(t / nb * 10) / 10).padStart(8) + ' ms ' + (t / total * 100).toFixed(1).padStart(5) + ' % ' + n);
out.push('', '== temps propre (ms par clic)', ...haut(propre, 60), '', '== temps cumulé', ...haut(cumul, 220), '', '== arbre');
const aller = (a, p) => { if (a.t < total * .008 || p > 70) return; out.push(' '.repeat(p) + Math.round(a.t / nb) + ' ' + a.n); for (const e of [...a.e.values()].sort((x, y) => y.t - x.t)) aller(e, p + 1); }; aller(racine, 0);
fs.writeFileSync(sortie, out.join('\n'));
