'use strict';
// Temporaire : depuis l'état gardé avant le match refusé, essais en vraie partie (sans mode rapide).
const fs = require('node:fs'), zlib = require('node:zlib');
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const e = JSON.parse(zlib.gunzipSync(fs.readFileSync(process.argv[2])));
const jeu = ouvrir({ testVm: true, partieJoueur: true, seed: 7 }), run = s => jeu.bridge.vm.run(s);
jeu.call('new_career', { mode: 'world-champ', club: 0, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] });
jeu.bridge.vm.reprendre(e);
const dire = (t, v) => console.log(t, String(JSON.stringify(v)).slice(0, 900));
const lire = x => JSON.parse(run('JSON.stringify(' + x + ')'));
let r = jeu.brut('snapshot'); let m = r.model;
const voir = t => dire(t, { date: run('CDWorldCareer.calendarToday(S)'), valide: m?.selection?.valid, erreurs: m?.selection?.errors, feuille: run('feuilleMode()'), effectif: run('S.clubs[S.club].players.length'), aptes: run('S.clubs[S.club].players.filter(p=>!p.injury&&!(p.suspension>0)).length'), places: run('professionalPlaces()'), erreursFeuille: lire('sheetErrors()'), vides: lire('vacantMatchSlots(S.lineup,S.reserves)'), couverture: m?.selection?.coverage ?? m?.meta?.coverage ?? null });
const essai = (c, p) => { const x = jeu.brut(c, p); dire('ESSAI ' + c, x.ok ? { ok: true, coverage: x.model.meta.coverage, ready: x.model.meta.calendarCadence?.matchReady } : { erreur: String(x.error).slice(0, 300) }); if (x.ok) m = x.model; return x.ok; };
voir('AVANT'); essai('auto_lineup', {}); voir('APRES AUTO'); essai('promote_cover', { confirmed: true }); essai('train', {}); essai('auto_lineup', {}); voir('APRES SEANCE');
if (!essai('begin_match', {})) { essai('promote_cover', { confirmed: true }); essai('advance_day', { fromDate: run('CDWorldCareer.calendarToday(S)') }); essai('advance_until_event', { fromDate: run('CDWorldCareer.calendarToday(S)') }); }
voir('FIN');
dire('COMMANDES FORFAIT', Object.keys(m?.meta || {}));
jeu.fermer();
