'use strict';
// Tableaux Markdown des relevés de scripts/mesure-equilibre-saisons.cjs, saison par saison, toutes carrières réunies.
// Une saison coupée en route (limite de temps) ne compte que pour les notes, les blessés à la fois et la confiance ; elle est signalée.
// Plusieurs relevés d'une même carrière (saisons jouées en plusieurs fois, --depuis) sont recousus.
// Usage : node scripts/tableau-equilibre.cjs m1.json m2.json …
const fs = require('node:fs');
const lireReleve = f => { const j = JSON.parse(fs.readFileSync(f, 'utf8')), a = j.analyse || j; return a.gz ? JSON.parse(require('node:zlib').gunzipSync(Buffer.from(a.gz, 'base64'))) : a; };
const carrieres = new Map();
for (const r of process.argv.slice(2).map(lireReleve).filter(r => r.saisons)) {
  const k = r.graine + '-' + r.club, c = carrieres.get(k);
  if (!c) { carrieres.set(k, r); continue; }
  for (const s of r.saisons) { const i = c.saisons.findIndex(x => x.saison === s.saison); if (i < 0) c.saisons.push(s); else if (!c.saisons[i].apresBascule && (s.apresBascule || s.semaines.length > c.saisons[i].semaines.length)) c.saisons[i] = s; }
  if (r.erreur) c.erreur = r.erreur;
}
const R = [...carrieres.values()]; R.forEach(r => r.saisons.sort((a, b) => a.saison - b.saison));
const moy = v => v.length ? v.reduce((a, b) => a + b, 0) / v.length : NaN, med = v => [...v].sort((a, b) => a - b)[v.length >> 1];
const f = (x, n = 2) => Number.isFinite(x) ? x.toFixed(n).replace('.', ',') : '—', M = x => f(x / 1e6, 1);
const ligne = c => console.log('| ' + c.join(' | ') + ' |'), entete = c => { console.log(''); ligne(c); ligne(c.map(() => '---')); };
const saisons = [...new Set(R.flatMap(r => r.saisons.map(s => s.saison)))].sort((a, b) => a - b);
for (const n of saisons) {
  const S = R.flatMap(r => r.saisons.filter(s => s.saison === n && s.semaines.length > 1).map(s => ({ r, s }))), C = S.filter(({ s }) => s.apresBascule || s.fin && !s.incomplete);
  console.log(`\n## Saison ${n} : ${S.length} carrières, dont ${C.length} saisons complètes`);
  const parSemaine = (r, s, joue) => s.semaines.filter(x => x.semaine >= 4).map(x => { const B = s.debut.filter(c => (c.id === r.club) === joue); return moy(B.map(c => x.blesses[c.id] || 0)); });
  entete(['Carrière', 'Blessés à la fois, clubs gérés', 'Club joué (max)', 'Durée moyenne (sem.)', 'Blessures / club', '≥ 13 sem. / club', 'Durée médiane']);
  for (const { r, s } of S) { const d = Object.values(s.blessures).flat(), j = parSemaine(r, s, true), nb = s.debut.length;
    ligne([`g${r.graine} c${r.club}${s.incomplete || !s.fin ? ' (coupée)' : ''}`, f(moy(parSemaine(r, s, false))), f(moy(j)) + ' (' + Math.max(...j) + ')', f(moy(d), 1), f(d.length / nb, 1), f(d.filter(x => x >= 13).length / nb), med(d)]); }
  const N = S.filter(({ s }) => s.notes), somme = (k, i) => N.reduce((a, { s }) => a + s.notes[k][i], 0), hdm = Array.from({ length: 15 }, (_, k) => N.reduce((a, { s }) => a + s.hdm[k], 0)), total = hdm.reduce((a, b) => a + b, 0);
  entete(['Maillot', ...hdm.map((_, k) => k + 1)]);
  ligne(['Note moyenne', ...hdm.map((_, k) => f(somme(k, 1) / somme(k, 0)))]);
  ligne(['Homme du match (%)', ...hdm.map(x => f(100 * x / total, 1))]);
  console.log(`\n${N.reduce((a, { s }) => a + s.notes.reduce((b, t) => b + t[0], 0), 0)} notes, ${total} matchs.`);
  entete(['Carrière', 'Objectif', 'Place', 'Confiance début / plus bas / fin', 'Étapes', 'Renvoi (semaine)', 'Caisse début / plus bas / fin (M€)', 'Niveau des 23', 'Effectif']);
  for (const { r, s } of S) { const t = s.semaines.map(x => x.trust), c = s.semaines.map(x => x.caisse.find(y => y[0] === x.club)?.[1] ?? NaN).filter(Number.isFinite), d = s.debut.find(x => x.id === r.club), e = s.fin?.find(x => x.id === r.club);
    ligne([`g${r.graine} c${r.club}${s.incomplete || !s.fin ? ' (coupée)' : ''}`, s.objectifs.find(o => o.type === 'rank')?.target ?? '—', e ? e.rang + '/' + e.sur : s.semaines.at(-1).rang, `${t[0]} / ${Math.min(...t)} / ${t.at(-1)}`, [...new Set(s.semaines.map(x => x.etape))].join(' → '),
      (s.renvoi?.renvois || []).filter(x => x.saison === n).map(x => x.semaine).join(', ') || '—', `${M(d.cash)} / ${M(Math.min(...c))} / ${M(c.at(-1))}`, `${f(d.niveau23, 1)} → ${f(e?.niveau23, 1)}`, `${d.effectif} → ${e?.effectif ?? '—'}${s.apresBascule ? ' → ' + s.apresBascule.find(x => x.id === r.club).effectif : ''}`]); }
  entete(['Carrière', 'Gérés passés sous zéro', 'Sous zéro à la fin', 'Endettés après la bascule', 'Caisse médiane début → fin → bascule (M€)', 'Gérés dont la caisse baisse', 'Au-dessus du plafond début / fin / bascule', 'Arrivées de libres', 'Mutations', 'Libres 75+ : août / janvier / bascule']);
  for (const { r, s } of C) { const g = L => L.filter(c => c.id !== r.club), A = s.apresBascule, F = A || s.fin, trop = L => L ? g(L).filter(c => c.plafond && c.masse > c.plafond).length : '—', neg = new Set(s.semaines.flatMap(x => x.caisse.filter(c => c[1] < 0 && c[0] !== r.club).map(c => c[0])));
    ligne([`g${r.graine} c${r.club}`, neg.size, g(s.fin).filter(c => c.cash < 0).length, A ? g(A).filter(c => c.dette > 0).length : '—', `${f(med(g(s.debut).map(c => c.cash)) / 1e6)} → ${f(med(g(s.fin).map(c => c.cash)) / 1e6)} → ${A ? f(med(g(A).map(c => c.cash)) / 1e6) : '—'}`,
      g(F).filter(c => { const d = s.debut.find(x => x.id === c.id); return c.cash - c.dette < d.cash - d.dette; }).length + '/' + g(F).length, `${trop(s.debut)} / ${trop(s.fin)} / ${trop(A)}`, s.mouvements.libreVersClub + (s.bascule?.libreVersClub || 0), s.mouvements.clubVersClub + (s.bascule?.clubVersClub || 0),
      [s.libres[0], s.libres.find(l => l.date.slice(5, 7) === '01'), A ? s.libres.at(-1) : null].map(l => l?.n75 ?? '—').join(' / ')]); }
  const T = [['≤ 20', 0, 20], ['21-23', 21, 23], ['24-26', 24, 26], ['27-29', 27, 29], ['30-32', 30, 32], ['33-34', 33, 34], ['35+', 35, 99]], G = C.filter(({ s }) => s.ages);
  if (G.length) {
    entete(['Carrière', ...T.map(t => t[0]), 'Note moyenne du monde', '80 et plus', '85 et plus', 'Âge moyen']);
    for (const { r, s } of G) ligne([`g${r.graine} c${r.club}`, ...T.map(([, a, b]) => { let k = 0, d = 0; for (const [age, v] of Object.entries(s.ages)) if (+age >= a && +age <= b) { k += v[0]; d += v[3] - v[1]; } return (d > 0 ? '+' : '') + f(d / k); }),
      `${f(s.monde.avant.note)} → ${f(s.monde.apres.note)}`, `${s.monde.avant.n80} → ${s.monde.apres.n80}`, `${s.monde.avant.n85} → ${s.monde.apres.n85}`, `${f(s.monde.avant.age, 1)} → ${f(s.monde.apres.age, 1)}`]);
  }
}

