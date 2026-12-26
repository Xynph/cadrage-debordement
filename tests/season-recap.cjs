'use strict';
// Récap de la saison passée (model.seasonRecap, native/engine/season-recap.cjs) et compteur des blessures de la saison
// (S.blessuresSaison, native/engine/blessures-saison.cjs) sur de vraies saisons Monde jouées jusqu'à l'arrêt :
// une saison réussie (club 40, titre en URC, graine 4242) et une saison ratée (club 13, relégué du Top 14).
// Contrôles : absent avant l'arrêt, cohérence des chiffres, barème recalculé ici, verdict, citations, déterminisme,
// S intact après le calcul, sauvegarde exportée puis importée (même récap, même compteur), ancienne sauvegarde sans
// compteur acceptée (compteur à zéro), blessure comptée, compteur remis à zéro à la saison suivante.
// Les deux saisons tournent en parallèle (un processus par club, vitesse maximale : cadence hebdomadaire, simulation).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { spawn } = require('node:child_process');
const M = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');
const { verifierTrophees } = require('./helpers/recap-trophees.cjs');

const GRAINE = 4242;
const CLUBS = [{ club: 40, attendu: 'reussie' }, { club: 13, attendu: 'ratee' }];
const GRADES = ['A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D'];
const MENTION = { 'A+': 'Exceptionnel', A: 'Excellent', 'A-': 'Très bien', 'B+': 'Bien', B: 'Assez bien', 'B-': 'Correct', 'C+': 'Passable', C: 'Moyen', 'C-': 'Fragile', D: 'Insuffisant' };
const borne = i => Math.max(0, Math.min(9, i));

// Barème du contrat (temp/recap-saison-contrat.md), réécrit indépendamment du moteur.
function bareme(r) {
  const n = r.standings.length, rang = r.verdict.regularRank, v = r.verdict.code;
  const res = v === 'champion' ? (rang === 1 ? 0 : 1) : v === 'finalist' || v === 'promoted' ? 2 : v === 'semi' ? 3
    : v === 'quarter' || v === 'playoff' ? 4 : v === 'relegated' ? 9 : rang <= n / 3 ? 5 : rang <= 2 * n / 3 ? 6 : 7;
  const k = r.xv ? r.xv.mine : 0;
  let jou = k >= 4 ? 1 : k === 3 ? 2 : k === 2 ? 3 : k === 1 ? 4 : 7;
  if (!r.players.seasonPlayer || !(r.players.seasonPlayer.moyenne >= 7)) jou++;
  const l = r.youth.launched;
  let rel = l.length >= 3 ? 1 : l.length === 2 ? 3 : l.length === 1 ? 4 : 7;
  if (l.some(p => p.ratingStart != null && p.rating != null && p.rating < p.ratingStart)) rel++;
  if (r.injuries.count >= 35) rel += 2; else if (r.injuries.count >= 28) rel++;
  const f = r.finances, fin = f.targetMet ? (f.result < 0 ? 2 : 1) : (f.result > 0 ? 4 : 7);
  const h = r.fans.mood;
  let sup = h == null ? 8 : h >= 70 ? 1 : h >= 55 ? 3 : h >= 40 ? 5 : 8;
  if (r.fans.moraleStart != null && r.fans.moraleEnd != null && r.fans.moraleEnd < r.fans.moraleStart) sup++;
  if (f.attendance.fill != null && f.attendance.fill < 0.8) sup++;
  const b = r.board, ratio = b.total ? b.met / b.total : null;
  let con = ratio === null ? 4 : ratio === 1 ? 1 : ratio >= 0.75 ? 4 : ratio >= 0.5 ? 6 : ratio >= 0.25 ? 8 : 9;
  if (b.trustStart != null && b.trustEnd != null) { const d = b.trustEnd - b.trustStart; if (d >= 10) con--; else if (d <= -20) con += 2; else if (d <= -10) con++; }
  const g = { res, jou: borne(jou), rel: borne(rel), fin, sup: borne(sup), con: borne(con) };
  g.gen = borne(Math.round((2 * g.res + g.jou + g.rel + g.fin + g.sup + g.con) / 7));
  return Object.fromEntries(Object.entries(g).map(([key, i]) => [key, GRADES[i]]));
}

