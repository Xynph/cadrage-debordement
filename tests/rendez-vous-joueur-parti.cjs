'use strict';
// Rendez-vous médical d'un joueur qui quitte le club pendant la même commande (22/12/2026).
// Le point médical est créé (club-meetings.cjs, observe) avant les départs du jour (1er juillet, fin de prêt, joker médical,
// clause) : un joueur guéri ou blessé dans la commande de son départ laissait un rendez-vous sans joueur, et la carrière la
// refusait à chaque essai (« joueur absent ou suivi médical indisponible », graine 4242, club 90).
//  - à la semaine, la clôture de la dernière semaine passe le 1er juillet d'un coup ;
//  - au jour le jour (le jeu), le 1er juillet a sa propre journée : il faut une fin de prêt le lundi où une semaine sans match se
//    clôt et guérit l'emprunté (prêt de quatre ou huit semaines conclu un lundi).
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const J = require('./helpers/mouvements-juillet.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const CLUB = 7, REFUS = /joueur absent ou suivi médical indisponible|joueur médical absent/u;

// Un jeune emprunté jusqu'à la fin de saison (il repart le 1er juillet), blessé pour une semaine quand s'ouvre une semaine sans
// match de juin (`fin` : saison menée jusque-là) ; son point médical est ouvert et réglé normalement.
function emprunteBlesse(jeu, fin) {
  const L = J.lire(jeu);
  creer(jeu, CLUB);
  const vivier = L(`S.clubs.filter(c=>c.id!==S.club&&['elite','accession'].includes(CDWorldCareer.leagueId(S,c.id)))
    .flatMap(c=>c.players.filter(p=>!(p.injury>0)&&p.age>=18&&p.age<=23&&p.contractEnd>=S.season).map(p=>({id:p.id,rating:p.rating})))
    .sort((a,b)=>a.rating-b.rating||(a.id<b.id?-1:1))`);
  const id = vivier.slice(0, 60).find(x => { const r = jeu.brut('pret_entrant_demander', { playerId: x.id, part: 100, duree: 'saison' }); return r.ok && r.model.meta.pretEntrant.accepte; })?.id;
  assert.ok(id, 'aucun prêt accepté');
  preparerFin(jeu, fin);
  jeu.bridge.vm.run(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)}).injury=1`);
  jeu.regler(jeu.call('auto_lineup'));
  assert.equal(L('S.clubMeetings.receipts').some(e => e.playerId === id), true, 'point médical de la blessure réglé');
  return id;
}
const present = (jeu, id) => J.lire(jeu)(`S.clubs[S.club].players.some(p=>p.id===${JSON.stringify(id)})`);
function seulementParti(jeu, id) {
  const L = J.lire(jeu), m = L('S.clubMeetings');
  assert.equal(present(jeu, id), false, 'rentré chez son club');
  assert.equal([m.current, ...m.queue].some(e => e?.playerId === id), false, 'plus de rendez-vous pour un joueur parti');
  assert.equal(m.seen.some(k => k.includes(id + ':reprise:')), true, 'cas bien joué : sa reprise a été relevée le jour du départ');
}

test('Clôture de la dernière semaine : l’emprunté guéri qui repart ne bloque pas la saison', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  try {
    const id = emprunteBlesse(jeu, { derniereSemaine: true });
    J.semaine(jeu);
    assert.equal(J.lire(jeu)('S.phase'), 'ended', 'saison close');
    seulementParti(jeu, id);
    jeu.call('save');
  } finally { jeu.fermer(); }
});

test('Au jour le jour : une carrière déjà bloquée ce jour-là repart, journal en attente compris', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rdv-parti-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const dossier = nom => path.join(racine, nom), journal = nom => fs.readFileSync(path.join(dossier(nom), 'PrototypeGodot', FILE), 'utf8').split('\n').filter(Boolean).slice(1).map(l => JSON.parse(l));
  const diagnostic = nom => { const d = path.join(dossier(nom), 'PrototypeGodot'); return JSON.parse(fs.readFileSync(path.join(d, fs.readdirSync(d).filter(f => f.startsWith('diagnostic-blocage-')).sort().at(-1)), 'utf8')).message; };
  // Copie du disque, comme après une coupure brutale (verrou du processus disparu retiré).
  const copier = (de, vers) => { fs.cpSync(dossier(de), dossier(vers), { recursive: true }); fs.rmSync(path.join(dossier(vers), 'PrototypeGodot', 'profil.lock'), { force: true }); };
  // Comme le jeu : calendrier au jour le jour, journal d'actions, écriture après la réponse.
  const options = { testVm: true, mandatoryPress: false, internationalCareer: false, journal: true, savePolicy: 'mois', deferredCommits: true };
  const jour = jeu => J.lire(jeu)('CDWorldCareer.calendarToday(S)'), avancer = jeu => jeu.brut('advance_day', { fromDate: jour(jeu) });
  let id, dernier, jeu = ouvrir({ ...options, dataDir: dossier('partie') });
  try {
    id = emprunteBlesse(jeu, { jusqua: 44 });
    assert.equal(jour(jeu), '2027-06-21');
    jeu.bridge.vm.run("S.pretsEntrants.prets[0].fin='2027-06-28'"); // lundi, comme un prêt de quatre semaines conclu un lundi
    for (let i = 0; i < 8 && J.lire(jeu)('S.worldMode.day') < 6; i++) { const r = avancer(jeu); assert.equal(r.ok, true, r.error); jeu.regler(r.model); }
    dernier = jour(jeu);
    jeu.call('save');
    // Moteur d'avant : le rendez-vous d'un joueur parti n'expirait pas. La journée est refusée à chaque essai.
    jeu.bridge.vm.run("nativeSystems.domain('clubMeetings').expirer=()=>{}");
    const reponse = avancer(jeu);
    assert.equal(reponse.ok, true, reponse.error);
    assert.equal(journal('partie').at(-1).c, 'advance_day', 'journée notée avant sa validation');
    copier('partie', 'coupure');
    for (let i = 0; i < 2; i++) {
      const refus = jeu.brut('snapshot');
      assert.equal(refus.ok, false, 'journée refusée');
      // Faute sans hasard : aucun autre tirage n'est accepté, le joueur le lit ; la raison technique est au fichier de diagnostic.
      assert.match(refus.error, /bloque encore après 3 autres essais/); assert.match(diagnostic('partie'), REFUS);
      assert.equal(jour(jeu), dernier, 'toujours au même jour');
      if (!i) assert.equal(avancer(jeu).ok, true);
    }
    jeu.call('save');
    copier('partie', 'bloquee');
  } finally { jeu.bridge.close(); }

  for (const [nom, enAttente] of [['bloquee', false], ['coupure', true]]) {
    jeu = ouvrir({ ...options, dataDir: dossier(nom) });
    try {
      const model = jeu.call('snapshot'), notice = model.meta.autosave.notice;
      assert.equal(notice?.alert ?? false, false, nom + ' : ' + notice?.text);
      if (enAttente) assert.equal(notice.replayed, notice.total, 'journée en attente rejouée');
      else {
        assert.equal(jour(jeu), dernier, 'reprise au jour du blocage');
        assert.equal(present(jeu, id), true);
        const r = avancer(jeu); assert.equal(r.ok, true, r.error);
      }
      jeu.call('save');
      seulementParti(jeu, id);
      jeu.regler(jeu.call('snapshot'));
      const suite = avancer(jeu); assert.equal(suite.ok, true, nom + ' : ' + suite.error);
      assert.equal(jour(jeu), '2027-06-29', nom + ' : la carrière continue');
    } finally { jeu.bridge.close(); }
  }
});
