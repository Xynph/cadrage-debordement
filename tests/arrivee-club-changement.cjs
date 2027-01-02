'use strict';
// Arrivée dans un club (native/engine/courrier-arrivee.cjs) : changement de club.
//   1. Renvoi puis nouveau poste en cours de saison, dans une carrière commencée AVANT la règle : rien avant, calendrier court ensuite.
//   2. Nouveau club pendant l'été, puis retour dans un club déjà dirigé : calendrier long, promesse précédente effacée.
//   3. Les autres courriers de ces jours-là sont les mêmes avec et sans la règle.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const D = require('../native/engine/courrier-arrivee.json');

const PREMIER = ['arrivee_club', 'arrivee_predecesseur'];
const OPTIONS = { testVm: true, renvoiManager: true, jugementSaison: true, presseArrivee: true, courrierSansLimite: true };
const ecart = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000), plus = (iso, n) => new Date(Date.parse(iso) + n * 86400000).toISOString().slice(0, 10);
const vm = (jeu, code) => jeu.bridge.vm.run(code), lire = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')') ?? 'null');
const lettres = jeu => lire(jeu, "nativeSystems.domain('clubMail').project().mails").filter(m => m.type.startsWith('arrivee_'));
const autres = jeu => lire(jeu, 'S.clubMail.mails').filter(m => !m.type.startsWith('arrivee_'));
const matchs = jeu => lire(jeu, 'S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>f.date)');
const jourVu = jeu => vm(jeu, 'CDPreseason.pending(S)?.today||CDWorldCareer.calendarToday(S)');
function jours(jeu, n) {
  for (let i = 0; i < n; i++) {
    const m = jeu.regler(jeu.call('snapshot'));
    if (m.meta.calendarCadence?.matchReady && m.next) M.jouerLeMatch(jeu, m);
    else if (m.live) jeu.call('finish_round');
    else jeu.call('advance_day', { fromDate: m.meta.calendarToday });
  }
}
function controler(jeu, arrivee, mode) {
  const L = lettres(jeu), fixtures = matchs(jeu), parJour = {};
  for (const x of L) {
    (parJour[x.date] ??= []).push(x.type);
    if (!PREMIER.includes(x.type)) assert.equal([x.date, plus(x.date, 1)].some(d => fixtures.includes(d)), false, x.type + ' près d’un match, le ' + x.date);
    const c = D.calendrierVoix.find(y => y.type === x.type); if (c) assert.ok(c[mode] !== null && ecart(arrivee, x.date) >= c[mode], x.type + ' le ' + x.date);
  }
  for (const [d, l] of Object.entries(parJour)) assert.ok(l.length <= 2, d + ' : ' + l);
  return L;
}
// Renvoi de bout en bout (trois réunions du conseil), puis le premier poste proposé est pris.
function renvoyerPuisReprendre(jeu) {
  const reunir = trust => vm(jeu, `(()=>{const j=S.worldMode.day,p=nativeRenvoiReglages.delais.protection;S.worldMode.day=0;nativeRenvoiReglages.delais.protection=0;S.trust=${trust};S.renvoi.semaine=null;
    if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});
    nativeSystems.domain('renvoiManager').observe();S.worldMode.day=j;for(const x of S.clubMail.mails)x.date=CDWorldCareer.calendarToday(S);nativeRenvoiReglages.delais.protection=p;})()`);
  reunir(29); reunir(29); reunir(5);
  vm(jeu, 'nativeRenvoiReglages.postes.chance=100');
  let id; for (let i = 0; i < 9 && !(id = vm(jeu, "S.clubMail.mails.find(x=>x.type==='renvoi_poste'&&x.status==='nouveau')?.id")); i++) jours(jeu, 1);
  jeu.call('club_mail_reply', { id, choice: 'prendre_poste' });
}

test('Après un renvoi : rien avant le nouveau poste, puis le calendrier court ; autres courriers inchangés', { timeout: 900000 }, () => {
  const debut = M.ouvrir({ ...OPTIONS, arriveeClub: false }); let texte;
  try { debut.regler(debut.call('new_career', { mode: 'world-champ', club: 29, start: 'veille', detailedLeagues: [] })); texte = debut.call('export').meta.exportText; } finally { debut.fermer(); }
  const jouer = arriveeClub => {
    const jeu = M.ouvrir({ ...OPTIONS, arriveeClub });
    try {
      jeu.regler(jeu.call('import', { text: texte }));
      const avant = lettres(jeu).length, ancien = vm(jeu, 'S.club'); renvoyerPuisReprendre(jeu);
      let attente = 0; while (vm(jeu, 'S.club') === ancien && attente++ < 9) jours(jeu, 1);
      assert.notEqual(vm(jeu, 'S.club'), ancien, 'nouveau club');
      const arrivee = jourVu(jeu); jours(jeu, 12);
      const L = arriveeClub ? controler(jeu, arrivee, 'court') : lettres(jeu);
      const S = lire(jeu, 'S'); delete S.arriveeClub; delete S.clubMail;
      return { avant, L, arrivee, etat: lire(jeu, 'S.arriveeClub??null'), autres: autres(jeu), S: JSON.stringify(S), graine: jeu.bridge.vm.seed() };
    } finally { jeu.fermer(); }
  };
  const a = jouer(true), b = jouer(false);
  assert.equal(a.avant, 0); assert.equal(b.L.length, 0); assert.equal(b.etat, null);
  assert.equal(a.etat.mode, 'courte'); assert.equal(a.etat.jour, a.arrivee); assert.equal(a.etat.retour, false);
  assert.deepEqual(a.L.map(x => x.type).sort(), D.calendrierVoix.filter(c => c.court !== null).map(c => c.type).sort());
  assert.deepEqual(a.autres, b.autres, 'aucun autre courrier retiré, changé ni décalé');
  assert.equal(a.graine, b.graine); assert.equal(a.S === b.S, true, 'même carrière');
});