function coherence(r, model, club, attendu) {
  const league = model.leagues.find(l => l.id === model.meta.leagueId);
  assert.equal(r.season, model.meta.season);
  assert.equal(r.club.id, club);
  assert.equal(r.league.id, league.id);
  const rec = r.record;
  assert.equal(rec.won + rec.drawn + rec.lost, rec.played, 'V+N+D = joués');
  assert.equal(rec.diff, rec.pf - rec.pa, 'diff = pf - pa');
  const row = league.rows.find(x => x.id === club);
  assert.equal(rec.points, row.points, 'points du classement');
  assert.equal(rec.played, row.played);
  assert.equal(r.rounds.length, rec.played, 'une ligne par journée jouée');
  const compte = res => r.rounds.filter(x => x.result === res).length;
  assert.deepEqual([compte('V'), compte('N'), compte('D')], [rec.won, rec.drawn, rec.lost], 'journées = bilan');
  assert.equal(r.rounds.reduce((n, x) => n + x.score[0], 0), rec.pf, 'points marqués');
  assert.equal(r.rounds.reduce((n, x) => n + x.score[1], 0), rec.pa, 'points encaissés');
  for (const x of r.rounds) assert.equal(x.result, x.score[0] > x.score[1] ? 'V' : x.score[0] < x.score[1] ? 'D' : 'N');
  const rang = league.rows.findIndex(x => x.id === club) + 1;
  assert.equal(r.verdict.regularRank, rang, 'rang final de la saison régulière');
  assert.equal(r.rounds.at(-1).rank, rang, 'rang de la dernière journée = rang final');
  assert.ok(r.rounds.every(x => x.rank >= 1 && x.rank <= league.rows.length));
  assert.equal(r.rankBest.rank, Math.min(...r.rounds.map(x => x.rank)));
  assert.equal(r.rankWorst.rank, Math.max(...r.rounds.map(x => x.rank)));
  assert.equal(rec.home.won + rec.away.won, rec.won); assert.equal(rec.home.lost + rec.away.lost, rec.lost);
  assert.equal(r.standings.length, league.rows.length);
  assert.equal(r.standings.filter(s => s.mine).length, 1);
  assert.equal(r.standings.find(s => s.mine).points, rec.points);
  if (r.winStreak) assert.equal(r.winStreak.to - r.winStreak.from + 1 >= r.winStreak.n, true);
  // XV de la saison et joueurs.
  assert.ok(r.xv, 'XV de la saison publié');
  assert.equal(r.xv.players.length, 15);
  assert.equal(r.xv.mine, r.xv.players.filter(p => p.mine).length, 'xv.mine = joueurs du club');
  assert.ok(r.xv.players.every(p => p.club && Number.isInteger(p.numero) && p.poste));
  if (r.players.seasonPlayer) assert.ok(r.players.seasonPlayer.matchs >= 10);
  assert.ok(r.players.list.length <= 12);
  for (let i = 1; i < r.players.list.length; i++) assert.ok(r.players.list[i - 1].matchs >= r.players.list[i].matchs, 'tri par matchs');
  assert.ok(r.youth.launched.every(p => p.age <= 21 && p.matchs >= 1));
  assert.equal('injuredNow' in r.youth, false, 'plus d’infirmerie du moment dans le récap');
  assert.ok(r.youth.progressions.length <= 8);
  // Blessures de la saison.
  assert.equal(r.injuries.count > 0, true, 'blessures survenues dans une saison complète');
  assert.ok(r.injuries.weeks >= r.injuries.count);
  assert.ok(r.injuries.longest && r.injuries.longest.weeks >= 1);
  assert.ok(r.injuries.mostHit.length >= 1 && r.injuries.mostHit.length <= 3);
  // Finances.
  assert.equal(r.finances.result, r.finances.cashEnd - r.finances.cashStart);
  assert.ok(r.finances.cashHistory.length > 0);
  // Verdict.
  const zone = league.rows.find(x => x.id === club).zone;
  if (league.champion && league.champion.id === club) assert.equal(r.verdict.code, 'champion');
  else assert.notEqual(r.verdict.code, 'champion');
  if (league.finalist && league.finalist.id === club) assert.equal(r.verdict.code, 'finalist');
  if (r.verdict.code === 'relegated') assert.ok(rang > league.rows.length / 2 && (!zone || /relegation/.test(zone.kind)), 'relégué depuis la zone basse');
  if (attendu === 'reussie') assert.ok(['champion', 'finalist', 'promoted'].includes(r.verdict.code), 'saison réussie : ' + r.verdict.code);
  else assert.ok(['maintained', 'relegated', 'eliminated'].includes(r.verdict.code) && rang > (2 * league.rows.length) / 3, 'saison ratée : ' + r.verdict.code + ' ' + rang);
  if (r.verdict.code === 'champion') assert.ok(r.trophies.length >= 1 && r.highlight && r.highlight.phase === 'final' && r.highlight.won);
  // Barème, mentions, citations.
  assert.deepEqual(r.grades, bareme(r), 'notes = barème appliqué aux faits');
  for (const [k, g] of Object.entries(r.grades)) assert.equal(r.mentions[k], MENTION[g]);
  for (const [k, q] of Object.entries(r.quotes)) {
    assert.ok(typeof q === 'string' && q.length > 0, 'citation ' + k);
    assert.ok(q.trim().split(/\s+/).length <= 8, 'citation de 8 mots au plus : ' + q);
    if (r.verdict.code !== 'champion') assert.equal(/titre|champion|sacr[ée]s?\b/i.test(q), false, 'pas de titre sans titre : ' + q);
  }
  if (r.verdict.code === 'champion' && r.board.total && r.board.met === 0) {
    assert.equal(/Aucun objectif/.test(r.quotes.con), false, 'la citation du conseil tient compte du titre');
    assert.equal(/rang/.test(r.quotes.con), r.board.objectives.some(o => o.type === 'rank' && o.status === 'missed'), 'le rang n’est cité que s’il est l’objectif manqué');
  }
  assert.deepEqual(Object.keys(r.quotes).sort(),['con', 'fin', 'gen', 'jou', 'rel', 'res', 'sup']);
  // Match marquant : motif dit (finale, dernier match de phase finale ou plus large victoire) ; le joueur de la saison figure dans le mur.
  if (r.highlight) assert.ok(typeof r.highlight.reason === 'string' && r.highlight.reason.length > 0 && r.highlight.reason.split(/\s+/).length <= 5, 'motif du match marquant');
  if (r.highlight && r.highlight.phase === 'final') assert.equal(r.highlight.reason, 'Finale');
  if (r.players.seasonPlayer) assert.ok(r.players.list.some(p => p.id === r.players.seasonPlayer.id), 'le joueur de la saison est dans le mur');
  assert.ok(r.players.list.length <= 12);
}

