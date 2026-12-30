'use strict';
const { avancer } = require('../tests/helpers/nouvelle-saison-parallele.cjs');
const { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
// Provisoire (mesure du 30/12/2026) : vraies saisons simulées, avec et sans la marque.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=5000', __filename], { stdio: 'inherit' }); process.exit(r.status ?? 1);
}
process.env.CD_REPRISES = '0';
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const { createHash } = require('node:crypto'), h = t => createHash('sha256').update(String(t)).digest('hex').slice(0, 12);
const jouer = (ancien, n) => {
  let { jeu, model } = ouvrirSaison({ graine: 7, carriere: { start: 'veille' }, options: { hebdomadaire: false } });
  const run = s => jeu.bridge.vm.run(s, 600000);
  if (ancien) run("globalThis.nativeAncienMemoireLongue=true;''");
  const out = [], lettres = new Map();
  const relever = () => { for (const l of JSON.parse(run("JSON.stringify(nativeSystems.domain('clubMail').project().mails.filter(m=>m.type==='souvenir').map(m=>[m.id,m.date,m.expediteur,m.sujet,m.corps]))"))) lettres.set(l[0], l); };
  for (let a = 1; a <= n; a++) {
    for (let j = 0; j < 600; j++) {
      model = jeu.regler(model); if (run('S.phase') === 'ended') break;
      if (JSON.parse(run('JSON.stringify(!!CDPreseason.pending(S))'))) { model = avancer(jeu, model, [], 'jour'); continue; }
      if (model.meta.calendarCadence?.matchReady && model.next) { model = jouerLeMatch(jeu, model); relever(); if (run('S.worldMode.week%6===0')) console.log('semaine', run('S.worldMode.week'), Math.round(process.uptime()) + ' s'); }
      else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    console.log('phase', run('S.phase'), run('S.worldMode.week')); relever();
    const e = JSON.parse(run('JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k])])))')); delete e.clubMail; delete e.memoireClub;
    out.push([...Object.entries(e).map(([k, v]) => k + ':' + h(v)), 'graine:' + jeu.bridge.vm.seed()]);
    console.log(ancien ? 'AVANT' : 'APRÈS', 'fin saison', a, 'courriers', run('S.clubMail.seq'));
    console.log(ancien ? 'AVANT' : 'APRÈS', 'moments', run('JSON.stringify((S.memoireClub||{}).moments||[])').replace(/\},/g, '},\n'));
    if (a === n) break;
    const reprise = JSON.parse(run('JSON.stringify(CDReprise.jourOuverture(S))'));
    while (run('S.national.career.date') < reprise) model = avancer(jeu, model, [], 'jour');
    model = saisonSuivante(jeu); relever();
    if (!ancien) console.log(run('JSON.stringify(S.memoireClub.moments||[])').replace(/\},/g, '},\n'), 'valide', run('validateCareer(S)!==false'));
  }
  for (const l of lettres.values()) console.log(ancien ? 'AVANT' : 'APRÈS', l.slice(1).join(' · ').replace(/\n/g, ' | '));
  jeu.fermer(); return out;
};
const neuf = jouer(false, 2), vieux = jouer(true, 2);
let ecarts = 0;
vieux.forEach((l, i) => { const d = l.filter((x, k) => x !== neuf[i][k]); ecarts += d.length; console.log('saison', i + 1, l.length, 'sections, écarts :', d.join(', ') || 'aucun'); });
process.exit(ecarts ? 1 : 0);
