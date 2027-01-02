'use strict';
// Sonde jetable (branche -cap) : combien de signatures marquantes par club et par saison (carrière Monde, mode rapide).
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('./helpers/carriere-reprise.cjs');
const G = Number(process.env.SIG_GRAINE || 7);
const { jeu, model: depart } = ouvrirSaison({ graine: G });
let model = depart;
const run = s => jeu.bridge.vm.run(s);
const photo = () => JSON.parse(run(`JSON.stringify(S.clubs.map(c=>({id:c.id,ps:c.players.map(p=>({id:p.id,a:p.age,r:p.rating,pot:p.potential,s:p.salary,c:p.contractEnd}))})))`));
const ligue = () => JSON.parse(run(`JSON.stringify({club:S.club,l:(S.leagues||[]).map?.(x=>x.clubs||x.ids)||null,jeunes:(S.academy?.players||S.youth||S.nativeAcademy?.players||[]).length})`));
console.log('SIG0', JSON.stringify(ligue()), run('Object.keys(S.clubs[S.club].players[0]).join()'));
const rang = (liste, v, k) => 1 + liste.filter(q => q[k] > v).length;
for (let n = 1; n <= 1; n++) {
  const avant = photo();
  console.log('SIGFINS échéances par club (rang de salaire<=8)', JSON.stringify(avant.slice(0, 45).filter(c => c.ps.length > 25).map(c => [c.ps.filter(p => p.c <= run('S.season') + 1 && rang(c.ps, p.s, 's') <= 8).length, c.ps.filter(p => p.c <= run('S.season') + 1).length])));
  const fin0 = avant[run('S.club')].ps.filter(p => p.c <= run('S.season')).map(p => rang(avant[run('S.club')].ps, p.s, 's'));
  console.log('SIGFIN saison', n, 'contrats finissant chez nous, rang de salaire', JSON.stringify(fin0.sort((a, b) => a - b)), 'effectif', avant[run('S.club')].ps.length);
  model = jouerSaison(jeu, model); model = saisonSuivante(jeu);
  const apres = photo(), ou = new Map(); for (const c of avant) for (const p of c.ps) ou.set(p.id, c.id);
  const t = [];
  for (const c of apres) {
    const o = avant.find(x => x.id === c.id); if (!o || c.ps.length < 25) continue;
    const r = { id: c.id, n: c.ps.length, arr: [], libre: [], jeunes: [], prol: [], fins: o.ps.filter(p => p.c <= n + (run('S.season') - n - 1)).length };
    for (const p of c.ps) {
      const d = ou.get(p.id), rs = rang(c.ps, p.s, 's'), rr = rang(c.ps, p.r, 'r');
      if (d === c.id) { const q = o.ps.find(x => x.id === p.id); if (p.c > q.c) r.prol.push([rs, rr]); }
      else if (d !== undefined) r.arr.push([rs, rr]);
      else if (p.a <= 22) r.jeunes.push([rs, rr, p.pot - [...c.ps].map(x => x.r).sort((a, b) => b - a).slice(0, 15).reduce((a, b) => a + b, 0) / 15]);
      else r.libre.push([rs, rr]);
    }
    t.push(r);
  }
  const moy = f => (t.reduce((a, r) => a + f(r), 0) / t.length).toFixed(2);
  for (const k of ['arr', 'libre', 'jeunes', 'prol']) console.log('SIG', n, k, 'total', moy(r => r[k].length), ...[3, 5, 8, 10, 12, 15].map(x => 'salaire<=' + x + ':' + moy(r => r[k].filter(v => v[0] <= x).length) + ' niveau<=' + x + ':' + moy(r => r[k].filter(v => v[1] <= x).length)));
  console.log('SIGJ potentiel du jeune au-dessus de la moyenne du XV', ...[-4, -2, 0, 2, 4].map(x => x + ':' + moy(r => r.jeunes.filter(v => v[2] >= x).length)), 'clubs sans', t.filter(r => !r.jeunes.some(v => v[2] >= 0)).length, '/', t.length);
  const nous = t.find(r => r.id === run('S.club'));
  console.log('SIGNOUS', n, JSON.stringify(nous));
}