// Citation du conseil d'un champion sans objectif tenu : « objectif de rang manqué » seulement si le rang est l'objectif manqué.
function citationConseilChampion() {
  const R = require('../native/engine/season-recap.cjs')();
  const faits = rankMissed => ({ verdict: { code: 'champion', regularRank: 3 }, injuries: 5, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: [], targetMet: false, result: -1,
    mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 0, total: 2, rankMissed, trustStart: 50, trustEnd: 50 });
  const notes = { res: 1, jou: 3, rel: 4, fin: 7, sup: 3, con: 9, gen: 3 };
  const rang = R.quotes(faits(true), notes, '2026:1').con, autre = R.quotes(faits(false), notes, '2026:1').con;
  assert.equal(rang, 'Le titre, mais l’objectif de rang manqué.');
  assert.equal(autre, 'Le titre, mais des objectifs manqués.');
  assert.equal(/rang/.test(autre), false, 'pas de « rang » si ce n’est pas l’objectif manqué');
  for (const q of [rang, autre]) assert.ok(q.split(/\s+/).length <= 8, q);
}
test('Citation du conseil : le rang n’est cité que s’il est l’objectif manqué', citationConseilChampion);

// Matrice verdict × confiance × objectifs × finances × vestiaire : une citation ne contredit jamais le verdict, la confiance
// ni un chiffre affiché (aucune louange après une baisse de confiance de 10 points ou plus, ou un verdict décevant).
const LOUANGE = /salue|maîtris|satisfait|réussie|bon sens|historique|vibré|conquis|\buni\b|sains|en hausse|solide|avance|tenues de bout|à prolonger/i;
function citationsCoherentes() {
  const R = require('../native/engine/season-recap.cjs')();
  const verdicts = ['champion', 'finalist', 'semi', 'quarter', 'playoff', 'qualified', 'promoted', 'maintained', 'relegated', 'eliminated'];
  let cas = 0;
  for (const code of verdicts) for (const rang of [1, 5, 9, 14]) for (const d of [-25, -10, -9, 0, 15]) for (const [met, total] of [[0, 2], [1, 2], [2, 2], [0, 0]])
    for (const result of [-50000, 0, 80000]) for (const [ms, me] of [[60, 70], [75, 35]]) for (const gen of [1, 4, 7]) {
      const faits = { verdict: { code, regularRank: rang }, injuries: 10, leagueSize: 16, xvMine: 2, seasonPlayer: null, launched: [], targetMet: result >= 0,
        result, mood: 72, moraleStart: ms, moraleEnd: me, fill: 0.9, met, total, rankMissed: met < total, trustStart: 59, trustEnd: 59 + d };
      const notes = { res: 4, jou: 3, rel: 4, fin: 2, sup: 1, con: 2, gen };
      const q = R.quotes(faits, notes, code + ':' + rang + ':' + d + ':' + met + ':' + result + ':' + ms + ':' + gen);
      const decevant = ['relegated', 'eliminated'].includes(code) || (code === 'maintained' && rang > (2 * 16) / 3);
      const cle = JSON.stringify({ code, rang, d, met, total, result, ms, me, gen });
      for (const k of ['con', 'gen']) if (d <= -10 || decevant) assert.equal(LOUANGE.test(q[k]), false, 'pas de louange (' + k + ') : « ' + q[k] + ' » ' + cle);
      // Confiance en hausse : ni impatience ni attente déçue ; confiance qui ne monte pas : jamais « progresse ».
      if (d > 0 && met < total) assert.equal(/impatiente|attend davantage|aucun objectif/i.test(q.con), false, 'confiance en hausse : « ' + q.con + ' » ' + cle);
      if (d <= 0) assert.equal(/progresse/i.test(q.con + ' ' + q.gen), false, 'confiance qui ne monte pas : « ' + q.con + ' » ' + cle);
      if (result <= 0) assert.equal(/en hausse|sains/i.test(q.fin), false, 'finances : « ' + q.fin + ' » ' + cle);
      if (me < ms - 10) assert.equal(/\buni\b|vibré|conquis/i.test(q.sup), false, 'vestiaire en baisse : « ' + q.sup + ' » ' + cle);
      if (code !== 'champion') for (const t of Object.values(q)) assert.equal(/titre|champion|sacr[ée]s?\b/i.test(t), false, t);
      for (const t of Object.values(q)) assert.ok(t.trim().split(/\s+/).length <= 8, 'au plus 8 mots : ' + t);
      cas++;
    }
  assert.ok(cas > 1000, cas + ' cas');
}
test('Citations cohérentes avec le verdict, la confiance, les finances et le vestiaire (matrice)', citationsCoherentes);

