'use strict';
// node bloque.cjs <racine> jouer|reprendre <fichier>
const [R, quoi, f] = process.argv.slice(2), fs = require('fs'), M = require(require('path').resolve(R) + '/tests/helpers/carriere-monde.cjs');
if (quoi === 'jouer') {
  const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, arriveeClub: true, seed: 7 }), vm = c => jeu.bridge.vm.run(c);
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] })), bon = null;
  for (;;) { m = jeu.regler(m); const e = jeu.bridge.vm.etat(), d = m.meta.calendarToday;
    const ok = (() => { try { vm('validateCareer(S)'); return true; } catch (x) { console.log(d, x.message); return false; } })();
    if (!ok) { fs.writeFileSync(f + '-bloque.json', JSON.stringify(e)); fs.writeFileSync(f + '-veille.json', JSON.stringify(bon)); console.log('refusée le', d, vm('S.clubMail.mails.length'), vm('S.clubMail.mails.filter(m=>m.arrivee).length')); process.exit(0); }
    bon = e; if (d > '2026-12-31') throw Error('jamais refusée');
    if (m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical') m = M.jouerLeMatch(jeu, m); else m = jeu.call('advance_day', { fromDate: d }); }
} else for (const n of ['-veille', '-bloque']) {
  const v = M.ouvrir({ testVm: true, partieJoueur: true, arriveeClub: true, deferredCommits: true, journal: true, seed: 7 });
  try { v.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff' }); v.bridge.vm.reprendre(JSON.parse(fs.readFileSync(f + n + '.json', 'utf8'))); let m = v.regler(v.call('snapshot')); const d = m.meta.calendarToday;
    for (let j = 0; j < 4; j++) { m = m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(v, m) : v.regler(v.call('advance_day', { fromDate: m.meta.calendarToday })); v.bridge.flush(); }
    v.call('save'); console.log(n, d, '→', m.meta.calendarToday, 'enregistrée'); } catch (e) { console.log(n, 'REFUS', e.message); process.exitCode = 1; } finally { v.fermer(); }
}
