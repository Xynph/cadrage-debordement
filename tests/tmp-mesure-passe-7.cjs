'use strict';
// Mesure temporaire (retirée avant relecture) : quatre carrières à la fois.
const { spawn } = require('node:child_process');
const P = ['sans', 'international', 'pro', 'amateur', 'formateur', 'preparateur', 'analyste'], G = [7, 4242, 99, 2026];
const passe = P[7 - 1];
Promise.all(G.map(g => new Promise(f => { let t = ''; const e = spawn(process.execPath, ['scripts/mesure-passe-manager.cjs', '--graine', g, '--passe', passe], { cwd: require('node:path').resolve(__dirname, '..') });
  e.stdout.on('data', d => t += d); e.stderr.on('data', d => t += d); e.on('exit', c => { console.log(t.split('\n').filter(l => l.startsWith('PASSE ')).join('\n') || t.slice(-1500)); f(c); }); })))
  .then(c => { if (c.some(x => x)) process.exit(1); });
