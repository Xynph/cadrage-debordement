'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { FILE, createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const worldCareer = require('../native/engine/world-career.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const sauvegarde = dir => path.join(profil(dir), 'donnees.json');
const ouvrirProfil = dataDir => ouvrir({
  dataDir, journal: true, savePolicy: 'mois', testVm: true, leanModel: true,
  mandatoryPress: false, internationalCareer: false,
});

function preparer(jeu) {
  creer(jeu, 82);
  // Classements acquis avant le barrage. Les deux manches sont ensuite jouées
  // par le moteur, sans injecter de résultats ni de lignes de journal.
  jeu.bridge.vm.run(`
    CDPreseason.open(S);
    const calendrier = (${worldCareer.toString()})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const barrageJapon = f => f.competitionId === 'jlo-d1-d2' && f.phase === 'promotion';
    while (!CDWorldCareer.fixtures(S).some(barrageJapon) && S.round < 40) {
      for (const f of CDWorldCareer.fixtures(S)) {
        const homeWins = f.homeId < f.awayId;
        const stats = [makeStats(), makeStats()];
        for (const st of stats) st.conversions = st.conversionAttempts = 1;
        stats[homeWins ? 0 : 1].goals = stats[homeWins ? 0 : 1].goalAttempts = 1;
        const r = { pair: [f.homeId, f.awayId], score: homeWins ? [10, 7] : [7, 10],
          tries: [1, 1], stats, weather: 'Sec', duration: 80 };
        if (f.phase !== 'league' && f.phase !== 'pool') {
          r.winner = homeWins ? f.homeId : f.awayId;
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(CDWorldCareer.multiplex(S).entry(f, r));
      }
      S.worldMode.week++;
      calendrier.planStages(S);
      calendrier.sync(S);
    }
    const barrages = S.worldMode.fixtures.filter(barrageJapon);
    if (barrages.length !== 4 || barrages[0].week !== S.round ||
        barrages.some(f => f.homeId === S.club || f.awayId === S.club))
      throw Error('Les deux barrages de l’IA doivent être au calendrier');
    S.worldMode.day = 6;
  `);
  const model = jeu.call('save');
  assert.equal(model.meta.calendarToday, '2027-05-23', 'sauvegarde avant les allers');
  assert.equal(jeu.bridge.vm.run("S.history.some(r => r.competitionId === 'jlo-d1-d2')"), false);
  return model;
}

function bilan(jeu) {
  const run = jeu.bridge.vm.run;
  const barrages = run("S.history.filter(r => r.competitionId === 'jlo-d1-d2').length");
  assert.equal(barrages, 4, 'les deux allers et les deux retours ont été joués par l’IA');
  return {
    graine: jeu.bridge.vm.seed(),
    sport: sha256(run(`JSON.stringify(S, (key, value) => key === 'interclubWorld' ? undefined : value)`)),
  };
}

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-integral-japon-'));
const partie = path.join(racine, 'partie');
const copie = path.join(racine, 'coupure');
try {
  let reference, actions;
  const jeu = ouvrirProfil(partie);
  try {
    let model = preparer(jeu);
    const base = fs.readFileSync(sauvegarde(partie));
    for (let jour = 23; jour <= 30; jour++) {
      model = jeu.regler(model);
      assert.equal(model.meta.calendarToday, '2027-05-' + jour);
      model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    assert.equal(model.meta.calendarToday, '2027-05-31');
    // Arrêt juste avant la publication mensuelle différée, après la dernière
    // réponse au joueur. La copie garde le profil et le journal réellement écrits.
    const journal = createJournal(profil(partie)).read(sha256(base));
    assert.equal(journal.status, 'rejouer');
    assert.equal(journal.torn, false);
    actions = journal.actions;
    assert.deepEqual(actions.filter(a => a.c === 'advance_day').map(a => a.p.fromDate),
      ['23', '24', '25', '26', '27', '28', '29', '30'].map(jour => '2027-05-' + jour));
    assert.deepEqual(fs.readFileSync(sauvegarde(partie)), base, 'profil toujours antérieur aux allers');
    fs.mkdirSync(profil(copie), { recursive: true });
    fs.copyFileSync(sauvegarde(partie), sauvegarde(copie));
    fs.copyFileSync(path.join(profil(partie), FILE), path.join(profil(copie), FILE));
    jeu.bridge.handle.flush();
    reference = bilan(jeu);
  } finally { jeu.fermer(); }

  const reprise = ouvrirProfil(copie);
  try {
    const notice = reprise.call('snapshot').meta.autosave?.notice;
    assert.equal(notice?.alert, false, notice?.text);
    assert.equal(notice.total, actions.length);
    assert.equal(notice.replayed, actions.length, notice.text);
    assert.deepEqual(bilan(reprise), reference, 'graine finale et empreinte sportive de la partie d’un trait');
    console.log(`Barrage Japon Monde : ${actions.length} actions reprises, graine et empreinte sportive identiques.`);
  } finally { reprise.fermer(); }
} finally {
  fs.rmSync(racine, { recursive: true, force: true });
}
