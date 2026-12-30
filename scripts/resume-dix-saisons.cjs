'use strict';
// Condensé des relevés de scripts/mesure-equilibre-saisons.cjs sur de longues carrières : une ligne JSON par carrière et par saison
// (équilibre et répétition des textes), puis les textes les plus répétés. Lit des .json ou .json.gz.
// Usage : node scripts/resume-dix-saisons.cjs m1.json.gz m2.json.gz … [--textes 20]
const fs = require('node:fs'), zlib = require('node:zlib');
const args = process.argv.slice(2), i = args.indexOf('--textes'), TOP = i >= 0 ? Number(args[i + 1]) : 0;
const fichiers = args.filter((a, k) => !a.startsWith('--') && (i < 0 || k !== i + 1));
const lire = f => JSON.parse((f.endsWith('.gz') ? zlib.gunzipSync : x => x)(fs.readFileSync(f)));
const moy = v => v.length ? v.reduce((a, b) => a + b, 0) / v.length : null, r = (x, n = 1) => x === null || !Number.isFinite(x) ? null : Math.round(x * 10 ** n) / 10 ** n;
const cumul = {}, precedent = {};
for (const R of fichiers.map(lire).sort((a, b) => a.graine - b.graine || a.club - b.club || a.saisons[0].saison - b.saisons[0].saison)) {
  const cle = `g${R.graine} c${R.club}`;
  if (R.erreur) console.log(cle, 'ERREUR', JSON.stringify(R.erreur).slice(0, 900));
  for (const s of R.saisons) {
    const fin = s.fin || s.debut, ap = s.apresBascule, g = fin.filter(c => c.id !== R.club), moi = fin.find(c => c.id === R.club), ligues = {};
    for (const c of fin) (ligues[c.ligue] ||= []).push(c);
    const ecart = {};
    for (const l of ['elite', 'accession', 'nationale']) { const p = (ligues[l] || []).map(c => c.points).filter(Number.isFinite).sort((a, b) => b - a); if (p.length) ecart[l] = [p[0], p.at(-1)]; }
    const avant = precedent[cle], mv = s.palmares?.movement, redescendus = avant && mv ? avant.filter(x => mv.relegated.includes(x)).length : null;
    const champions = s.palmares?.champions || {};
    const sem = s.semaines, moiS = sem.map(x => x.confiance ?? x.trust);
    const T = s.textes, uniques = o => Object.keys(o || {}).length;
    console.log(JSON.stringify({ c: cle, s: s.saison, complete: !!s.apresBascule,
      note: s.monde && [r(s.monde.avant.note, 2), r(s.monde.apres.note, 2)], bandes: s.repartition, age: s.monde && [r(s.monde.avant.age), r(s.monde.apres.age)], joueurs: s.monde?.apres.n,
      niveau23: { elite: r(moy((ap || fin).filter(c => c.ligue === 'elite').map(c => c.niveau23))), nationale: r(moy((ap || fin).filter(c => c.ligue === 'nationale').map(c => c.niveau23))) },
      masseSurLimite: [s.debut, fin, ap].map(L => L ? L.filter(c => c.id !== R.club && c.limite && c.masse > c.limite + 500).length : null), surPlafond: [s.debut, fin, ap].map(L => L ? L.filter(c => c.id !== R.club && c.plafond && c.masse > c.plafond).length : null), geres: g.length,
      sousZero: g.filter(c => c.cash < 0).length, endettes: (ap || fin).filter(c => c.id !== R.club && c.dette > 0).length, detteTotaleM: r((ap || fin).reduce((a, c) => a + c.dette, 0) / 1e6), caisseMedElite: r([...fin].filter(c => c.ligue === 'elite').map(c => c.cash / 1e6).sort((a, b) => a - b)[7]),
      promus: mv?.promoted.length ?? null, redescendus, promusPrecedents: avant?.length ?? null, champions, ecart,
      blessuresParClub: r(Object.values(s.blessures).flat().length / s.debut.length), blessesALaFois: r(moy(sem.filter(x => x.semaine >= 4).map(x => moy(Object.values(x.blesses))))),
      manager: { club: sem.at(-1)?.club, rang: moi?.rang, sur: moi?.sur, objectif: s.objectifs.find(o => o.type === 'rank')?.target ?? null, ligue: moi?.ligue, confiance: [sem[0]?.trust, Math.min(...sem.map(x => x.trust)), sem.at(-1)?.trust], renvois: (s.renvoi?.renvois || []).filter(x => x.saison === s.saison).length, effectif: [s.debut.find(c => c.id === R.club)?.effectif, moi?.effectif], masseSurLimite: moi?.limite ? moi.masse > moi.limite : null, cashM: r((moi?.cash ?? 0) / 1e6) },
      msSemaine: sem.length ? [...sem.map(x => x.ms)].sort((a, b) => a - b)[sem.length >> 1] : null, etatMo: [r(s.poidsDebut.etat / 1e6), r(s.poidsFin?.etat / 1e6)], compresseMo: [r(s.poidsDebut.compresse / 1e6), r(s.poidsFin?.compresse / 1e6)], libres: s.poidsFin?.libres, refus: s.refusSauvegarde || null, semaines: sem.length,
      textes: T && { lettres: T.lettres, corps: uniques(T.corps), sujets: uniques(T.sujets), types: uniques(T.types), questions: Object.values(T.questions).reduce((a, b) => a + b, 0), questionsDiff: uniques(T.questions), fil: Object.values(T.fil).reduce((a, b) => a + b, 0), filDiff: uniques(T.fil), erreur: T.erreur },
      minutes: s.minutes }));
    precedent[cle] = mv?.promoted || null;
    if (T) for (const k of ['types', 'corps', 'sujets', 'phrases', 'questions', 'fil']) { const C = cumul[k] ||= {}; for (const [t, n] of Object.entries(T[k])) { const e = C[t] ||= { n: 0, saisons: new Set() }; e.n += n; e.saisons.add(cle + ' ' + s.saison); } }
  }
}
if (TOP) for (const [k, C] of Object.entries(cumul)) {
  const L = Object.entries(C).sort((a, b) => b[1].n - a[1].n), total = L.reduce((a, [, e]) => a + e.n, 0);
  console.log(`\n## ${k} : ${total} en tout, ${L.length} différents`);
  for (const [t, e] of L.slice(0, TOP)) console.log(`${e.n}  (${r(e.n / e.saisons.size)} par saison où il paraît)  ${t.slice(0, 200)}`);
}
