'use strict';
// Provisoire : même carrière avec et sans la marque memoireLongue, saison après saison (retiré avant relecture).
const fs = require('node:fs'), { spawn } = require('node:child_process'), { createHash } = require('node:crypto');
const h = t => createHash('sha256').update(String(t)).digest('hex').slice(0, 16), sortie = (a, n) => `/tmp/ml-${a}-${n}.json`;
if (process.argv[2]) {
  process.env.CD_REPRISES = '0';
  const ancien = process.argv[2] === 'avant', nom = ancien ? 'AVANT' : 'APRÈS';
  const { ouvrirSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs'), { avancer } = require('../tests/helpers/nouvelle-saison-parallele.cjs'), { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
  let { jeu, model } = ouvrirSaison({ graine: 7, carriere: { start: 'veille' }, options: { hebdomadaire: false } });
  const run = s => jeu.bridge.vm.run(s, 600000), vues = new Map();
  if (ancien) run("globalThis.nativeAncienMemoireLongue=true;''");
  const handle = jeu.bridge.handle;
  jeu.bridge.handle = q => { const r = handle(q); for (const m of JSON.parse(run("JSON.stringify((S?.clubMail?.mails||[]).filter(m=>m.type==='souvenir').map(m=>m.id))"))) if (!vues.has(m)) {
    const l = JSON.parse(run(`JSON.stringify(nativeSystems.domain('clubMail').project().mails.find(x=>x.id===${JSON.stringify(m)})||null)`)); vues.set(m, l); if (l) console.log(nom, 'lettre', l.date, l.expediteur, '·', l.sujet, '·', l.corps.replace(/\n/g, ' | ')); } return r; };
  const releve = n => { const e = JSON.parse(run('JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k])])))')), o = { graine: jeu.bridge.vm.seed() };
    for (const k in e) if (k !== 'clubMail' && k !== 'memoireClub') o[k] = h(e[k]);
    fs.writeFileSync(sortie(process.argv[2], n) + 't', JSON.stringify(o)); fs.renameSync(sortie(process.argv[2], n) + 't', sortie(process.argv[2], n));
    console.log(nom, 'relevé', n, 'courriers', run('S.clubMail.seq'), 'moments', run('JSON.stringify((S.memoireClub||{}).moments||[]).length'), 'octets, valide', run('validateCareer(S)!==false'), Math.round(process.uptime()) + ' s'); };
  for (let a = 1; a <= 2; a++) {
    for (let j = 0, vue = 0; j < 600; j++) {
      model = jeu.regler(model); if (run('S.phase') === 'ended') break;
      if (JSON.parse(run('JSON.stringify(!!CDPreseason.pending(S))'))) { model = avancer(jeu, model, [], 'jour'); continue; }
      if (model.meta.calendarCadence?.matchReady && model.next) { model = jouerLeMatch(jeu, model); const w = run('S.worldMode.week'); if (w >= vue + 6) { vue = w - w % 6; releve(a * 1000 + w); } }
      else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    releve(a * 1000 + 900);
    if (!ancien) console.log(nom, 'moments', run('JSON.stringify(((S.memoireClub||{}).moments||[]).map(m=>[m.saison,m.semaine,m.genre,m.info,m.pour,m.contre,m.joueur&&m.joueur.nom]))'));
    if (a === 2) break;
    const reprise = JSON.parse(run('JSON.stringify(CDReprise.jourOuverture(S))'));
    while (run('S.national.career.date') < reprise) model = avancer(jeu, model, [], 'jour');
    model = saisonSuivante(jeu); releve(1990);
  }
  jeu.fermer(); process.exit(0);
}
const enfants = ['avant', 'apres'].map(a => spawn(process.execPath, ['--max-old-space-size=5000', __filename, a], { stdio: 'inherit' }));
let finis = 0, ecarts = 0; for (const e of enfants) e.on('exit', c => { finis++; if (c) ecarts++; });
for (const f of fs.readdirSync('/tmp')) if (/^ml-(avant|apres)-/.test(f)) fs.unlinkSync('/tmp/' + f);
const fait = new Set();
const boucle = setInterval(() => {
  for (const f of fs.readdirSync('/tmp').sort()) { const n = /^ml-avant-(\d+)\.json$/.exec(f)?.[1]; if (!n || fait.has(n) || !fs.existsSync(sortie('apres', n))) continue; fait.add(n);
    const [x, y] = ['avant', 'apres'].map(a => JSON.parse(fs.readFileSync(sortie(a, n)))), k = [...new Set([...Object.keys(x), ...Object.keys(y)])], d = k.filter(i => x[i] !== y[i]);
    ecarts += d.length; console.log('COMPARE saison', n, ':', k.length, 'sections (graine comprise), écarts :', d.join(', ') || 'aucun');
  }
  if (finis === 2) { clearInterval(boucle); process.exit(ecarts ? 1 : 0); }
}, 2000);
