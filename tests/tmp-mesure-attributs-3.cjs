'use strict';
// Mesure temporaire (retirée avant relecture), morceau 3 : les mêmes carrières, 13 minutes de plus, reprises où la suite précédente s'est arrêtée.
const { spawn } = require('node:child_process'), fs = require('node:fs');
const etat = '/tmp/rl27-mesure-attributs'; fs.mkdirSync(etat, { recursive: true });
const CAS = [["sans",7],["sans",4242],["moyen",7],["moyen",4242],["staff-faible",7],["staff-fort",7],["staff-faible",4242],["staff-fort",4242],["effectif-faible",7],["effectif-fort",7],["effectif-faible",4242],["effectif-fort",4242]], file = [...CAS]; let mal = 0;
const fin = Date.now() + 13 * 60000;
const un = () => { const x = file.shift(); const reste = (fin - Date.now()) / 60000; if (!x || reste < 1.5) return Promise.resolve();
  if (fs.existsSync(etat + '/' + x[0] + '-' + x[1] + '.json.fini')) return un();
  return new Promise(f => { let t = ''; const e = spawn(process.execPath, ['--max-old-space-size=3000', 'scripts/mesure-attributs.cjs', '--cas', x[0], '--graine', x[1], '--saisons', x[2] || 3, '--etat', etat, '--minutes', (reste - .7).toFixed(2)], { cwd: require('node:path').resolve(__dirname, '..') });
  e.stdout.on('data', d => process.stdout.write(d)); e.stderr.on('data', d => { t += d; }); e.on('exit', c => { if (c) { mal = 1; console.log('ERREUR ' + x + ' ' + t.slice(-1200)); } f(un()); }); }); };
Promise.all([un(), un(), un(), un()]).then(() => process.exit(mal));