// Relève : un nombre élevé de blessures (≥ 28) n'est jamais ignoré par la citation, même avec de bons jeunes.
function citationReleveBlessures() {
  const R = require('../native/engine/season-recap.cjs')();
  const jeunes = n => Array.from({ length: n }, (_, i) => ({ id: 'j' + i, ratingStart: 60, rating: 64 }));
  const notes = { res: 4, jou: 3, rel: 3, fin: 2, sup: 1, con: 2, gen: 3 };
  for (const inj of [28, 36, 45]) for (const n of [2, 3, 5]) for (const rel of [1, 3, 5]) {
    const faits = { verdict: { code: 'qualified', regularRank: 3 }, injuries: inj, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: jeunes(n), targetMet: true,
      result: 10, mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 1, total: 1, rankMissed: false, trustStart: 50, trustEnd: 50 };
    const q = R.quotes(faits, { ...notes, rel }, '2026:7').rel;
    assert.equal(/pris sa place|avenir est là/i.test(q), false, 'blessures ' + inj + ' : « ' + q + ' »');
    assert.ok(/infirmerie|blessure/i.test(q), 'les blessures sont dites : « ' + q + ' »');
  }
  const faits = { verdict: { code: 'qualified', regularRank: 3 }, injuries: 10, leagueSize: 14, xvMine: 2, seasonPlayer: null, launched: jeunes(3), targetMet: true,
    result: 10, mood: 60, moraleStart: 50, moraleEnd: 55, fill: 0.9, met: 1, total: 1, rankMissed: false, trustStart: 50, trustEnd: 50 };
  assert.equal(/infirmerie|blessure/i.test(R.quotes(faits, { ...notes, rel: 1 }, '2026:7').rel), false, 'peu de blessures : rien sur l’infirmerie');
}
test('Citation de la relève : jamais « la relève a pris sa place » avec beaucoup de blessures', citationReleveBlessures);

