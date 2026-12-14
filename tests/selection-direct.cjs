'use strict';
// Match de la sélection dirigé en direct (double poste, 11/12/2026, contrat « bulle ») : carrière Monde, club 102, graine
// 4242, sélection JPN ; le 12/09/2026 le club joue un amical et le Japon la demi-finale contre les États-Unis. Le club
// d'abord, puis la sélection devient la rencontre du jour ; coup d'envoi avec la feuille de la sélection, direct,
// « confier la fin », clôture (résultat, classement, apparitions, effets sans double compte, courrier), jour suivant,
// reprise avant le coup d'envoi ; S identique après une entrée/sortie de bulle ; chemin du staff inchangé.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const F = require('./helpers/feuille-selection-commun.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { couper } = require('./helpers/effets-simules.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const JOUR = '2026-09-12', FIXTURE = 'pacific-nations-cup-2026-sf-2';
let racine, base;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Jusqu'au jour double, matchs du club joués (délégués), amicaux laissés au staff, sélection d'avant confiée au staff.
function jourDouble() {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-selection-direct-'));
  base = path.join(racine, 'base');
  const { jeu, nation } = F.selectionneur('dual', 'staff', { dataDir: base });
  try {
    assert.equal(nation, 'JPN');
    let model = jeu.regler(jeu.call('snapshot'));
    for (let n = 0; n < 200 && model.meta.calendarToday < JOUR; n++) {
      model = jeu.regler(model);
      const cur = model.international?.currentManagedFixture;
      if (cur) { model = jeu.regler(jeu.call('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id })); continue; }
      const amical = model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical';
      if (!amical && model.meta.calendarCadence?.matchReady && model.next) { model = jeu.regler(M.jouerLeMatch(jeu, model)); continue; }
      const r = amical ? null : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      model = jeu.regler(r?.ok ? r.model : jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    }
    assert.equal(model.meta.calendarToday, JOUR);
    jeu.call('save');
  } finally { jeu.bridge.close(); }
}
const ouvrir = nom => { const dir = path.join(racine, nom); couper(base, dir); return M.ouvrir({ dataDir: dir, testVm: true }); };
// Profil enregistré juste après le match du club (amical joué et validé, la sélection attend) : posé une fois par le
// premier test (club joué en continu), repris par les suivants (≈ 13 s de match du club en moins par test, budget de la CI).
let pret;
const ouvrirPret = (nom, opts = {}) => {
  assert.ok(pret, 'profil après le match du club posé par le premier test');
  const dir = path.join(racine, nom); couper(pret, dir);
  const jeu = M.ouvrir({ dataDir: dir, testVm: true, ...opts });
  const model = jeu.regler(jeu.call('snapshot'));
  assert.equal(model.next?.competitionId, 'selection', 'profil repris : la sélection attend');
  return { jeu, dir, model };
};
const lire = F.lire;
// Le club d'abord : l'amical du jour joué et validé.
const ids = liste => (liste || []).map(p => p.id).sort();
const duClub = jeu => lire(jeu, 'S.clubs[S.club].players.map(p=>p.id)').sort();
function clubJoue(jeu) {
  let model = jeu.regler(jeu.call('snapshot'));
  assert.equal(model.next.competitionId, 'amical', 'le club d’abord');
  assert.deepEqual(ids(model.squad), duClub(jeu), 'avant le match du club : effectif du club');
  if (!model.selection.valid) model = jeu.call('auto_lineup');
  model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  return jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
}
// Feuille de la sélection complète (« Je fais moi-même ») : premier joueur proposé à chaque place.
function feuille(jeu, model) {
  const r = F.poser(jeu, F.completer(model.international.choicesBySlot));
  assert.equal(r.ok, true, r.error);
  return r.model;
}
const reel = jeu => lire(jeu, 'S.clubs.map(c=>c.players.map(p=>[p.id,p.condition,p.injury||0,p.dev?.minutes??null,p.commotion??null]))');

// Score imposé (résultat du direct, international-native.cjs directClore) : rangé sous sa forme canonique (winnerId, y
// compris null pour un nul hors phase couperet), sinon le profil rechargé est illisible (« Résultat international invalide. »).
test('Score imposé : résultat canonique, profil relu (victoire, nul hors couperet)', () => {
  const competitions = require('../native/engine/international-competitions.cjs');
  const callups = require('../native/engine/international-callups.cjs');
  const joueurs = [{ id: 'lnr:hook', pos: 'Talonneur', fam: 1, rating: 84, age: 29 }];
  const game = require('../native/engine/international-career.cjs').createInternationalCareer(competitions, callups,
    { players: { 'lnr:hook': { seniorNation: 'FRA', seniorCaps: 12 } } });
  const start = game.advance(game.initial('2026-12-01', 42), { from: '2026-12-01', to: '2027-02-06', players: joueurs,
    clubPlayerIds: ['lnr:hook'], managedNation: 'FRA' }).state;
  const fixtureId = 'six-nations-2027-r1-3', base = { date: start.date, fixtureId, managedNation: 'FRA', players: joueurs };
  const { fixture, sides } = game.sheets(start, base);
  assert.equal(fixture.phase, 'league');
  const imposees = Object.fromEntries(sides.map(s => [s.nation, { lineup: s.lineup, reserves: s.reserves, playedIds: s.lineup }]));
  for (const [score, winnerId] of [[[24, 17, 3, 2], fixture.homeId], [[14, 14, 2, 2], null]]) {
    const [home, away, homeTries, awayTries] = score;
    const joue = game.play(start, { ...base, imposed: { result: { home, away, homeTries, awayTries }, sides: imposees } });
    const r = joue.state.results[2027][fixtureId];
    assert.deepEqual(r, { home, away, homeTries, awayTries, winnerId }, 'forme canonique');
    assert.equal(game.validate(JSON.parse(JSON.stringify(joue.state))), true, 'profil relu');
  }
});

test('Sélection en direct : rencontre du jour, coup d’envoi, direct, clôture, jour suivant', { timeout: 1800000 }, () => {
  jourDouble();
  const jeu = ouvrir('direct');
  try {
    let model = clubJoue(jeu);
    assert.equal(model.next?.competitionId, 'selection', 'la sélection après le club');
    jeu.call('save');
    pret = path.join(racine, 'pret'); couper(path.join(racine, 'direct'), pret);
    assert.equal(model.next.international.fixtureId, FIXTURE);
    assert.equal(model.next.international.nation, 'JPN');
    assert.equal(model.next.international.opponent, 'USA');
    assert.equal(model.meta.calendarCadence.matchReady, true);
    assert.equal(model.meta.calendarCadence.canAdvance, false);
    // Hors du direct de la sélection, model.squad reste l'effectif du club, à chaque réponse (section `international`
    // reprise comprise) : l'infirmerie du club ouverte après le match du club lit ses blessés (les écrans de la sélection
    // lisent les convoqués dans model.international, tactics_nation.gd).
    for (const m of [model, jeu.call('snapshot')]) {
      assert.equal(m.next?.competitionId, 'selection');
      assert.deepEqual(ids(m.squad), duClub(jeu), 'effectif du club après le match du club');
      const rdv = m.clubLife?.clubMeetings?.scene;
      if (rdv?.playerId) assert.ok(ids(m.squad).includes(rdv.playerId), 'infirmerie : joueur du dossier dans l’effectif (' + rdv.kind + ')');
    }
    model = jeu.call('snapshot');
    assert.equal(model.meta.calendarCadence.feuille?.mode, model.international.feuille.mode, 'feuille du jour = celle de la sélection');
    // Avant-match comme au club : heure du coup d'envoi, météo de la rencontre, mot de Gabi avec ses clés.
    assert.match(String(model.next.kickoffLocal), /^\d\d:\d\d$/u, 'heure du coup d’envoi');
    assert.equal(model.next.international.kickoffLocal, model.next.kickoffLocal);
    assert.equal(typeof model.next.meteo?.libelle, 'string', 'météo de la rencontre');
    assert.equal(model.next.meteo.date, JOUR);
    const gabi = model.clubLife?.avantMatch?.gabi;
    assert.ok(gabi && Array.isArray(gabi.cles) && gabi.cles.length === 3, 'trois clés de Gabi');
    assert.match(gabi.phrase, /mondiaux/u);
    const meteoAvant = model.next.meteo;
    const refus = jeu.brut('begin_match');
    assert.equal(refus.ok, false, 'feuille 0/23 en « Je fais moi-même »');
    assert.match(refus.error, /23/u);
    model = feuille(jeu, model);

    // Entrée/sortie de bulle sans tick : S identique.
    const avantS = jeu.bridge.vm.run('JSON.stringify(S)');
    jeu.bridge.vm.run('CDSelectionDirect.essai()');
    assert.equal(jeu.bridge.vm.run('JSON.stringify(S)'), avantS, 'S rendu à l’identique');

    const avant = reel(jeu);
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.ok(model.live, 'direct ouvert');
    const convoques = ids(model.international.squad);
    const desConvoques = m => ids(m.squad).filter(id => convoques.includes(id)).length;
    assert.ok(desConvoques(model) >= 15 && desConvoques(model) === ids(model.squad).filter(id => !/^national-/u.test(id)).length, 'pendant le direct : model.squad = joueurs de la feuille de la bulle');
    assert.deepEqual(model.live.teams.map(t => t.nation), ['JPN', 'USA']);
    assert.equal(model.live.meteo?.libelle, meteoAvant.libelle, 'le direct reprend la météo annoncée');
    assert.deepEqual(model.next.meteo, meteoAvant, 'même météo pendant le direct');
    assert.equal(lire(jeu, 'S.live'), null, 'le direct vit hors de S');
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    assert.ok(model.live.minute > 0);
    assert.deepEqual(reel(jeu), avant, 'aucun effet sur les vrais joueurs avant la clôture');
    const refusJour = jeu.brut('advance_day', { fromDate: JOUR });
    assert.equal(refusJour.ok, false, 'pas de jour suivant pendant le direct');
    // Pause du direct (mi-temps, essai, carton) : reprise comme à l'écran.
    while (!model.live.finished) model = model.live.paused ? jeu.call('pause', { paused: false }) : jeu.call('tick', { steps: 60 });
    assert.ok(desConvoques(model) >= 15, 'après-match de la sélection : encore les convoqués');
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    assert.ok(!model.live);
    const r = lire(jeu, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`);
    assert.ok(r && Number.isInteger(r.home) && Number.isInteger(r.away), 'résultat écrit');
    if (r.home === r.away) { assert.ok(['JPN', 'USA'].includes(r.winnerId)); assert.equal(r.decidedBy, 'kicking-competition'); }
    assert.ok(F.jouee(jeu, FIXTURE, 'JPN')?.length >= 15, 'apparitions');
    assert.ok(lire(jeu, 'S.national.career.rankings') && Object.keys(lire(jeu, 'S.national.career.rankings')).length, 'classement mondial');
    assert.notDeepEqual(reel(jeu), avant, 'effets du match appliqués');
    const courrier = model.international.mail.find(m => m.id === 'result/' + FIXTURE);
    assert.ok(courrier && /Homme du match/u.test(courrier.body), 'compte rendu : score, essais, homme du match');
    assert.equal(model.meta.calendarCadence.canAdvance, true);
    assert.deepEqual(ids(model.squad), duClub(jeu), 'après la clôture : effectif du club');
    model = jeu.regler(jeu.call('advance_day', { fromDate: JOUR }));
    assert.ok(model.meta.calendarToday > JOUR, 'jour suivant');
  } finally { jeu.bridge.close(); }
});

test('Sélection en direct : « confier la fin », sans double compte des effets', { timeout: 1800000 }, () => {
  const { jeu, model: pretModel } = ouvrirPret('delegue');
  try {
    let model = feuille(jeu, pretModel);
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    model = jeu.call('tick', { steps: 5 });
    jeu.bridge.vm.run('globalThis.__effetsSelection=0;{const a=CDEffetsSimules.appliquer;CDEffetsSimules.appliquer=function(s,o){if(String(o?.cle).includes("' + FIXTURE + '"))__effetsSelection++;return a.apply(this,arguments);};}');
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    assert.ok(model.live.finished, 'match joué jusqu’au bout');
    // Cartons du direct : deux jaunes pour un titulaire de la sélection dirigée (réel), aucun autre carton.
    const [double] = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(CDSelectionDirect.dans(()=>{const l=S.live,m=l.sheets[l.userSide];
      for(const sh of l.sheets){sh.yellowCounts={};sh.sentOff=[];}
      const id=m.initial.find(x=>x&&!S.clubs[l.pair[l.userSide]].players.find(p=>p.id===x).renfortSelection);m.yellowCounts[id]=2;return [id];}))`));
    const suspendu = () => lire(jeu, `(()=>{for(const c of S.clubs){const p=c.players.find(p=>p.id===${JSON.stringify(double)});if(p)return Number(p.suspension)||0;}return null})()`);
    // Règle des suspensions (posée à la création des carrières neuves, suspensions.cjs) : posée ici sur S réel.
    jeu.bridge.vm.run('CDDiscipline.creer(S,4242)');
    const avantSusp = suspendu();
    assert.notEqual(avantSusp, null, 'titulaire réel');
    jeu.bridge.vm.run('globalThis.__disciplineSelections=0;{const d=CDDiscipline,a=d.selections;d.selections=function(s,g){if(g.some(x=>x.fixtureId==="' + FIXTURE + '"))__disciplineSelections++;return a.apply(this,arguments);};}');
    assert.match(jeu.bridge.vm.run('String(CDDiscipline.selections)'), /__disciplineSelections/u, 'sonde posée');
    // Changement du vrai joueur pendant le direct (commande encore permise : contrat, prolongation…) : la clôture ne recopie
    // que ce que le match a changé, le reste du joueur réel est gardé.
    const joueurReel = `(()=>{for(const c of S.clubs){const p=c.players.find(p=>p.id===${JSON.stringify(double)});if(p)return p;}return null})()`;
    const minutesAvant = lire(jeu, joueurReel + '.dev?.minutes??0');
    jeu.bridge.vm.run(`(()=>{const p=${joueurReel};p.pendantLeDirect='gardé';p.dev=p.dev||{};p.dev.pendantLeDirect=7;})()`);
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    assert.equal(lire(jeu, joueurReel + '.pendantLeDirect??null'), 'gardé', 'changement du joueur réel pendant le direct gardé');
    assert.equal(lire(jeu, joueurReel + '.dev?.pendantLeDirect??null'), 7, 'changement imbriqué gardé');
    assert.ok(lire(jeu, joueurReel + '.dev.minutes') > minutesAvant, 'minutes du match recopiées');
    assert.equal(suspendu(), avantSusp + 1, 'deux jaunes du direct : un match de suspension');
    assert.equal(lire(jeu, '__disciplineSelections'), 0, 'discipline simulée non rejouée pour ce match');
    assert.equal(lire(jeu, '__effetsSelection'), 0, 'effets simulés non rejoués pour ce match');
    assert.ok(lire(jeu, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`));
  } finally { jeu.bridge.close(); }
});

test('Sélection en direct : fermer le jeu pendant le direct reprend avant le coup d’envoi', { timeout: 1800000 }, () => {
  const { jeu, model: pretModel } = ouvrirPret('coupure');
  try {
    let model = feuille(jeu, pretModel);
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    const coupe = path.join(racine, 'coupe');
    couper(path.join(racine, 'coupure'), coupe);
    const repris = M.ouvrir({ dataDir: coupe, testVm: true });
    try {
      const m = repris.call('snapshot');
      assert.ok(!m.live, 'aucun direct repris');
      assert.equal(m.meta.calendarToday, JOUR);
      assert.equal(m.next?.competitionId, 'selection', 'le match attend de nouveau');
      assert.equal(F.lire(repris, `S.national.career.results[2026]?.[${JSON.stringify(FIXTURE)}]??null`), null);
    } finally { repris.bridge.close(); }
  } finally { jeu.bridge.close(); }
});

// Profil écrit sur disque après la clôture, relu pour de vrai (jeu simple, puis jeu avec journal et écritures différées) ;
// le jour suivant joué sur l'état relu et sur l'état vivant donne le même S. En mode journal, nul imposé en demi-finale
// (phase couperet : qualification aux tirs au but).
for (const [mode, opts, nul] of [['simple', {}, false], ['journal', { deferredCommits: true, journal: true }, true]]) {
  test(`Sélection en direct : profil relu après la clôture (${mode}${nul ? ', nul en couperet' : ''})`, { timeout: 1800000 }, () => {
    const { jeu, dir, model: pretModel } = ouvrirPret('relu-' + mode, opts);
    try {
      let model = feuille(jeu, pretModel);
      model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
      model = skipMatchTalk(jeu.call('delegate'), jeu.call);
      assert.ok(model.live.finished);
      if (nul) jeu.bridge.vm.run('CDSelectionDirect.dans(()=>{S.live.score=[14,14];S.live.tries=[2,2];})');
      model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
      const r = lire(jeu, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`);
      if (nul) assert.deepEqual([r.home, r.away, r.decidedBy], [14, 14, 'kicking-competition']);
      assert.ok(Object.hasOwn(r, 'winnerId'), 'résultat canonique');
      jeu.bridge.handle?.flush?.();
      const relu = path.join(racine, 'relu-' + mode + '-copie'); couper(dir, relu);
      const autre = M.ouvrir({ dataDir: relu, testVm: true, ...opts });
      try {
        const m = autre.call('snapshot');
        assert.ok(!m.meta.profileError, 'profil lisible : ' + m.meta.profileError);
        assert.equal(m.meta.calendarToday, JOUR);
        assert.deepEqual(lire(autre, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`), r);
        const vivant = jeu.regler(jeu.call('advance_day', { fromDate: JOUR }));
        const repris = autre.regler(autre.call('advance_day', { fromDate: JOUR }));
        assert.ok(vivant.meta.calendarToday > JOUR);
        assert.equal(repris.meta.calendarToday, vivant.meta.calendarToday);
        assert.equal(autre.bridge.vm.run('JSON.stringify(S)'), jeu.bridge.vm.run('JSON.stringify(S)'), 'jour suivant identique');
      } finally { autre.bridge.close(); }
    } finally { jeu.bridge.close(); }
  });
}

// Jour double OFFICIEL (19/09/2026) : le club joue en championnat (son direct fini et validé reste dans S jusqu'à la fin
// de semaine) et le Japon la finale contre les Fidji (demi-finale confiée au staff le 12/09).
const FINALE = 'pacific-nations-cup-2026-final', JOUR2 = '2026-09-19';
test('Sélection en direct un jour de championnat du club : direct, clôture propre, Continuer', { timeout: 1800000 }, () => {
  const { jeu, model: pretModel } = ouvrirPret('officiel');
  try {
    let model = feuille(jeu, pretModel);
    model = jeu.regler(jeu.call('national_play_match', { fromDate: JOUR, fixtureId: FIXTURE }));
    for (let n = 0; n < 20 && model.next?.competitionId !== 'selection'; n++) {
      if (model.meta.calendarCadence?.matchReady && model.next) { model = jeu.regler(M.jouerLeMatch(jeu, model)); continue; }
      const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      model = jeu.regler(r.ok ? r.model : jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    }
    assert.equal(model.meta.calendarToday, JOUR2);
    assert.equal(model.next?.international?.fixtureId, FINALE);
    assert.ok(lire(jeu, '!!S.live&&S.live.finished&&S.worldMode.resultConfirmed===true'), 'match de championnat du club joué et validé');
    assert.deepEqual(ids(model.squad), duClub(jeu), 'effectif du club avant le direct de la sélection');
    // B-5 (12/12/2026) : avant-match de la finale, le mot de Gabi de la sélection (trois clés, rangs mondiaux), pas
    // l'avant-match du club repris de la mémoire de projection (null après le match du club) ; à chaque réponse.
    for (const m of [model, jeu.call('snapshot')]) {
      const avant = m.clubLife?.avantMatch;
      assert.equal(avant?.fixtureId, FINALE, 'avant-match de la sélection');
      assert.equal(avant?.gabi?.cles?.length, 3, 'trois clés de Gabi');
      assert.match(avant.gabi.phrase, /mondiaux/u);
    }
    model = feuille(jeu, model);
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    assert.deepEqual(model.live.teams.map(t => t.nation).sort(), ['FIJ', 'JPN']);
    // Direct joué à la main (ticks, reprise des pauses), sans causerie.
    for (let n = 0; n < 400 && !model.live.finished; n++) model = model.live.paused ? jeu.call('pause', { paused: false }) : jeu.call('tick', { steps: 60 });
    assert.ok(model.live.finished);
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    assert.ok(lire(jeu, `S.national.career.results[2026][${JSON.stringify(FINALE)}]`), 'résultat écrit');
    for (const m of [model, jeu.call('snapshot')]) {
      assert.equal(m.live ?? null, null, 'après la clôture : pas de direct (ni celui du club)');
      assert.notEqual(m.next?.competitionId, 'selection');
      assert.equal(m.meta.selectionDirect ?? null, null);
      assert.equal(m.meta.calendarCadence.canAdvance, true);
      assert.deepEqual(ids(m.squad), duClub(jeu), 'effectif du club');
    }
    // « Continuer » : peut d'abord s'arrêter sur le courrier du jour (arrêt d'information), puis passe au jour suivant.
    for (let n = 0; n < 4 && model.meta.calendarToday === JOUR2; n++) {
      const r = jeu.brut('advance_until_event', { fromDate: JOUR2 });
      assert.equal(r.ok, true, r.error);
      model = jeu.regler(r.model);
    }
    assert.ok(model.meta.calendarToday > JOUR2, 'Continuer : jour suivant');
  } finally { jeu.bridge.close(); }
});

// « Le staff s'en charge » en double poste : même voie que la délégation du club (delegation_dialog.gd, valider) : coup
// d'envoi délégué dans la bulle, match joué au moteur de match jusqu'au bout, après-match, compte rendu complet.
test('Le staff s’en charge (double poste) : coup d’envoi délégué, match joué, compte rendu complet', { timeout: 1800000 }, () => {
  const { jeu, model: pretModel } = ouvrirPret('staff-delegue');
  try {
    let model = feuille(jeu, pretModel);
    model = skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: true }), jeu.call);
    assert.equal(model.meta.selectionDirect?.actif, true, 'coup d’envoi dans la bulle');
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    assert.ok(model.live?.finished, 'match joué jusqu’au bout');
    assert.deepEqual(model.live.teams.map(t => t.nation), ['JPN', 'USA']);
    model = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
    const r = lire(jeu, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`);
    assert.ok(r && Object.hasOwn(r, 'winnerId'), 'résultat écrit');
    const courrier = model.international.mail.find(m => m.id === 'result/' + FIXTURE);
    assert.ok(courrier, 'courrier du résultat');
    assert.match(courrier.body, /\d+ – \d+/u, 'score');
    assert.match(courrier.body, /Essais — |Aucun essai\./u, 'marqueurs');
    assert.match(courrier.body, /Homme du match : /u, 'homme du match');
    assert.ok(F.jouee(jeu, FIXTURE, 'JPN')?.length >= 15, 'apparitions');
    assert.notEqual(model.next?.competitionId, 'selection');
  } finally { jeu.bridge.close(); }
});

test('Le staff s’en charge : national_play_match inchangé', { timeout: 1800000 }, () => {
  const { jeu, model: pretModel } = ouvrirPret('staff');
  try {
    let model = feuille(jeu, pretModel);
    model = jeu.regler(jeu.call('national_play_match', { fromDate: JOUR, fixtureId: FIXTURE }));
    assert.ok(lire(jeu, `S.national.career.results[2026][${JSON.stringify(FIXTURE)}]`), 'simulé au score');
    assert.notEqual(model.next?.competitionId, 'selection');
  } finally { jeu.bridge.close(); }
});
