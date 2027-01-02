'use strict';
// Préchargé dans le moteur : SIGUSR2 = profil du prochain échange, jusqu'à sa réponse finale.
const insp = require('node:inspector'), fs = require('node:fs');
if (process.env.CD_PROF_DIR && process.argv[1]?.endsWith('worker.cjs')) {
  const s = new insp.Session(); s.connect(); s.post('Profiler.enable'); s.post('Profiler.setSamplingInterval', { interval: 1000 });
  let on = false, n = 0; const w = process.stdout.write.bind(process.stdout);
  process.on('SIGUSR2', () => { s.post('Profiler.start'); on = true; process.stderr.write('CD_PROF pret\n'); });
  process.stdout.write = (t, ...r) => { if (on && typeof t === 'string' && !t.slice(0, 400).includes('"progress"')) { on = false; s.post('Profiler.stop', (e, x) => { if (!e) fs.writeFileSync(process.env.CD_PROF_DIR + '/' + String(++n).padStart(3, '0') + '.cpuprofile', JSON.stringify(x.profile)); }); } return w(t, ...r); };
}
