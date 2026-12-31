'use strict';
// Mesure temporaire (retirée avant relecture) : quatre carrières à la fois.
const { spawn } = require('node:child_process');
Promise.all([["staff-faible",7],["staff-faible",4242],["staff-fort",7],["staff-fort",4242]].map(([cas, g]) => new Promise(f => { let t = ''; const e = spawn(process.execPath, ['scripts/mesure-attributs.cjs', '--graine', g, '--cas', cas], { cwd: require('node:path').resolve(__dirname, '..') });
  const dire = () => console.log(t.split('\n').filter(l => l.startsWith('ATTR ')).join('\n') || t.slice(-1500));
  e.stdout.on('data', d => { t += d; }); e.stderr.on('data', d => { t += d; }); e.on('exit', c => { dire(); f(c); }); })))
  .then(c => { if (c.some(x => x)) process.exit(1); });
