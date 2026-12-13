'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { createJournal, sha256 } = require('../native/engine/action-journal.cjs');
const worldCareer = require('../native/engine/world-career.cjs');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');

const dossier = dir => path.join(dir, 'PrototypeGodot');
const profil = dir => path.join(dossier(dir), 'donnees.json');
const empreinte = jeu => sha256(jeu.bridge.vm.run('JSON.stringify(S)'));
const empreinteSport = jeu => sha256(jeu.bridge.vm.run(`JSON.stringify({
  japan: S.worldMode.japan, archives: S.worldMode.yearbook,
  calendrier: S.worldMode.fixtures, historique: S.history,
})`));
const ancienneFenetre = ['2027-05-21', '2027-05-30'];
const ouvrirMonde = dataDir => ouvrir({
  dataDir, hebdomadaire: true, leanModel: true, testVm: true, journal: true,
});

function avancerCalendrier(vm, premiereManche = false) {
  vm.run(`{
    // Prépare uniquement l'état des compétitions. Le profil passe ensuite par
    // la validation complète du worker, avec ses vrais résultats et archives.
    CDPreseason.open(S);
    const calendrier = (${worldCareer})(CDWorldCareer.edition(S),
      s => CDWorldCareer.edition(s)?.mode === 'world-champ',
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    const entree = calendrier.multiplex(S).entry;
    const commenter = addEvent;
    addEvent = () => {};
    try {
      const tour = calendrier.sizing().rounds;
      while (S.round < tour) {
        for (const fixture of calendrier.fixtures(S)) {
          const match = {
            worldContext: fixture, pair: [fixture.homeId, fixture.awayId], minute: 80, weather: 'Sec',
            tries: [1, 0], score: [7, 0], sheets: [{ redCards: [] }, { redCards: [] }],
            stats: [{ ...makeStats(), conversionAttempts: 1, conversions: 1 }, makeStats()],
          };
          finishRugbyMatch(match);
          const { pair, score, tries, stats, weather, minute: duration, winner, decision } = match;
          S.history.push(entree(fixture, { pair, score, tries, stats, weather, duration,
            ...(winner === undefined ? {} : { winner, decision }) }));
        }
        S.worldMode.week++;
        calendrier.planStages(S);
        calendrier.sync(S);
        if (${premiereManche} && S.worldMode.japan?.legs.length) break;
      }
    } finally {
      addEvent = commenter;
    }
  }`);
}

function fabriquerProfil(dir) {
  const jeu = ouvrirMonde(dir);
  try {
    creer(jeu);
    const vm = jeu.bridge.vm;
    for (const saison of [2, 3]) {
      avancerCalendrier(vm);
      assert.equal(vm.run('S.phase'), 'ended');
      assert.equal(jeu.regler(jeu.call('next_season', { confirmed: true })).meta.season, saison);
    }
    avancerCalendrier(vm, true);
    // avancerCalendrier écrit les résultats sans passer par worldRecordResult : la mémoire
    // des rencontres (#1491) serait rattrapée au chargement et l'empreinte changerait.
    // On la rattrape ici, comme le jeu l'aurait tenue, pour comparer l'état complet.
    assert.equal(vm.run("nativeSystems.domain('clubWorld').recoverHistory(S)"), true);
    const model = jeu.call('save');
    const avant = fs.readFileSync(profil(dir));
    const base = empreinte(jeu);
    const sport = empreinteSport(jeu);
    const attaque = model.tactics.attacks.find(a => a.id !== model.tactics.attack).id;
    const decision = jeu.call('set_tactics', { attack: attaque, defense: model.tactics.defense });
    assert.equal(decision.tactics.attack, attaque);
    assert.equal(decision.meta.autosave.pending, 1, 'la décision est au journal uniquement');
    const { actions } = createJournal(dossier(dir)).read(sha256(avant));
    assert.equal(actions.length, 1);
    return { avant, base, sport, actions, apresDecision: empreinte(jeu), attaque };
  } finally {
    jeu.fermer();
  }
}

function anciensOctets(avant) {
  const profile = JSON.parse(avant);
  const state = JSON.parse(profile.store['bdt-v1']);
  const archives = state.worldMode.yearbook;
  assert.equal(state.season, 3);
  assert.deepEqual(archives.map(s => s.season), [1, 2]);
  const actif = state.worldMode.japan;
  const archive = archives[1].japan;
  assert.equal(archive.legs.length, 4);
  assert.equal(actif.legs.length, 2);
  assert.deepEqual(actif.pairs.map(p => p.dateWindow), [['2029-05-18', '2029-05-27'], ['2029-05-18', '2029-05-27']]);
  assert.deepEqual(archive.pairs.map(p => p.dateWindow), [['2028-05-19', '2028-05-28'], ['2028-05-19', '2028-05-28']]);
  for (const series of [actif, archive]) for (const pair of series.pairs) pair.dateWindow = ancienneFenetre;
  profile.store['bdt-v1'] = JSON.stringify(state);
  return JSON.stringify(profile);
}

