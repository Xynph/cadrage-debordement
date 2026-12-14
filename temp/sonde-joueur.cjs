'use strict';
// Sonde jetable : joue en « joueur » (Continuer, cadence journalière, courrier réel).
const assert = require('node:assert/strict');
const M = require('../tests/helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('../tests/helpers/scene-match-talks.cjs');
const club = +(process.argv[2] || 29), maxStops = +(process.argv[3] || 60), seed = process.argv[4] ? +process.argv[4] : undefined;
const dataDir = process.argv[5];
const jeu = M.ouvrir({ testVm: true, deferredCommits: true, mandatoryPress: false, ...(dataDir ? { dataDir } : {}), ...(seed ? { seed } : {}) });
const vm = jeu.bridge.vm;
let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club }));
console.log('date', m.meta.calendarToday, 'phase', m.meta.phase, 'clés clubLife', Object.keys(m.clubLife || {}).join(','));
const out = [];
const t0 = Date.now();
for (let i = 0; i < maxStops; i++) {
  m = jeu.regler(m);
  if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); out.push(['MATCH', m.meta.calendarToday]); continue; }
  if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
  const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, stops: {} });
  if (!r.ok) { console.log('REFUS', m.meta.calendarToday, r.error); break; }
  m = r.model;
  const a = m.meta.advanceUntilEvent;
  out.push([m.meta.calendarToday, a.stop.kind, a.stop.type, a.stop.label, a.stop.detail, a.stop.nature, a.days, a.queue?.length]);
  if (a.stop.kind === 'blocage' ) { console.log('BLOCAGE', JSON.stringify(a.stop)); break; }
}
for (const o of out) console.log(JSON.stringify(o));
console.log('temps', ((Date.now() - t0) / 1000) | 0, 's; mails', vm.run('(S.clubMail&&S.clubMail.mails||[]).length'));
if (dataDir) jeu.call('save');
jeu.fermer();
