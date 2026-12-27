'use strict';
// MESURE TEMPORAIRE (à retirer avant la PR) : écarts appariés pilier / ailier par blocs de 500 matchs.
const fs = require('node:fs'), path = require('node:path');
const { fork } = require('node:child_process');
const DEBUT = +(process.env.MESURE_DEBUT || (path.basename(__filename).endsWith('b.cjs') ? 1000 : 0)), BLOC = 500, N = 4;
const DUREE = 820e3, t0 = Date.now();
if (process.env.MESURE_PROC === undefined) {
  const tous = [];
  for (let k = 0; k < N; k++) {
    const c = fork(__filename, [], { env: { ...process.env, MESURE_PROC: String(k), MESURE_DEBUT: String(DEBUT) }, stdio: ['ignore', 'ignore', 'inherit', 'ipc'] });
    c.on('message', m => { tous.push(m); console.log('BLOC ' + JSON.stringify(m)); });
    c.on('exit', code => { if (code) process.exitCode = 1; });
  }
  process.on('exit', () => console.log('blocs terminés : ' + tous.length));
} else {
  const src = fs.readFileSync(path.join(__dirname, 'match-niveau-poste.cjs'), 'utf8');
  const prep = src.slice(0, src.indexOf("test('Phases du poste"));
  const { jouer, VARIANTES } = new Function('require', '__dirname', prep + ';return{jouer,VARIANTES}')(
    id => require(id.startsWith('.') ? path.join(__dirname, id) : id), __dirname);
  let dureeBloc = 0;
  for (let b = DEBUT + +process.env.MESURE_PROC; Date.now() - t0 + dureeBloc * 1.1 < DUREE; b += N) {
    const d = Date.now(), s = {};
    for (const nom of ['ref', 'pilier', 'ailier']) {
      const a = { sc: 0, scW: 0, tr: 0, pen: 0, n: 0 };
      for (let i = b * BLOC; i < (b + 1) * BLOC; i++) { const r = jouer(i, nom === 'ref' ? null : VARIANTES[nom]); a.sc += r.sc; a.scW += r.scW; a.tr += r.tr; a.pen += r.penMelee; a.n++; }
      s[nom] = a;
    }
    dureeBloc = Date.now() - d;
    process.send({ b, ms: dureeBloc, ...s });
  }
  process.exit(0);
}