function charger(jeu) {
  const model = jeu.call('snapshot');
  assert.equal(model.meta.profileError, '', 'profil Monde lisible');
  assert.equal(model.meta.season, 3);
  return model;
}

test('Monde : le profil hérité reprend les barrages Japon actifs et archivés et son journal', () => {
  const dir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-japon-reprise-'));
  try {
    const fixture = fabriquerProfil(dir);
    const ancien = anciensOctets(fixture.avant);
    fs.writeFileSync(profil(dir), ancien);
    const journal = createJournal(dossier(dir));
    journal.reset(sha256(ancien));

    let signe;
    const repris = ouvrirMonde(dir);
    try {
      charger(repris);
      assert.equal(empreinte(repris), fixture.base, 'seules les fenêtres des séries japonaises ont changé');
      assert.equal(sha256(fs.readFileSync(profil(dir))), sha256(ancien), 'le chargement conserve le profil original');
      // L’ancien export contient une empreinte calculée AVANT la migration des fenêtres.
      // Une enveloppe compressée permet de conserver le document v1 signé même si sa taille brute dépasse le plafond.
      repris.bridge.vm.ctx.ancienProfil = ancien;
      try {
        signe = repris.bridge.vm.run(`JSON.stringify((() => {
          const text = JSON.parse(ancienProfil).store['bdt-v1'];
          const state = JSON.parse(text);
          const doc = { format: SAVE_FORMAT, exportVersion: 1,
            exportedAt: new Date().toISOString(), checksum: saveChecksumText(text), state };
          return compressSaveDocument(doc);
        })())`);
      } finally { delete repris.bridge.vm.ctx.ancienProfil; }
      assert.equal(JSON.parse(signe).exportVersion, 4);
    } finally { repris.fermer(); }

    const importation = ouvrirMonde(path.join(dir, 'import'));
    try {
      importation.bridge.vm.ctx.ancienExport = signe;
      try {
        const importe = importation.bridge.vm.run('JSON.stringify(parseSaveDocument(ancienExport).state)');
        assert.equal(sha256(importe), fixture.base, 'la lecture signée migre uniquement les fenêtres');
      } finally { delete importation.bridge.vm.ctx.ancienExport; }
      importation.call('import', { text: signe });
      assert.equal(empreinteSport(importation), fixture.sport, 'l’import conserve les barrages, le calendrier et les résultats');
    } finally { importation.fermer(); }

    journal.reset(sha256(ancien), fixture.actions);
    const rejoue = ouvrirMonde(dir);
    let graine;
    try {
      const model = charger(rejoue);
      const notice = model.meta.autosave.notice;
      assert.deepEqual([notice?.alert, notice?.replayed, notice?.total], [false, 1, 1], notice?.text);
      assert.equal(model.tactics.attack, fixture.attaque);
      assert.equal(empreinte(rejoue), fixture.apresDecision, 'le rejeu retrouve toute la carrière, fenêtres et décisions comprises');
      assert.equal(journal.read(sha256(ancien)).status, 'rejouer', 'le journal reste lié aux octets originaux');
      // Les huit copies existantes sont des témoins distincts du magasin réel.
      const securite = createStore(dossier(dir));
      for (let seed = 0; seed < LIMITS.entries; seed++) {
        securite.checkpoint({
          profile: Buffer.from(JSON.stringify({ protocol: 1, seed, clock: fixture.actions[0].k, store: {} })),
          text: '{}', reason: 'import', club: 'Témoin', season: 1, round: 0,
        });
      }
      const copies = securite.project();
      assert.equal(copies.entries.length, LIMITS.entries);
      rejoue.call('save');
      const publiees = securite.project();
      const adaptation = publiees.entries.find(e => e.reason === 'adaptation-reprise');
      assert.ok(adaptation?.available, 'le secours reste accessible depuis Copies de sécurité');
      assert.deepEqual(publiees.entries.filter(e => e.id !== adaptation.id), copies.entries,
        'les copies de sécurité au quota restent intactes');
      assert.equal(publiees.usedBytes, copies.usedBytes + adaptation.bytes);
      const secours = path.join(dossier(dir), 'Copies-securite', adaptation.id, 'profil.json');
      assert.ok(fs.readFileSync(secours).equals(Buffer.from(ancien)), 'le profil hérité est préservé à l’octet près');
      graine = rejoue.bridge.vm.seed();
    } finally { rejoue.fermer(); }

    const second = ouvrirMonde(dir);
    try {
      assert.equal(charger(second).meta.autosave.pending, 0);
      assert.equal(empreinte(second), fixture.apresDecision, 'second chargement strictement identique');
      assert.equal(second.bridge.vm.seed(), graine, 'le second chargement conserve le flux aléatoire');
    } finally { second.fermer(); }
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
