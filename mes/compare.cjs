'use strict';
const fs = require('fs'), a = process.argv.slice(2), k = a.indexOf('--'), lire = l => l.map(f => JSON.parse(fs.readFileSync(f))), A = lire(a.slice(0, k)), B = lire(a.slice(k + 1)), med = v => v.slice().sort((x, y) => x - y)[v.length >> 1], min = v => Math.min(...v);
console.log('empreintes', A.concat(B).map(x => x.empreinte + '/' + x.taille).join(' '));
const g = {}; for (let i = 0; i < A[0].clics.length; i++) { const c = A[0].clics[i], x = A.map(r => r.clics[i]?.attente), y = B.map(r => r.clics[i]?.attente), d = B[0].clics[i], j = new Date(c.au + 'T12:00:00Z').getUTCDay();
  const genre = c.type !== 'continuer' ? c.type : c.jours === 0 ? 'même jour' : c.de.slice(0, 7) !== c.au.slice(0, 7) && c.phase !== 'ended' && 0 ? 'fin de mois' : j === 1 || c.attente > 4000 ? 'clôture de semaine' : c.arret === 'match' ? 'veille → match' : c.jours > 1 ? 'plusieurs jours' : 'jour ordinaire';
  if (d?.de !== c.de || d?.au !== c.au || d?.octets !== c.octets) console.log('DIFFERENT', i, JSON.stringify([c.de, c.au, c.octets, d?.de, d?.au, d?.octets]));
  const m = d?.tranches.at(-1).t?.memo ?? {}; console.log(c.de, c.au, c.arret, genre, 'avant', x.join('/'), 'après', y.join('/'), 'flush', c.apres, d?.apres, Object.entries(m).filter(e => e[1] !== 'repris').map(e => e[0] + ':' + String(e[1]).slice(7)).join(' ').slice(0, 260));
  (g[genre] ||= [[], []])[0].push(x); g[genre][1].push(y); }
for (const [n, [x, y]] of Object.entries(g)) { const P = l => A.map((_, k) => med(l.map(r => r[k]))), a = P(x), b = P(y); console.log('BILAN', n, x.length, 'avant', a.join('/'), 'après', b.join('/'), Math.round((med(b) / med(a) - 1) * 100) + ' %'); }
