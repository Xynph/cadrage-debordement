'use strict';
// Jetable : deux saisons d'affilée avec et sans la règle (processus séparés), carrière comparée à chaque étape.
const vm = require('node:vm'), rc = vm.runInContext; vm.runInContext = (c, x, o) => rc(c, x, { ...o, timeout: Math.max(o?.timeout ?? 0, 600000) });
const fs = require('node:fs'), assert = require('node:assert/strict'), H = require('./helpers/courrier-deux-semaines.cjs'), M = require('./helpers/carriere-monde.cjs');
const graine = Number(process.argv[2]), mode = process.argv[3], sortie = m => '/tmp/serie-' + graine + '-' + m + '.json';
if (mode !== 'compare') {
  const etapes = [], t0 = Date.now(), tailles = []; let n = 0;
  const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, seed: graine, partieJoueur: true, arriveeClub: true, courrierDeuxSemaines: mode === 'avec' }), run = s => jeu.bridge.vm.run(s), lettres = new Map();
  let m = M.creer(jeu, 29), fins = 0, fini = false;
  const relever = () => { for (const x of JSON.parse(run('JSON.stringify([...(S.clubMail?.mails??[]).map(m=>({...m,status:0,choice:0,verdict:0,delegue:0,recu:0,dossierTransfert:0,crise:0})),...(S.national?.mail??[])])'))) if (!lettres.has(x.id)) lettres.set(x.id, JSON.stringify(x)); };
  const etape = () => { etapes.push([m.meta.calendarToday, H.sections(run), jeu.bridge.vm.seed()]); run('validateCareer(S)'); tailles.push([m.meta.calendarToday, Number(run('S.clubMail.mails.length')), Number(run('S.national?.mail?.length??0')), Number(run('JSON.stringify(S.clubMail).length'))]); console.log(mode, n, JSON.stringify(tailles.at(-1)), Math.round((Date.now() - t0) / 1000) + ' s'); };
  while (fins < 2 && Date.now() - t0 < 70 * 60000) {
    m = jeu.regler(m); relever();
    if (run('S.phase') === 'ended') {
      if (!fini) { fini = true; fins++; etape(); if (fins === 2) break; }
      const r = jeu.brut('next_season', { confirmed: true });
      if (r.ok) { fini = false; m = jeu.regler(r.model); relever(); etape(); }
      else { assert.match(r.error, /intersaison/); m = jeu.call('advance_day', { fromDate: m.meta.calendarToday }); relever(); }
      continue;
    }
    if (m.meta.calendarCadence?.matchReady && m.next) m = M.jouerLeMatch(jeu, m); else m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
    relever(); if (n++ % 30 === 0) etape();
    if (n % 30 === 1) fs.writeFileSync(sortie(mode), JSON.stringify({ lettres: [...lettres.values()], etapes, tailles }));
  }
  fs.writeFileSync(sortie(mode), JSON.stringify({ lettres: [...lettres.values()], etapes, tailles })); jeu.fermer();
} else {
  const [a, b] = ['avec', 'sans'].map(x => JSON.parse(fs.readFileSync(sortie(x)))); let ecart = false;
  const k = a.lettres.findIndex((l, i) => l !== b.lettres[i]), communes = Math.min(a.lettres.length, b.lettres.length);
  console.log('lettres', a.lettres.length, b.lettres.length, k < 0 || k >= communes ? 'identiques' : (ecart = true, 'DIFFÉRENTES ' + a.lettres[k].slice(0, 300) + ' / ' + b.lettres[k].slice(0, 300)));
  a.etapes.forEach(([d, s, g], i) => { const [d2, s2, g2] = b.etapes[i] ?? []; if (!s2) return console.log(d, 'absente'); const e = [...new Set([...Object.keys(s), ...Object.keys(s2)])].filter(x => s[x] !== s2[x]); if (d !== d2 || g !== g2) e.push('jour/hasard'); if (e.length) ecart = true; console.log(d, e.length ? 'ÉCARTS ' + e : 'identique (' + Object.keys(s).length + ')', JSON.stringify(a.tailles[i]), JSON.stringify(b.tailles[i])); });
  process.exitCode = ecart ? 1 : 0;
}
