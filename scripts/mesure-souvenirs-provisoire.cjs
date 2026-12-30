'use strict';
// Provisoire : même carrière avec et sans la marque memoireLongue, saison après saison (retiré avant relecture).
const fs = require('node:fs'), { spawn } = require('node:child_process'), { createHash } = require('node:crypto');
const N = 3, h = t => createHash('sha256').update(String(t)).digest('hex').slice(0, 16), sortie = (a, n) => `/tmp/ml-${a}-${n}.json`;
if (process.argv[2]) {
  process.env.CD_REPRISES = '0';
  const ancien = process.argv[2] === 'avant', nom = ancien ? 'AVANT' : 'APRÈS';
  const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
  let { jeu, model } = ouvrirSaison({ graine: 7 });
  const run = s => jeu.bridge.vm.run(s, 600000), vues = new Map();
  if (ancien) run("globalThis.nativeAncienMemoireLongue=true;''");
  const handle = jeu.bridge.handle;
  jeu.bridge.handle = q => { const r = handle(q); for (const m of JSON.parse(run("JSON.stringify((S?.clubMail?.mails||[]).filter(m=>m.type==='souvenir').map(m=>m.id))"))) if (!vues.has(m)) {
    const l = JSON.parse(run(`JSON.stringify(nativeSystems.domain('clubMail').project().mails.find(x=>x.id===${JSON.stringify(m)})||null)`)); vues.set(m, l); if (l) console.log(nom, 'lettre', l.date, l.expediteur, '·', l.sujet, '·', l.corps.replace(/\n/g, ' | ')); } return r; };
  const releve = n => { const e = JSON.parse(run('JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k])])))')), o = { graine: jeu.bridge.vm.seed() };
    for (const k in e) if (k !== 'clubMail' && k !== 'memoireClub') o[k] = h(e[k]);
    fs.writeFileSync(sortie(process.argv[2], n) + 't', JSON.stringify(o)); fs.renameSync(sortie(process.argv[2], n) + 't', sortie(process.argv[2], n));
    console.log(nom, 'relevé', n, 'courriers', run('S.clubMail.seq'), 'moments', run('JSON.stringify((S.memoireClub||{}).moments||[]).length'), 'octets, valide', run('validateCareer(S)!==false'), Math.round(process.uptime()) + ' s'); };
  for (let a = 1; a <= N; a++) { model = jouerSaison(jeu, model); releve(a + '-fin'); if (!ancien) console.log(nom, 'moments', run('JSON.stringify(((S.memoireClub||{}).moments||[]).map(m=>[m.saison,m.semaine,m.genre,m.info,m.pour,m.contre,m.joueur&&m.joueur.nom]))')); if (a < N) { model = saisonSuivante(jeu); releve(a + '-suite'); } }
  jeu.fermer(); process.exit(0);
}
const enfants = ['avant', 'apres'].map(a => spawn(process.execPath, ['--max-old-space-size=5000', __filename, a], { stdio: 'inherit' }));
let finis = 0, ecarts = 0; for (const e of enfants) e.on('exit', c => { finis++; if (c) ecarts++; });
const reste = []; for (let a = 1; a <= N; a++) { reste.push(a + '-fin'); if (a < N) reste.push(a + '-suite'); }
const boucle = setInterval(() => {
  while (reste.length && ['avant', 'apres'].every(a => fs.existsSync(sortie(a, reste[0])))) {
    const n = reste.shift(), [x, y] = ['avant', 'apres'].map(a => JSON.parse(fs.readFileSync(sortie(a, n)))), k = [...new Set([...Object.keys(x), ...Object.keys(y)])], d = k.filter(i => x[i] !== y[i]);
    ecarts += d.length; console.log('COMPARE saison', n, ':', k.length, 'sections (graine comprise), écarts :', d.join(', ') || 'aucun');
  }
  if (finis === 2) { clearInterval(boucle); process.exit(ecarts || reste.length ? 1 : 0); }
}, 2000);
