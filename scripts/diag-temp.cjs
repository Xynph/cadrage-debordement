'use strict';
// Temporaire : rejoue l'état fautif avec la vraie partie (sans mode rapide).
const fs = require('node:fs'), zlib = require('node:zlib');
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const e = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(process.argv[2])));
const jeu = ouvrir({ testVm: true, partieJoueur: true, seed: 4242 }), run = s => jeu.bridge.vm.run(s);
jeu.call('new_career', { mode: 'world-champ', club: 0, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] });
jeu.bridge.vm.reprendre(e);
const dire = (t, v) => console.log(t, JSON.stringify(v));
const etat = () => JSON.parse(run("JSON.stringify({date:CDWorldCareer.calendarToday(S),phase:S.phase,semaine:S.worldMode.week,saison:S.season,club:S.club,reprise:S.reprise&&{season:S.reprise.season,today:S.reprise.today,auto:S.reprise.auto,plan:!!S.reprise.plan,amicaux:S.reprise.amicaux,camp:S.reprise.camp,stage:S.reprise.stage,choice:S.reprise.choice},due:CDReprise.due(S),enAttente:CDReprise.pending(S)&&true})"));
dire('ETAT', etat());
const essai = (cmd, p) => { const r = jeu.brut(cmd, p); dire('ESSAI ' + cmd + ' ' + JSON.stringify(p || {}).slice(0, 80), r.ok ? { ok: true, due: r.model.clubLife?.reprise?.due, date: r.model.meta.calendarToday, ready: r.model.meta.calendarCadence?.matchReady, stop: r.model.meta.advanceUntilEvent?.stop } : { erreur: String(r.error).slice(0, 300) }); return r; };
let r = essai('snapshot', {}); let m = r.model;
for (const k of m?.clubLife?.reprise?.due || []) { essai('reprise_decide', { decision: k, option: 'staff' }); essai('reprise_decide', { decision: k, option: 'equilibre' }); }
dire('APRES DECISION', etat());
for (let i = 0; i < 6; i++) { r = essai('advance_until_event', { fromDate: run('CDWorldCareer.calendarToday(S)') }); if (!r.ok) { essai('advance_day', { fromDate: run('CDWorldCareer.calendarToday(S)') }); break; } m = r.model; if (m.meta.calendarCadence?.matchReady) break; }
dire('FIN', etat());
const x = jeu.brut('export', { proof: true }); dire('EXPORT', x.ok ? Buffer.byteLength(x.model.meta.exportText) : String(x.error).slice(0, 200));
jeu.fermer();
