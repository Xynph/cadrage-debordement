'use strict';
// Mesure « baisse de salaire et contrepartie » (nego-donnant.cjs, marque contrepartieSalaire) : mêmes négociations jouées avec
// la règle d'avant et la nouvelle. Usage : node scripts/mesure-nego-baisse.cjs [--clubs 29,102,9] [--par 20] [--detail]
const { ouvrir, creer } = require('../tests/helpers/carriere-monde.cjs');
const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : process.argv[i + 1]; };
const clubs = arg('clubs', '29,102,9').split(',').map(Number), par = Number(arg('par', 20));
const sonde = par => {
  const D = nativeSystems.domain('negoDonnant'), out = [];
  const etaler = (l, n) => l.length <= n ? l : Array.from({ length: n }, (_, i) => l[Math.floor(i * l.length / n)]);
  const renew = etaler(club().players.filter(p => !p.espoirLoan).sort((a, b) => b.salary - a.salary), par).map(p => [p, 'renew']);
  const libres = etaler(S.market.filter(p => p.salary >= 1000).sort((a, b) => b.salary - a.salary), par).map(p => [p, 'recruit']);
  for (const [p, kind] of renew.concat(libres)) {
    const cle = kind + ':' + p.id, l = { nom: cle, note: p.rating, age: p.age };
    for (const regle of ['avant', 'apres']) {
      globalThis.nativeAncienContrepartieSalaire = regle === 'avant';
      delete S.negoDonnant?.dossiers[cle];
      try { D.execute('nego_ouvrir', { playerId: p.id, kind }); } catch { continue; }
      const base = JSON.stringify(S.negoDonnant.dossiers[cle]), d0 = JSON.parse(base), s0 = d0.accord.salaire;
      if (d0.statut !== 'ouvert') continue;
      Object.assign(l, { salaire: s0, B: d0.B, caractere: d0.caractere, public: kind === 'renew' ? askingWage(p, 'renew') : askingWage(p, 'recruit') });
      const r = l[regle] = { textes: [] }, remettre = () => S.negoDonnant.dossiers[cle] = JSON.parse(base), dos = () => S.negoDonnant.dossiers[cle];
      const jouer = (donne, n) => { try { D.execute('nego_echange', { cle, donne, demande: n ? { salaire: n } : {} }); } catch { return null; } const e = dos().echanges.at(-1); r.textes.push([e.issue, e.replique, e.raison || '']); return e; };
      const cout = a => (a.logement || 0) + (a.primeMatch ? D.primeHebdo(d0, a) : 0) + (a.prime ? a.prime / 52 / a.saisons : 0) + (a.hausse ? s0 * a.hausse / 100 * (a.saisons - 1) / 2 : 0) + (a.primeSelection ? a.primeSelection * 3 / 52 : 0);
      // Il insiste : demande `n`, prend la contre-proposition, redemande ; s'arrête avant de faire rompre.
      const insister = donne => { let x = null; for (let n = Math.ceil(s0 * .15 / 100) * 100, k = 0; k < 8 && n >= 100; k++) {
        if (dos().statut !== 'ouvert' || dos().patience <= 1 && x && x.issue !== 'accepte') break;
        x = jouer(donne, n); if (!x) break;
        if (x.issue === 'contre') { n = x.contre.salaire; continue; }
        if (x.issue === 'accepte') donne = []; else n = Math.floor(n / 2 / 100) * 100;
      } const d = dos(); return d.statut === 'rompu' ? { rompu: 1, baisse: 0, net: 0 } : { baisse: s0 - d.accord.salaire, net: s0 - d.accord.salaire - cout(d.accord) }; };
      const passe = () => !D.project().dossiers[cle]?.horsSalaires;
      remettre(); r.signable = passe(); r.sans = insister([]);
      // Un seul échange : la plus forte baisse prise d'emblée avec chaque jeton.
      const K = REG.etoilesSalaire[d0.sujets.salaire.etoiles], val = j => { const a = { ...d0.accord, [j.sujet]: j.valeur }; return (D.valeur(d0, a) - D.valeur(d0, d0.accord)) / K; };
      const js = D.jetons(S, d0).map(j => ({ ...j, v: val(j) })).sort((a, b) => b.v - a.v);
      const dites = JSON.stringify(S.negoDonnant.dites || {}); r.jetons = js.map(j => { remettre(); let n = 0; for (let x = 100; x < s0 * .6; x += 100) { remettre(); const e = jouer([j.sujet], x); r.textes.pop(); if (e?.issue === 'accepte') n = x; else if (x > s0 * .35) break; } return { sujet: j.sujet, v: j.v / d0.B, baisse: n }; });
      S.negoDonnant.dites = JSON.parse(dites); // essais hors du compte des tournures
      const fort = js.find(j => j.sujet !== 'primeMatch');
      if (fort) { remettre(); r.fort = { sujet: fort.sujet, v: fort.v / d0.B, ...insister([fort.sujet]) }; r.signableFort = dos().statut === 'ouvert' && passe(); }
      const faible = js.filter(j => j.v > 0 && j.sujet !== 'primeMatch' && j.v < .03 * d0.B).at(-1);
      if (faible) { remettre(); r.faible = { sujet: faible.sujet, v: faible.v / d0.B, ...insister([faible.sujet]) }; }
      // Donné d'abord sans rien demander, réclamé au tour suivant.
      if (fort) { remettre(); jouer([fort.sujet], 0); r.differe = insister([]); }
      if (js.some(j => j.sujet === 'primeMatch')) { remettre(); r.prime = insister(['primeMatch']); }
      delete S.negoDonnant.dossiers[cle];
    }
    delete globalThis.nativeAncienContrepartieSalaire;
    if (l.avant && l.apres) out.push(l);
  }
  return out;
};
const reglages = require('../native/engine/nego-donnant.json'), tout = [];
for (const c of clubs) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try { creer(jeu, c); tout.push(...JSON.parse(jeu.bridge.vm.run('JSON.stringify((()=>{const REG=' + JSON.stringify(reglages) + ';return (' + sonde + ')(' + par + ');})())')).map(x => ({ club: c, ...x }))); } finally { jeu.fermer?.(); }
}
const pc = x => (100 * x).toFixed(1).replace('.', ',') + ' %';
const bilan = (nom, l) => {
  if (!l.length) return;
  console.log('\n== ' + nom + ' : ' + l.length + ' négociations, salaires demandés ' + Math.min(...l.map(x => x.salaire)) + ' à ' + Math.max(...l.map(x => x.salaire)));
  for (const k of ['sans', 'faible', 'fort', 'differe', 'prime']) for (const regle of ['avant', 'apres']) {
    const m = l.filter(x => x.avant[k] && x.apres[k]), t = m.reduce((a, x) => a + x.salaire, 0); if (!t) continue;
    console.log(k.padEnd(8), regle, String(m.length).padStart(4), 'baisse', pc(m.reduce((a, x) => a + x[regle][k].baisse, 0) / t), '· nette', pc(m.reduce((a, x) => a + x[regle][k].net, 0) / t), '· au plus', pc(Math.max(...m.map(x => x[regle][k].baisse / x.salaire))), '· rompus', m.filter(x => x[regle][k].rompu).length);
  }
};
for (const c of clubs) for (const regle of ['avant', 'apres']) { const l = tout.filter(x => x.club === c), t = l.reduce((a, x) => a + x.public, 0); console.log('club', c, regle, '· signables dans le budget : à la demande', l.filter(x => x[regle].signable).length, ', après une vraie contrepartie', l.filter(x => x[regle].signableFort).length, 'sur', l.length, '· prix final net / prix public', pc(l.reduce((a, x) => a + x.salaire - (x[regle].fort?.net || 0), 0) / t)); }
for (const c of clubs) bilan('club ' + c, tout.filter(x => x.club === c));
for (const a of [...new Set(tout.map(x => x.caractere))]) bilan('agent ' + (a || 'sans'), tout.filter(x => x.caractere === a));
bilan('jusqu’à 24 ans', tout.filter(x => x.age <= 24)); bilan('30 ans et plus', tout.filter(x => x.age >= 30));
bilan('moins de 3 000 €', tout.filter(x => x.salaire < 3000)); bilan('10 000 € et plus', tout.filter(x => x.salaire >= 10000));
bilan('ensemble', tout);
console.log('\nUn seul échange, par jeton (baisse / salaire demandé) :');
for (const j of [...new Set(tout.flatMap(x => x.avant.jetons.map(y => y.sujet)))]) {
  const m = regle => tout.map(x => [x, x[regle].jetons.find(y => y.sujet === j)]).filter(y => y[1]), f = regle => { const l = m(regle); return pc(l.reduce((a, y) => a + y[1].baisse, 0) / l.reduce((a, y) => a + y[0].salaire, 0)); };
  console.log(j.padEnd(15), m('avant').length, 'avant', f('avant'), 'après', f('apres'));
}
console.log('\nDemande d’ouverture / prix public : ' + pc(tout.reduce((a, x) => a + x.salaire, 0) / tout.reduce((a, x) => a + x.public, 0)));
for (const regle of ['avant', 'apres']) {
  const t = tout.flatMap(x => x[regle].textes.map(y => [...y, x.club]));
  for (const [nom, l] of [['répliques', t.map(x => [x[1], x[3]])], ['raisons', t.filter(x => x[2]).map(x => [x[2], x[3]])]]) {
    const m = l.map(x => x[0].replace(/\d[\d  ]*/g, '#')), u = {}, der = {}; let ecart = Infinity;
    m.forEach((x, i) => { u[x] = (u[x] || 0) + 1; const c = x + l[i][1]; if (der[c] !== undefined) ecart = Math.min(ecart, i - der[c]); der[c] = i; });
    console.log(regle, nom, l.length, '· différentes', Object.keys(u).length, '· plus grande répétition', Math.max(0, ...Object.values(u)), '· plus petit écart', ecart);
  }
  const non = t.filter(x => x[0] !== 'accepte'); console.log(regle, 'refus ou contre expliqués', non.filter(x => x[2]).length + '/' + non.length);
}
if (process.argv.includes('--detail')) for (const x of tout) console.log(JSON.stringify({ ...x, avant: { ...x.avant, textes: undefined }, apres: x.apres }));
