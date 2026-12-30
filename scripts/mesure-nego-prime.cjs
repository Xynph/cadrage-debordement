'use strict';
// Mesure « prime de match contre salaire » (nego-donnant.cjs, marque primePesee) : mêmes négociations jouées avec la règle
// d'avant et la nouvelle. Usage : node scripts/mesure-nego-prime.cjs [--clubs 29,102,9] [--par 20]
const { ouvrir, creer } = require('../tests/helpers/carriere-monde.cjs');
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : process.argv[i + 1]; };
const clubs = arg('clubs', '29,102,9').split(',').map(Number), par = Number(arg('par', 20));
// Joué dans le moteur : chaque dossier est ouvert une fois, puis remis à l'identique avant chaque essai.
const sonde = par => {
  const D = nativeSystems.domain('negoDonnant'), out = [];
  const etaler = (l, n) => l.length <= n ? l : Array.from({ length: n }, (_, i) => l[Math.floor(i * l.length / n)]);
  const renew = etaler(club().players.filter(p => !p.espoirLoan).sort((a, b) => b.salary - a.salary), par).map(p => [p, 'renew']);
  const libres = etaler(S.market.filter(p => p.salary >= 1000).sort((a, b) => b.salary - a.salary), par).map(p => [p, 'recruit']);
  for (const [p, kind] of renew.concat(libres)) {
    const cle = kind + ':' + p.id;
    try { D.execute('nego_ouvrir', { playerId: p.id, kind }); } catch { continue; }
    const base = JSON.stringify(S.negoDonnant.dossiers[cle]), d0 = JSON.parse(base);
    if (d0.statut !== 'ouvert' || !d0.sujets.primeMatch) continue;
    const juste = D.primeHebdo(d0, { ...d0.accord, primeMatch: d0.sujets.primeMatch.valeur });
    const remettre = () => S.negoDonnant.dossiers[cle] = JSON.parse(base);
    const jouer = (donne, salaire) => { try { D.execute('nego_echange', { cle, donne, demande: salaire ? { salaire } : {} }); } catch { return null; } return S.negoDonnant.dossiers[cle].echanges.at(-1); };
    const l = { nom: cle, role: d0.accord.role, age: p.age, caractere: d0.caractere, salaire: d0.accord.salaire, juste };
    for (const regle of ['avant', 'apres']) {
      globalThis.nativeAncienPrimePesee = regle === 'avant';
      const r = l[regle] = { textes: [] }, dit = x => { if (x?.replique) r.textes.push([x.issue, x.replique, x.raison || '']); return x?.issue ?? null; };
      const cent = Math.max(100, Math.round(juste / 100) * 100);
      // Équitable : baisse égale à ce que la prime coûtera (à la centaine) ; désavantageux : le double, puis le triple.
      if (Math.abs(cent - juste) <= juste * .25) for (const [nom, n] of [['equitable', cent], ['double', cent * 2], ['triple', cent * 3]]) { remettre(); r[nom] = dit(jouer(['primeMatch'], n)); }
      remettre(); r.sansPrime = dit(jouer([], cent));
      // Celui qui en abuse : la prime contre une grosse baisse, la contre-proposition prise, puis de petites baisses jusqu'au refus.
      for (const [nom, avecPrime] of [['abus', true], ['abusSansPrime', false]]) {
        remettre(); let x = null, prime = avecPrime;
        for (let n = Math.ceil(d0.accord.salaire * .15 / 100) * 100, k = 0; k < 8 && n >= 100; k++) {
          const d = S.negoDonnant.dossiers[cle]; if (d.statut !== 'ouvert' || d.patience <= 1 && x && x.issue !== 'accepte') break;
          x = jouer(prime ? ['primeMatch'] : [], n); if (!x) break; dit(x);
          if (x.issue === 'contre') { n = x.contre.salaire; continue; }
          if (x.issue === 'accepte') prime = false;
          n = x.issue === 'accepte' ? n : Math.floor(n / 2 / 100) * 100;
        }
        const d = S.negoDonnant.dossiers[cle];
        r[nom] = { rompu: d.statut === 'rompu', gain: d.statut === 'rompu' ? 0 : d0.accord.salaire - d.accord.salaire - (d.accord.primeMatch ? D.primeHebdo(d, d.accord) : 0), brut: d.statut === 'rompu' ? 0 : d0.accord.salaire - d.accord.salaire };
      }
    }
    delete S.negoDonnant.dossiers[cle];
    out.push(l);
  }
  return out;
};
const tout = [];
for (const c of clubs) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try { creer(jeu, c); tout.push(...JSON.parse(jeu.bridge.vm.run('JSON.stringify((' + sonde + ')(' + par + '))')).map(x => ({ club: c, ...x }))); } finally { jeu.fermer?.(); }
}
const pc = (n, t) => t ? Math.round(100 * n / t) + ' %' : '—';
console.log(tout.length + ' négociations ; rôles ' + JSON.stringify(tout.reduce((o, x) => (o[x.role] = (o[x.role] || 0) + 1, o), {})) + ' ; caractères ' + JSON.stringify(tout.reduce((o, x) => (o[x.caractere] = (o[x.caractere] || 0) + 1, o), {})));
for (const regle of ['avant', 'apres']) {
  console.log('--- ' + regle);
  for (const k of ['equitable', 'double', 'triple', 'sansPrime']) {
    const l = tout.map(x => x[regle][k]).filter(Boolean), n = i => l.filter(x => x === i).length;
    console.log(k.padEnd(10), l.length, 'accepté', pc(n('accepte'), l.length), '· contre', pc(n('contre'), l.length), '· refusé', pc(n('refuse') + n('insulte'), l.length), '· rompu', n('rupture'));
  }
  for (const k of ['abus', 'abusSansPrime']) {
    const s = tout.reduce((a, x) => a + x.salaire, 0), g = c => tout.reduce((a, x) => a + x[regle][k][c], 0);
    console.log(k.padEnd(14), 'baisse', (100 * g('brut') / s).toFixed(1) + ' %', '· net de la prime', (100 * g('gain') / s).toFixed(1) + ' %', '· rompus', tout.filter(x => x[regle][k].rompu).length);
  }
  const t = tout.flatMap(x => x[regle].textes.map(y => [...y, x.club]));
  for (const [nom, l] of [['répliques', t.map(x => [x[1], x[3]])], ['raisons', t.filter(x => x[2]).map(x => [x[2], x[3]])]]) {
    const m = l.map(x => x[0].replace(/\d[\d  ]*/g, '#')), u = {}, der = {}; let ecart = Infinity;
    m.forEach((x, i) => { u[x] = (u[x] || 0) + 1; const c = x + l[i][1]; if (der[c] !== undefined) ecart = Math.min(ecart, i - der[c]); der[c] = i; });
    console.log(nom, l.length, '· différentes', Object.keys(u).length, '· plus grande répétition', Math.max(0, ...Object.values(u)), '· plus petit écart', ecart);
  }
}
if (process.argv.includes('--detail')) for (const x of tout) console.log(JSON.stringify({ ...x, avant: { ...x.avant, textes: undefined }, apres: { ...x.apres, textes: undefined } }));
