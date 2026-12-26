'use strict';
// Gênes d'une saison jouée (25/12/2026, marque de journal `genesSaison`), carrière Monde en calendrier journalier :
//  - le week-end du match, le classement compte les rencontres déjà jouées, notre match confié au staff compris, et reste le même
//    une fois la journée close le lundi ; le courrier lit le même ;
//  - un international absent parce qu'il était en sélection ne réclame pas de temps de jeu ; un joueur resté sur le banc, si ;
//  - un retour de tournée n'est annoncé que par un courrier, et le courrier du staff recruté nomme la personne ;
//  - une ligne de journal d'avant (drapeau `nativeAnciennesGenes`) garde l'ancien comportement.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const jeu = M.ouvrir({ testVm: true, rapide: true, seed: 7 });
after(() => jeu.fermer());
const vm = code => jeu.bridge.vm.run(code), json = code => JSON.parse(vm(`JSON.stringify(${code})`));
let model = M.jusquAuMatch(jeu, M.creer(jeu, 0));
const ligue = json('CDWorldCareer.leagueId(S)');
const table = f => json(`CDWorldCareer.${f}(S,${JSON.stringify(ligue)}).map(r=>[r.clubId,r.played,r.points])`);

test('temps de jeu : les matchs manqués en sélection ne comptent pas', { timeout: 120000 }, () => {
  // Cinq matchs du club joués (résultats écrits à la main sur une copie), un très bon joueur sans une minute.
  const essai = (convoque, ancien) => json(`(() => {
    const s = nativeJsonCopy(S), p = s.clubs[s.club].players.filter(x => x.age >= 22 && !x.injury && !(s.lineup || []).includes(x.id) && !(s.reserves || []).includes(x.id)).sort((a, b) => b.rating - a.rating)[0];
    const matchs = s.worldMode.fixtures.filter(f => f.homeId === s.club || f.awayId === s.club).sort((a, b) => a.date < b.date ? -1 : 1).slice(0, 5);
    for (const f of matchs) s.history.push({ pair: [f.homeId, f.awayId], score: [20, 10], tries: [2, 1], stats: [{}, {}], fixtureId: f.id, competitionId: f.competitionId, season: s.season, round: f.week, week: f.week, date: f.date, phase: f.phase });
    s.round = 6;
    for (const x of s.clubs[s.club].players) { x.dev.appearances = x.id === p.id ? 0 : 5; if (x.id === p.id) { x.rating = 99; x.dev.minutes = 0; delete x.satisfaction?.promise; delete x.rolePromis; } }
    if (${convoque}) s.national.career.callups.push({ nation: 'FRA', competitionId: 'essai', from: new Date(Date.parse(matchs[0].date) - 3 * 86400000).toISOString().slice(0, 10), through: matchs[4].date, playerIds: [p.id] });
    globalThis.nativeAnciennesGenes = ${ancien};
    try {
      const api = nativeSystems.domain('clubMail'), vus = [];
      let d = matchs[4].date;
      for (let i = 0; i < 6; i++) { d = new Date(Date.parse(d) + 86400000).toISOString().slice(0, 10); api.recevoir(s, d); }
      for (const m of s.clubMail.mails) if (m.type === 'temps_de_jeu') vus.push(m.player ?? m.joueur ?? null);
      return { id: p.id, vus, manques: CDWorldCareer.matchsEnSelection(s, p.id, s.history) };
    } finally { delete globalThis.nativeAnciennesGenes; }
  })()`);
  const banc = essai(false, false), parti = essai(true, false), avant = essai(true, true);
  assert.equal(banc.manques, 0);
  assert.ok(banc.vus.includes(banc.id), 'resté sur le banc, il écrit : ' + JSON.stringify(banc));
  assert.equal(parti.manques, 5, 'cinq matchs du club manqués en sélection');
  assert.ok(!parti.vus.includes(parti.id), 'en sélection, il n’écrit pas : ' + JSON.stringify(parti));
  assert.ok(avant.vus.includes(avant.id), 'ligne d’avant la marque : ancien comportement');
});