// Meilleure place : la plus longue période passée à cette place (pas la première).
function meilleurePeriode() {
  const R = require('../native/engine/season-recap.cjs')();
  const t = rangs => rangs.map((rank, i) => ({ round: i + 1, rank }));
  assert.deepEqual(R.bestRun(t([4, 1, 1, 3, 2, 3, 1, 1, 1, 1, 2])), { rank: 1, from: 7, to: 10 });
  assert.deepEqual(R.bestRun(t([5, 2, 3, 2, 2])), { rank: 2, from: 4, to: 5 });
  assert.deepEqual(R.bestRun(t([3, 3, 1])), { rank: 1, from: 3, to: 3 });
  assert.equal(R.bestRun([]), null);
}
test('Meilleure place : la plus longue période à cette place', meilleurePeriode);

function scenario(club, attendu) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, simulation: true, seed: GRAINE });
  const run = src => jeu.bridge.vm.run(src, 900000);
  const compteur = () => JSON.parse(run('JSON.stringify(S.blessuresSaison??null)'));
  try {
    let model = M.creer(jeu, club);
    // Courbe d'âge d'avant la piste D (22/12/2026) : ce test porte sur le récap ; la saison ratée du club 13 reste celle d'avant.
    run('globalThis.nativeAncienCourbeAge = true');
    // De même, carton tiré au hasard comme avant #2017 (23/12/2026) : le carton au fautif change toute la saison du club 40.
    run('globalThis.nativeAncienAttribution = true');
    // De même, renvois et cartons d'avant realismeMatchs (25/12/2026) : ils changent toute la saison du club 40.
    run('globalThis.nativeAncienRealisme = true');
    // De même, moral d'avant moralResultats (26/12/2026) : il pèse sur chaque match, donc sur toute la saison du club 40.
    run('globalThis.nativeAncienMoralResultats = true');
    assert.equal(model.seasonRecap, null, 'pas de récap en début de saison');
    run('while(S.round<15&&S.phase!=="ended")finishRound();""');
    model = jeu.call('snapshot');
    assert.equal(model.seasonRecap, null, 'pas de récap en cours de saison');
    const mi = compteur();
    assert.ok(mi && mi.saison === 1 && mi.nombre >= 0);
    // Le harnais joue les journées sans avancer jour par jour : une réception du courrier à mi-saison, comme en jeu.
    run("nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));''");
    run('while(S.phase!=="ended")finishRound();""');
    model = jeu.call('snapshot');
    assert.equal(model.meta.phase, 'ended');
    let r = model.seasonRecap;
    assert.ok(r, 'récap à l’arrêt de fin de saison');
    const fin = compteur();
    assert.ok(fin.nombre > mi.nombre && fin.semaines > mi.semaines, 'les blessures de la fin de saison sont comptées');
    assert.equal(r.injuries.count, fin.nombre);
    assert.equal(r.injuries.weeks, fin.semaines);
    coherence(r, model, club, attendu);
    verifierTrophees(r, run);
    // Notre XV de la saison : numéros uniques, joueurs du club avec assez de matchs, jamais de joueur ajouté pour remplir.
    const effectif = new Set(JSON.parse(run('JSON.stringify(S.clubs[S.club].players.map(p=>p.id))')));
    assert.ok(r.clubXv && r.clubXv.players.length >= 1 && r.clubXv.players.length <= 15);
    assert.equal(new Set(r.clubXv.players.map(p => p.numero)).size, r.clubXv.players.length);
    assert.equal(new Set(r.clubXv.players.map(p => p.id)).size, r.clubXv.players.length);
    assert.ok(r.clubXv.players.every(p => effectif.has(p.id) && p.matchs >= r.clubXv.mini && p.numero >= 1 && p.numero <= 15));
    // Courrier de fin de championnat : champion, notre rang et le XV du championnat d'une vraie fin de saison. Cette
    // carrière avance sans jours : l'envoi après chaque commande est vérifié par tests/courrier-bilan-championnat.cjs.
    run("nativeSystems.domain('clubMail').bilan(S);''");
    model = jeu.call('snapshot');
    const courriers = m => m.clubLife.clubMail.mails.filter(x => x.type === 'bilan_championnat');
    assert.equal(courriers(model).length, 1, 'un courrier de bilan');
    const bilan = courriers(model)[0].bilan;
    assert.ok(bilan.champion.nom);
    assert.equal(bilan.nous.rang, r.verdict.regularRank);
    assert.equal(bilan.xv.length, r.xv ? 15 : 0);
    assert.equal(model.seasonRecap.bilanCourrier, true);
    r = model.seasonRecap;
    // Bilan toutes compétitions = les matchs du club dans l'historique de la saison ; recoupe joueurs et affluence.
    const hist = JSON.parse(run(`JSON.stringify(S.history.filter(h=>h.season===S.season&&Array.isArray(h.pair)&&h.pair.includes(S.club)).map(h=>({pair:h.pair,score:h.score,neutral:!!h.neutral,aff:Number.isInteger(h.affluence)})))`));
    const tout = r.record.overall;
    assert.equal(tout.played, hist.length, 'bilan toutes compétitions = matchs du club dans S.history');
    assert.equal(tout.won + tout.drawn + tout.lost, tout.played);
    assert.ok(tout.played >= r.record.played, 'toutes compétitions ≥ championnat');
    assert.equal(tout.pf, hist.reduce((n, h) => n + h.score[h.pair[0] === club ? 0 : 1], 0));
    assert.ok(tout.played >= Math.max(...r.players.list.map(p => p.matchs)), 'toutes compétitions ≥ maximum de matchs d' + 'un joueur');
    const dom = hist.filter(h => h.pair[0] === club && !h.neutral && h.aff).length;
    assert.equal(tout.homeMatches, dom, 'matchs à domicile = base de l' + 'affluence');
    assert.equal(tout.homeMatches, r.finances.attendance.homeMatches);
    // Déterminisme et S intact.
    assert.deepEqual(jeu.call('snapshot').seasonRecap, r, 'deux snapshots, même récap');
    assert.equal(run('(()=>{const a=JSON.stringify(S);nativeSeasonRecap.reset();const m=nativeModel();return m.seasonRecap!==null&&a===JSON.stringify(S);})()'), true, 'calcul sans écriture dans S');
    // Sauvegarde exportée puis importée : même récap, même compteur.
    const fichier = JSON.parse(jeu.call('export').meta.exportText);
    assert.deepEqual(fichier.state.blessuresSaison, fin, 'compteur dans la sauvegarde');
    model = jeu.call('import', { text: signerExport(fichier, jeu.bridge.vm) });
    assert.deepEqual(model.seasonRecap, r, 'même sauvegarde, même récap');
    assert.deepEqual(compteur(), fin, 'compteur identique après chargement');
    // Ancienne sauvegarde sans compteur : chargée, compteur à zéro (rien d'inventé), le reste du récap inchangé.
    const ancien = JSON.parse(JSON.stringify(fichier));
    delete ancien.state.blessuresSaison;
    model = jeu.call('import', { text: signerExport(ancien, jeu.bridge.vm) });
    assert.equal(model.seasonRecap.injuries.count, 0);
    assert.equal(model.seasonRecap.injuries.longest, null);
    const sans = x => { const { injuries, grades, mentions, quotes, recit, ...reste } = x; return reste; };
    assert.deepEqual(sans(model.seasonRecap), sans(r));
    assert.equal(compteur().nombre, 0);
    model = jeu.call('import', { text: signerExport(fichier, jeu.bridge.vm) });
    assert.deepEqual(model.seasonRecap, r);
    // Sauvegarde déjà au-delà de la finale sans ce courrier : rien après coup.
    const passee = JSON.parse(JSON.stringify(fichier));
    passee.state.clubMail.mails = passee.state.clubMail.mails.filter(x => x.type !== 'bilan_championnat');
    for (const k of Object.keys(passee.state.clubMail.sent)) if (k.startsWith('bilan_championnat')) delete passee.state.clubMail.sent[k];
    jeu.call('import', { text: signerExport(passee, jeu.bridge.vm) });
    run("nativeSystems.domain('clubMail').bilan(S);''");
    model = jeu.call('snapshot');
    assert.equal(courriers(model).length, 0, 'aucun courrier rétroactif');
    assert.equal(model.seasonRecap.bilanCourrier, false);
    model = jeu.call('import', { text: signerExport(fichier, jeu.bridge.vm) });
    // Une blessure survient (joueur valide du club) : comptée une fois, avec ses semaines, par les relevés posés autour
    // de l'entraînement de la semaine et de l'application des blessures d'une rencontre.
    const [id1, id2] = JSON.parse(run(`(()=>{const ps=S.clubs[S.club].players.filter(p=>!(p.injury>0)),trained=S.trained;
     ps[0].injury=3;S.trained=true;try{trainWeek();}finally{S.trained=trained;}
     ps[1].injury=2;applyMatchInjuries({pair:[S.club,-1],injuriesApplied:true});return JSON.stringify([ps[0].id,ps[1].id]);})()`));
    assert.equal(compteur().nombre, fin.nombre + 2, 'blessures comptées (entraînement, rencontre)');
    assert.equal(compteur().semaines, fin.semaines + 5);
    assert.deepEqual(compteur().ouvertes[String(id1)], [3, 3]);
    assert.deepEqual(compteur().ouvertes[String(id2)], [2, 2]);
    model = jeu.call('snapshot');
    assert.equal(model.seasonRecap.injuries.count, fin.nombre + 2, 'récap à jour');
    model = jeu.call('save');
    assert.equal(compteur().nombre, fin.nombre + 2, 'pas comptées deux fois');
    // Contrats qui expirent : le choix est gardé dans la partie et rendu par le récap (sans faire naître de rendez-vous : « Nouvelle saison » passe ensuite).
    const libre = model.seasonRecap.contracts.find(c => c.blocage === '');
    if (libre) for (const choice of ['plus_tard', 'prolonger']) {
      model = jeu.call('recap_contract', { playerId: libre.id, choice });
      assert.equal(model.seasonRecap.contracts.find(c => c.id === libre.id).choix, choice);
    }
    // Nouvelle saison : plus de récap, compteur remis à zéro.
    model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(model.meta.season, 2);
    assert.equal(model.seasonRecap, null);
    const neuf = compteur();
    assert.equal(neuf.saison, 2);
    assert.equal(neuf.nombre, 0);
    assert.equal(neuf.semaines, 0);
    return r;
  } finally { jeu.fermer(); }
}

