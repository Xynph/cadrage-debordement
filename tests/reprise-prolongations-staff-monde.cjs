'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { before, after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const { sha256, createJournal } = require('../native/engine/action-journal.cjs');
const creerMonde = require('../native/engine/world-career.cjs');

const options = { journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, leanModel: true,
  mandatoryPress: false, internationalCareer: false };
const dossier = dataDir => path.join(dataDir, 'PrototypeGodot');
const fichier = dataDir => path.join(dossier(dataDir), 'donnees.json');
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));

function preparerFevrier(dataDir) {
  const jeu = ouvrir({ ...options, dataDir });
  try {
    creer(jeu, 58);
    preparerFin(jeu);
    assert.equal(jeu.regler(jeu.call('next_season', { confirmed: true })).meta.season, 2);
    // Résultats déterministes des semaines écoulées, avec les phases et classements du moteur.
    const { cadre, recrue, date } = lire(jeu, `(()=>{
      CDPreseason.open(S);
      const edition = CDWorldCareer.edition(S);
      const monde = (${creerMonde.toString()})(edition, s => CDWorldCareer.edition(s) === edition,
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const date = '2028-02-29';
      const jours = (Date.parse(date) - Date.parse(monde.calendarToday(S))) / 86400000;
      while (S.round < Math.floor(jours / 7)) {
        for (const f of monde.fixtures(S)) {
          const stats = [4, 1].map(n => ({ ...makeStats(), conversions: n, conversionAttempts: n }));
          const r = { pair: [f.homeId, f.awayId], tries: [4, 1], stats, score: [28, 7], weather: 'Sec', duration: 80 };
          if (!['league', 'pool', 'promotion'].includes(f.phase)) {
            r.winner = f.homeId;
            r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
          }
          S.history.push(monde.multiplex(S).entry(f, r));
        }
        S.worldMode.week++;
        monde.planStages(S);
        monde.sync(S);
      }
      S.worldMode.day = jours % 7;
      const c = club(), ds = dsContratsDirecteur(), autre = S.clubs[59];
      c.cash = 2000000;
      budgetTransfertsEtat(true).enveloppe = 100000;
      const pros = c.players.filter(p => p.age + 1 < (p.dev?.retireAge ?? 40));
      const cadre = pros.filter(p => p.age >= 24 && p.age <= 30)
        .sort((a, b) => roleNote(b) - roleNote(a)).find(p => {
          const ancien = p.salary;
          p.salary = 3500;
          const demande = askingWage(p, 'renew');
          p.salary = ancien;
          return demande === 3500 && dsContratsVue(p, ds.evaluation).estime >= c.base - 6;
        });
      if (!cadre) throw Error('Cadre éligible à 3 500 € attendu.');
      for (const p of c.players) p.contractEnd = S.season;
      const restants = pros.filter(p => p !== cadre);
      for (const p of restants) { p.contractEnd = S.season + 1; p.salary = 1000; }
      restants[0].salary += 45000 - restants.reduce((total, p) => total + p.salary, 0);
      cadre.salary = 3500;
      const recrue = autre.players.find(p => careerContractYears(p) >= 3 && askingWage(p, 'recruit') <= 3000);
      if (!recrue) throw Error('Recrue éligible à 3 000 € attendue.');
      recrue.contractEnd = S.season;
      return { cadre: cadre.id, recrue: recrue.id, date: monde.calendarToday(S) };
    })()`);
    assert.equal(date, '2028-02-29');
    // Piste A (21/12/2026) : la prime d'un pré-contrat suit la valeur d'un joueur noté 65 ou plus ; le journal de main (règle d'avant)
    // l'a payée 2 000 000 - caisse de main. Le surcoût de la nouvelle règle est calculé par la règle du jeu, jamais écrit en dur.
    const plancher = lire(jeu, `primeValeurPlancher(S.clubs[59].players.find(p => p.id === ${JSON.stringify(recrue)}))`);
    const precontrat = jeu.call('precontract_offer', { playerId: recrue, sellerId: 59, salary: 3000, years: 2, confirmed: true });
    assert.equal(precontrat.meta.preContract.salary, 3000);
    jeu.regler(precontrat);
    assert.equal(lire(jeu, 'S.manager.delegation.contracts !== false'), true);
    jeu.call('save');
    return { cadre, recrue, date, caisse: lire(jeu, 'club().cash'), plancher };
  } finally { jeu.fermer(); }
}