test('Nouveau club l’été, puis retour dans un ancien club : calendrier long, promesse effacée', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ ...OPTIONS, arriveeClub: true });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 18, start: 'veille', detailedLeagues: [] }));
    preparerFin(jeu, { derniereSemaine: true, dernierClub: 18 });
    vm(jeu, 'delete S.national'); jeu.regler(jeu.call('import', { text: jeu.call('export').meta.exportText }));
    vm(jeu, 'S.trust=50;0');
    let m; for (let i = 0; i < 9 && vm(jeu, 'S.phase') !== 'ended'; i++) m = jeu.regler(jeu.call('advance_day', { fromDate: vm(jeu, 'CDWorldCareer.calendarToday(S)') }));
    const cible = m.clubLife.managerCareer.opportunities.find(o => o.accepted), ancien = vm(jeu, 'S.club');
    m = jeu.call('manager_career_apply', { context: m.clubLife.managerCareer.context, clubId: cible.clubId });
    jeu.call('manager_career_accept', { context: m.clubLife.managerCareer.context, offerId: 'job-1-' + cible.clubId, confirmed: true });
    vm(jeu, "S.arriveeClub.promesse={mail:'mail-900000001',jour:'2026-08-31',options:['garder'],choix:null,fin:null};0");
    for (let i = 0; i < 80 && vm(jeu, 'S.season') === 1; i++) { const s = jeu.call('snapshot'); if (s.meta.canAdvanceSeason) jeu.call('next_season', { confirmed: true }); else jeu.call('advance_day', { fromDate: s.meta.calendarToday }); }
    assert.equal(vm(jeu, 'S.club'), cible.clubId);
    const e = lire(jeu, 'S.arriveeClub'), arrivee = jourVu(jeu);
    assert.equal(e.club, cible.clubId); assert.equal(e.jour, arrivee); assert.equal(e.mode, 'longue'); assert.equal(e.promesse, null, 'promesse de l’ancien club effacée');
    assert.ok(e.clubs[ancien].places > 0, 'club quitté gardé en mémoire');
    jours(jeu, 11);
    const nouvelles = lettres(jeu).filter(x => x.date >= arrivee), types = nouvelles.map(x => x.type);
    const envoyes = lire(jeu, 'S.arriveeClub.envoyes'), dernier = jourVu(jeu);
    for (const c of D.calendrierVoix) if (ecart(arrivee, dernier) >= c.long + 3) assert.ok(types.includes(c.type) || envoyes[c.type] === '', c.type);
    assert.equal(nouvelles.find(x => x.type === 'arrivee_saison')?.arrivee.passee?.clubs > 0, true, 'saison passée lue dans la carrière');
    const parJour = {}; for (const x of nouvelles) (parJour[x.date] ??= []).push(x.type);
    for (const [d, l] of Object.entries(parJour)) assert.ok(l.length <= 2 && (l.every(t => PREMIER.includes(t)) || ![d, plus(d, 1)].some(j => matchs(jeu).includes(j))), d + ' : ' + l);
    // Retour : un club déjà dirigé, ses installations ont changé depuis.
    const r = lire(jeu, `(()=>{const g=JSON.stringify(S),A=nativeSystems.domain('arriveeClub');try{S.managerMobility.history.unshift({fromClub:S.club,toClub:${ancien}});A.arriver(S);
      S.arriveeClub.clubs[S.club]={saison:1,places:1000,installations:1};S.arriveeClub.jour='2000-01-01';S.arriveeClub.mode='longue';S.clubMail.mails=[];
      S.worldMode.fixtures=S.worldMode.fixtures.filter(f=>f.homeId!==S.club&&f.awayId!==S.club||f.date>'2028-01-01');if(S.reprise)S.reprise.amicaux=null;
      for(let i=0;i<8;i++){S.arriveeClub.vu=null;A.observe('advance_day');}return {mails:S.clubMail.mails,etat:S.arriveeClub,jour:CDPreseason.pending(S)?.today||CDWorldCareer.calendarToday(S),phase:S.phase,live:!!S.live&&!S.live.finished};}finally{S=JSON.parse(g);}})()`);
    assert.equal(r.etat.retour, true);
    const f = t => r.mails.find(x => x.type === t)?.arrivee;
    assert.ok(f('arrivee_club'), JSON.stringify({ ...r, mails: r.mails.length }));
    assert.equal(f('arrivee_club').situation, 'retour'); assert.match(f('arrivee_visite').changement, /1 000 à ton départ/);
  } finally { jeu.fermer(); }
});