const arg = process.argv.indexOf('--club');
if (arg >= 0) {
  const club = Number(process.argv[arg + 1]), attendu = CLUBS.find(c => c.club === club)?.attendu;
  test('Récap de la saison · club ' + club + ' (' + attendu + ')', { timeout: 1200000 }, () => {
    const r = scenario(club, attendu);
    console.log('# club ' + club + ' : ' + r.verdict.word + ' ' + JSON.stringify(r.grades) + ' blessures ' + r.injuries.count);
  });
} else {
  test('Récap de la saison passée : saison réussie et saison ratée (deux processus)', { timeout: 1500000 }, async () => {
    const enfants = CLUBS.map(({ club }) => new Promise(resolve => {
      const p = spawn(process.execPath, [__filename, '--club', String(club)], { stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
      let sortie = '';
      p.stdout.on('data', d => { sortie += d; }); p.stderr.on('data', d => { sortie += d; });
      p.on('close', code => resolve({ club, code, sortie }));
    }));
    const resultats = await Promise.all(enfants);
    for (const r of resultats) {
      const ligne = r.sortie.split('\n').find(l => l.includes('# club '));
      if (ligne) console.log(ligne.trim());
      assert.equal(r.code, 0, 'club ' + r.club + ' :\n' + r.sortie.slice(-4000));
    }
  });
}

// Choix de Léo (14/12/2026) : hors des phases finales, la soirée de fin de saison dit « Non qualifié », jamais « Éliminé »
// (qui ne se dit qu'après un match à élimination, par les mots BARRAGISTE, QUART DE FINALISTE…).
test('Soirée de fin de saison : le club hors des phases finales est « NON QUALIFIÉ », jamais « ÉLIMINÉ »', () => {
  const R = require('../native/engine/season-recap.cjs')();
  assert.equal(R.WORDS.eliminated, 'NON QUALIFIÉ');
  for (const mot of Object.values(R.WORDS)) assert.doesNotMatch(mot, /^ÉLIMINÉ$/u);
  const faits = { verdict: { code: 'eliminated', regularRank: 12 }, injuries: 0, leagueSize: 14, xvMine: 0, seasonPlayer: null, launched: [], targetMet: false,
    result: 0, mood: 60, moraleStart: 60, moraleEnd: 60, fill: 0.9, met: 0, total: 1, rankMissed: true, trustStart: 50, trustEnd: 50 };
  const q = R.quotes(faits, { res: 7, jou: 5, rel: 5, fin: 5, sup: 5, con: 5, gen: 6 }, 'eliminated:12');
  assert.doesNotMatch(q.res, /Éliminé/u, 'la citation du verdict ne dit pas « Éliminés » : ' + q.res);
});