// Plusieurs saisons d'affilée (relevés du 27/12/2026) : moral, départs, matchs, palmarès, jeunes, temps et poids.
if (R.some(r => r.saisons.some(s => s.matchs))) {
  const tout = R.flatMap(r => r.saisons.filter(s => s.matchs && s.semaines.length > 1).map(s => ({ r, s }))), nom = ({ r, s }) => `g${r.graine} c${r.club} s${s.saison}${s.apresBascule ? '' : ' (coupée)'}`, pct = (a, b) => b ? f(100 * a / b, 1) : '—';
  console.log('\n## Saisons d’affilée');
  entete(['Carrière', 'Condition 1re journée nous / ligue', 'Blessés 1re journée nous / ligue', 'Moral moyen (bas-haut)', 'Moral des rivaux', 'Veulent partir (max)', 'Mécontents (max)', 'Recrues', 'Masse / plafond', 'Lettres du conseil', 'ms par semaine', 'État Mo début → fin', 'Compressé Mo']);
  for (const x of tout) { const { r, s } = x, w = s.semaines.filter(y => y.joues > 0), m = w.map(y => y.moral), c = s.condition, d = (s.fin || s.debut).find(y => y.id === r.club), L = Object.entries(s.courriers).filter(([k]) => /conseil_|renvoi|ultimatum|avertissement|mi_saison/.test(k) && !/defi/.test(k)).map(([k, v]) => k + ' ' + v).join(', ');
    ligne([nom(x), c ? `${f(c.moi.condition, 1)} / ${f(c.ligue.condition, 1)}` : '—', c ? `${f(c.moi.blesses, 0)} / ${f(c.ligue.blesses, 1)}` : '—', `${f(moy(m), 1)} (${Math.min(...m)}-${Math.max(...m)})`, f(moy(w.map(y => y.moralAutres)), 1), Math.max(...w.map(y => y.veulentPartir)), Math.max(...w.map(y => y.mecontents)), s.recrues.length, `${M(d?.masse)} / ${d?.plafond ? M(d.plafond) : '—'}`, L || '—', med(s.semaines.map(y => y.ms)), `${f(s.poidsDebut.etat / 1e6, 1)} → ${f(s.poidsFin?.etat / 1e6, 1)}`, `${f(s.poidsDebut.compresse / 1e6, 1)} → ${f(s.poidsFin?.compresse / 1e6, 1)}`]); }
  const comps = [...new Set(tout.flatMap(({ s }) => s.matchs.filter(m => m[1] === 'league').map(m => m[0])))];
  for (const n of saisons) {
    entete([`Saison ${n}, championnat`, 'Matchs', 'Favori vainqueur (écart ≥ 1), %', 'Écart ≤ 7, %', 'Domicile, %', 'Points par match', 'Champions', 'Niveau des 23 début → bascule', 'Écart-type entre clubs']);
    for (const k of comps) { const T = tout.filter(({ s }) => s.saison === n), X = T.flatMap(({ s }) => s.matchs.filter(m => m[0] === k && m[1] === 'league')), F = X.filter(m => Math.abs(m[6] - m[7]) >= 1 && m[3][0] !== m[3][1]), niv = L => { const c = L?.filter(y => y.ligue === k).map(y => y.niveau23) || [], a = moy(c); return [a, Math.sqrt(moy(c.map(v => (v - a) ** 2)))]; };
      const ch = {}; for (const { s } of T) { const id = s.palmares?.champions?.[k]; if (id !== undefined && id !== null) { const q = s.debut.find(y => y.id === id)?.nom ?? id; ch[q] = (ch[q] || 0) + 1; } }
      const D = T.filter(({ s }) => s.apresBascule), a = D.map(({ s }) => niv(s.debut)), b = D.map(({ s }) => niv(s.apresBascule));
      ligne([k, X.length, pct(F.filter(m => Math.sign(m[3][0] - m[3][1]) === Math.sign(m[6] - m[7])).length, F.length), pct(X.filter(m => Math.abs(m[3][0] - m[3][1]) <= 7).length, X.length), pct(X.filter(m => m[3][0] > m[3][1]).length, X.length), f(moy(X.map(m => m[3][0] + m[3][1])), 1),
        Object.entries(ch).sort((p, q) => q[1] - p[1]).map(([q, v]) => q + (v > 1 ? ' ×' + v : '')).join(', ') || '—', `${f(moy(a.map(v => v[0])), 1)} → ${f(moy(b.map(v => v[0])), 1)}`, `${f(moy(a.map(v => v[1])), 1)} → ${f(moy(b.map(v => v[1])), 1)}`]); }
  }
  entete(['Carrière', 'Arrivés dans un club', 'dont ≤ 20 ans', 'Note / potentiel des ≤ 20 ans', 'Disparus', 'Note des disparus', 'Promus Top 14', 'Relégués Top 14']);
  for (const x of tout.filter(({ s }) => s.arrives)) { const { s } = x, j = s.arrives.filter(a => a[2] <= 20), g = id => s.debut.find(y => y.id === id)?.nom ?? id;
    ligne([nom(x), s.arrives.length, j.length, `${f(moy(j.map(a => a[1])), 1)} / ${f(moy(j.map(a => a[3] ?? NaN).filter(Number.isFinite)), 1)}`, s.retires.length, f(moy(s.retires.map(a => a[1])), 1), (s.palmares.movement?.promoted || []).map(g).join(', '), (s.palmares.movement?.relegated || []).map(g).join(', ')]); }
  console.log('\nMêmes champions d’une saison à l’autre, par carrière et championnat :');
  for (const r of R) { const S = r.saisons.filter(s => s.palmares); if (S.length < 2) continue; const c = comps.map(k => [k, S.map(s => s.palmares.champions[k])]); console.log(`g${r.graine} c${r.club} : ` + c.map(([k, v]) => k + ' ' + v.map(id => S[0].debut.find(y => y.id === id)?.nom ?? id).join(' / ')).join(' ; ')); }
  for (const r of R) if (r.erreur) console.log(`ERREUR g${r.graine} c${r.club} : ` + JSON.stringify(r.erreur).slice(0, 600));
}