test('classement du week-end : la journée compte dès le résultat validé, match confié au staff compris', { timeout: 300000 }, () => {
  model = jeu.regler(model);
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  assert.ok(table('rowsDuJour').every(r => r[1] === 0), 'avant le match : personne n’a joué');
  model = skipMatchTalk(jeu.call('begin_match', { delegated: true }), jeu.call);
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  assert.deepEqual(table('rowsDuJour'), table('rows'), 'résultat pas encore validé : rien d’annoncé');
  if (vm('S.worldMode.resultConfirmed') !== true) model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
  assert.equal(vm('S.worldMode.resultConfirmed'), true);
  const nous = vm('S.club'), soir = table('rowsDuJour');
  assert.ok(table('rows').every(r => r[1] === 0), 'l’historique attend la clôture du lundi');
  assert.equal(soir.find(r => r[0] === nous)[1], 1, 'notre match compte le soir même');
  // Les écrans listent ces résultats à côté du classement : le nôtre y est, une fois, et l'historique n'en a aucun.
  const listes = jeu.call('snapshot').resultatsDuJour;
  assert.equal(listes.filter(r => r.pair.includes(nous) && r.competitionId === ligue && Array.isArray(r.score)).length, 1, 'notre résultat du soir est listé');
  const jour = vm('CDWorldCareer.calendarToday(S)');
  const joues = json(`CDWorldCareer.fixtures(S).filter(f=>f.competitionId===${JSON.stringify(ligue)}&&f.date<=${JSON.stringify(jour)}).flatMap(f=>[f.homeId,f.awayId])`);
  for (const [club, n] of soir) assert.equal(n, joues.includes(club) ? 1 : 0, 'club ' + club + ' : seulement les rencontres déjà jouées');
  // Jusqu'au lundi : tout le monde a joué dès dimanche, et la clôture ne change plus rien.
  let veille = soir;
  for (let i = 0; i < 4 && vm('S.worldMode.resultConfirmed') === true; i++) {
    veille = table('rowsDuJour');
    model = jeu.regler(model);
    model = jeu.call('advance_day', { fromDate: vm('CDWorldCareer.calendarToday(S)') });
  }
  assert.notEqual(vm('S.worldMode.resultConfirmed'), true, 'journée close');
  assert.ok(veille.every(r => r[1] === 1), 'dimanche : les quatorze clubs ont joué');
  assert.deepEqual(table('rows'), veille, 'lundi : le même classement');
  assert.equal(jeu.call('snapshot').resultatsDuJour, undefined, 'lundi : tout est dans l’historique');
  vm('validateCareer(S)');
});

test('été : un retour de tournée n’est annoncé qu’une fois, le courrier du staff nomme la personne', { timeout: 300000 }, () => {
  const ete = M.ouvrir({ testVm: true, rapide: true, seed: 7 });
  try {
    const run = code => ete.bridge.vm.run(code);
    let m = ete.regler(ete.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs' }));
    // Un joueur du club ajouté à une sélection dont la fenêtre se ferme le dimanche 23 août : il est de retour le lundi 24.
    const nom = run(`(() => { const c = S.national.career.callups, p = S.clubs[S.club].players.find(x => x.age >= 22 && x.age <= 30 && !x.injury && !c.some(k => k.playerIds.includes(x.id)));
      c.push({ ...nativeJsonCopy(c[0]), from: '2026-07-13', through: '2026-08-23', playerIds: [p.id] }); return p.name; })()`);
    for (let i = 0; i < 60 && m.meta.calendarToday < '2026-08-25'; i++) { m = ete.regler(m); m = ete.call('advance_day', { fromDate: m.meta.calendarToday }); }
    const news = JSON.parse(run('JSON.stringify(S.news)')), courriers = JSON.parse(run('JSON.stringify(S.national.mail)'));
    const annonces = news.filter(n => /^Retour de tournée/.test(n) && n.includes(nom));
    assert.equal(annonces.length, 1, 'retour de tournée annoncé : ' + JSON.stringify(news));
    assert.match(annonces[0], /Le staff le remet en route/, 'un seul joueur : singulier');
    assert.ok(!courriers.some(c => c.kind === 'international_return' && c.body.includes(nom)), 'pas de second courrier : ' + JSON.stringify(courriers.map(c => c.title)));
    const staff = JSON.parse(run("JSON.stringify(S.manager.inbox.filter(x => /^Staff : /.test(x.title)))"));
    assert.ok(staff.length, 'un courrier du staff cet été');
    for (const c of staff) { assert.notEqual(c.body, c.title); assert.match(c.body, /\(.+\)/, 'nom et poste : ' + JSON.stringify(c)); }
  } finally { ete.fermer(); }
});
