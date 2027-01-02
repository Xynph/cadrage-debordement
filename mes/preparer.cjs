'use strict';
// node mes/preparer.cjs <dossier> [graine] [club] : etats s1-milieu, s1-fin, s3-milieu, s3-fin (brotli en morceaux de 900 Ko)
const vm = require('node:vm'), ric = vm.runInContext;
vm.runInContext = (c, x, o) => ric(c, x, { ...o, timeout: Math.max(o?.timeout ?? 0, 600000) });
const fs = require('node:fs'), path = require('node:path'), zlib = require('node:zlib');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const [dossier, graine = 7, club = 29] = process.argv.slice(2);
fs.mkdirSync(dossier, { recursive: true });
const jeu = ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: Number(graine) });
const run = s => jeu.bridge.vm.run(s), t0 = Date.now();
let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: Number(club), feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
const presse = m => { const p = m?.clubLife?.press, c = p?.conference; if (!c?.available || !c.questions?.length) return m; const r = jeu.brut('press_conference', { context: p.context, answers: c.questions.map(q => ({ questionId: q.id, answerId: (q.answers.find(a => a.tone === 'cautious') || q.answers[0]).id })), ...(typeof c.invitationId === 'string' ? { invitationId: c.invitationId } : {}) }); return r.ok ? jeu.regler(r.model) : m; };
const garder = nom => { const b = zlib.brotliCompressSync(JSON.stringify(jeu.bridge.vm.etat()), { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9, [zlib.constants.BROTLI_PARAM_LGWIN]: 24 } });
  for (let i = 0; i * 900000 < b.length; i++) fs.writeFileSync(path.join(dossier, nom + '.br.' + String(i).padStart(2, '0')), b.subarray(i * 900000, (i + 1) * 900000));
  console.log(nom, run('S.season'), run('S.phase'), run('CDWorldCareer.calendarToday(S)'), b.length, Math.round((Date.now() - t0) / 1000) + ' s'); };
if (fs.existsSync('etats/s1-fin.br.00')) { const b = Buffer.concat(fs.readdirSync('etats').filter(f => f.startsWith('s1-fin.br')).sort().map(f => fs.readFileSync('etats/' + f))); jeu.bridge.vm.reprendre(JSON.parse(zlib.brotliDecompressSync(b))); model = jeu.call('snapshot'); }
for (let saison = 1; saison <= 3; saison++) {
  let matchs = 0, tours = 0;
  while (run('S.phase') !== 'ended' && tours++ < 800) {
    model = jeu.regler(model); if (model.clubLife?.press?.mandatoryMail) model = presse(model);
    if (run('S.phase') === 'ended') break;
    if (run('S.national?.role?.club===false')) throw Error('renvoi');
    const d = model.meta.calendarCadence;
    if (model.next && d?.matchReady && model.next.competitionId !== 'amical') { model = jouerLeMatch(jeu, model); matchs++; if (matchs === 10 && saison !== 2) garder('s' + saison + '-milieu'); continue; }
    const r = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
    if (r.ok) { model = r.model; continue; }
    console.log('refus', model.meta.calendarToday, r.error, run("(()=>{const t=S.clubMail;let e='';try{validateCareer(S)}catch(x){e=x.stack}return JSON.stringify([e.slice(0,900),t&&{v:t.version,seq:t.seq,last:t.last,n:t.mails.length,suites:t.suites.length,types:t.suites.reduce((o,x)=>(o[x.type]=(o[x.type]||0)+1,o),{}),sans:S.courrierSansLimite}])})()")); process.exit(2); model = jeu.regler(jeu.call('snapshot'));
  }
  if (saison === 3) garder('s' + saison + '-fin');
  console.log('saison', saison, 'matchs', matchs, 'tours', tours);
  if (saison < 3) model = presse(model);
  for (let n = 0; saison < 3 && n < 120; n++) { const r = jeu.brut('next_season', { confirmed: true }); if (r.ok) { model = jeu.regler(r.model); break; } if (run('S.phase') !== 'ended') throw Error(r.error); const j = jeu.brut('advance_day', { fromDate: run("S.national?.career?.date||CDWorldCareer.calendarToday(S)") }); if (!j.ok) throw Error(r.error + ' / ' + j.error); model = presse(jeu.regler(j.model)); }
}
jeu.fermer();
