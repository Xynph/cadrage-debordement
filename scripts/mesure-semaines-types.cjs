'use strict';
// Deux semaines ordinaires d'octobre jouées à « Continuer » depuis un début de saison gardé : arrêts rendus au manager, par genre,
// et durée de chaque appui (moteur seul, modèle complet). Sans --etat : carrière neuve.
// Usage : node --max-old-space-size=4000 scripts/mesure-semaines-types.cjs --graine 7 --club 29 [--etat g7-c29-s4.br] [--jours 14]
const fs = require('node:fs'), zlib = require('node:zlib');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const etat = opt('--etat', null), JOURS = Number(opt('--jours', 14));
const jeu = ouvrir({ testVm: true, partieJoueur: true, seed: Number(opt('--graine', 7)) }), run = src => jeu.bridge.vm.run(src);
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: Number(opt('--club', 29)), feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
if (etat) { jeu.bridge.vm.reprendre(JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(etat)))); model = jeu.regler(jeu.call('snapshot')); }
const jour = () => run('CDWorldCareer.calendarToday(S)');
const regler = m => { m = jeu.regler(m); for (const decision of m?.clubLife?.reprise?.due || []) m = jeu.call('reprise_decide', { decision, option: 'equilibre' }); return m; };
// Jusqu'au premier lundi compté : les matchs sont délégués, rien n'est relevé.
const annee = Number(jour().slice(0, 4)), debut = annee + '-10-05';
for (let g = 0; g < 200 && jour() < debut; g++) {
  model = regler(model);
  model = model.meta.calendarCadence?.matchReady && model.next ? jouerLeMatch(jeu, model) : jeu.call('advance_day', { fromDate: model.meta.calendarToday });
}
const fin = new Date(Date.parse(jour()) + JOURS * 86400000).toISOString().slice(0, 10), arrets = [], refus = [];
for (let g = 0; g < 80 && jour() < fin; g++) {
  model = regler(model);
  const t = Date.now(), r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
  if (!r.ok) { refus.push(String(r.error).slice(0, 200)); break; }
  model = r.model;
  const a = model.meta.advanceUntilEvent;
  arrets.push({ date: a.to || model.meta.calendarToday, kind: a.stop.kind, type: a.stop.type || null, ms: Date.now() - t });
  if (a.stop.kind === 'match') { model = jouerLeMatch(jeu, model); continue; }
  const conf = model.clubLife?.press?.conference;
  if (a.stop.kind === 'conference' && conf?.available && conf.questions?.length) {
    const p = jeu.brut('press_conference', { context: model.clubLife.press.context, answers: conf.questions.map(q => ({ questionId: q.id, answerId: q.answers[0].id })), ...(typeof conf.invitationId === 'string' ? { invitationId: conf.invitationId } : {}) });
    if (p.ok) model = p.model;
  }
}
const genres = {};
for (const a of arrets) { const k = a.kind + (a.type ? ':' + a.type : ''); genres[k] = (genres[k] || 0) + 1; }
const ms = arrets.map(a => a.ms).sort((x, y) => x - y), e = jeu.brut('export', { proof: true });
console.log(JSON.stringify({ etat: etat && etat.split('/').pop(), jours: JOURS, depuis: debut, appuis: arrets.length, genres, medianeMs: ms[ms.length >> 1] ?? null, maxMs: ms.at(-1) ?? null, exportOctets: e.ok ? Buffer.byteLength(e.model.meta.exportText) : String(e.error).slice(0, 120), refus }));
jeu.fermer();