function etatMars(jeu, cadre) {
  const id = JSON.stringify(cadre);
  return lire(jeu, `(()=>{
    const d = S.manager.contractDesk?.decisions.find(x => x.id === ${id});
    return { date: CDWorldCareer.calendarToday(S), decision: d?.d, raison: d?.raison,
      salaire: d?.salary, prime: d?.fee, fin: player(${id}).contractEnd, caisse: club().cash };
  })()`);
}

const cas = require('./fixtures/journal-prolongations-staff-main.json');
let racine, profil, base, supplement = 0;

before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-prolongations-'));
  const fevrier = path.join(racine, 'fevrier');
  const { plancher, ...preparee } = preparerFevrier(fevrier);
  supplement = Math.max(0, plancher - (2000000 - cas.fevrier.caisse));
  assert.deepEqual(preparee, { ...cas.fevrier, caisse: cas.fevrier.caisse - supplement });
  profil = fs.readFileSync(fichier(fevrier));
  base = sha256(profil);
});

after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

function ouvrirFevrier(nom, actions) {
  const dataDir = path.join(racine, nom);
  fs.mkdirSync(dossier(dataDir), { recursive: true });
  fs.writeFileSync(fichier(dataDir), profil);
  const journal = createJournal(dossier(dataDir));
  journal.reset(base, actions);
  return { dataDir, journal, reprendre: () => ouvrir({ ...options, dataDir }) };
}

function verifierReprise(jeu, actions) {
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.deepEqual([notice.alert, notice.replayed, notice.total], [false, actions.length, actions.length], notice.text);
  assert.equal(jeu.bridge.vm.seed(), actions.at(-1).e);
}

test('Monde : la prolongation de mars journalisée par main est reprise avec son débit', () => {
  const { journal, reprendre } = ouvrirFevrier('ancien', cas.actions);
  const jeu = reprendre();
  try {
    verifierReprise(jeu, cas.actions);
    assert.deepEqual(etatMars(jeu, cas.fevrier.cadre), { ...cas.mars, caisse: cas.mars.caisse - supplement });
    // Depuis #1500, la reprise réécrit une ligne de main sans marque des dettes avec `vDettes: 0` (règles de main).
    assert.deepEqual(journal.read(base).actions, cas.actions.map(a => Object.hasOwn(a, 'vDettes') ? a : { ...a, vDettes: 0 }));
  } finally { jeu.fermer(); }
});

test('Monde : une nouvelle décision de mars conserve le calcul de juillet à la reprise', () => {
  const { dataDir, journal, reprendre } = ouvrirFevrier('nouveau', []);
  let jeu = reprendre();
  try {
    jeu.call('advance_day', { fromDate: cas.fevrier.date });
    const mars = etatMars(jeu, cas.fevrier.cadre);
    assert.equal(mars.decision, 'libere');
    assert.equal(mars.raison, 'plafond');
    assert.equal(mars.prime, 0);
    assert.equal(mars.caisse, cas.fevrier.caisse - supplement);
    assert.equal(sha256(fs.readFileSync(fichier(dataDir))), base, 'coupure avant la sauvegarde complète');
    const { actions } = journal.read(base);
    assert.equal(actions.length, 1);
    assert.equal(actions[0].contrats, 3);
    assert.deepEqual(actions.map(a => [a.s, a.e]), cas.actions.map(a => [a.s, a.e]));
    const coupure = path.join(racine, 'coupure');
    fs.cpSync(dataDir, coupure, { recursive: true });
    fs.unlinkSync(path.join(dossier(coupure), 'profil.lock'));
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir: coupure });
    verifierReprise(jeu, actions);
    assert.deepEqual(etatMars(jeu, cas.fevrier.cadre), mars);
  } finally { jeu.fermer(); }
});
