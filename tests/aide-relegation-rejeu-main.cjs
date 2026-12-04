'use strict';
// Coupure après « Continuer » pendant la dernière semaine de la première saison en Pro D2 (aide de relégation de
// 600 000 €) : le journal écrit par main (marqué 2, ou sans marque) est rejoué avec l'échéancier de main, 46 versements
// de 13 000 €. Solde, grand livre et graine sont ceux de la partie continue de main
// (tests/fixtures/journal-aide-relegation-main.json : profil préparé ci-dessous, journal et état relevés avec le moteur
// de main du commit `origine`). Les nouvelles actions gardent le reliquat de 15 000 € (aide-relegation-prevision-reprise).
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { before, after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const { sha256, createJournal } = require('../native/engine/action-journal.cjs');

const options = { journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, leanModel: true,
  mandatoryPress: false, internationalCareer: false };
const dossier = dataDir => path.join(dataDir, 'PrototypeGodot');
const fichier = dataDir => path.join(dossier(dataDir), 'donnees.json');
const cas = require('./fixtures/journal-aide-relegation-main.json');
let racine, profil;

// Fin de la première saison en Pro D2 après la descente, avant la dernière clôture : sauvegarde complète du 1er juillet.
function preparer(dataDir) {
  const jeu = ouvrir({ ...options, dataDir });
  try {
    creer(jeu, 0);
    preparerFin(jeu, { dernierClub: 0 });
    jeu.regler(jeu.call('next_season', { confirmed: true }));
    preparerFin(jeu, { derniereSemaine: true });
    jeu.bridge.vm.run('S.clubBudget.clubs[S.club].semainesComptees=wageForecastWeeks()-1');
    let model = jeu.call('snapshot');
    for (let i = 0; i < 40 && model.meta.calendarToday < cas.date; i++) model = jeu.regler(jeu.call('advance_until_event', { fromDate: model.meta.calendarToday }));
    assert.equal(model.meta.calendarToday, cas.date);
    assert.equal(jeu.bridge.vm.run('budgetLigue(S.club)'), 'accession');
    assert.equal(jeu.bridge.vm.run('S.clubBudget.clubs[S.club].aideRelegation'), 600000);
    jeu.call('save');
  } finally { jeu.fermer(); }
}

before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-aide-'));
  const prep = path.join(racine, 'prep');
  preparer(prep);
  profil = fs.readFileSync(fichier(prep));
  assert.equal(sha256(profil), cas.base, 'profil identique à celui donné au moteur de main');
});

after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

function reprendre(nom, actions) {
  const dataDir = path.join(racine, nom);
  fs.mkdirSync(dossier(dataDir), { recursive: true });
  fs.writeFileSync(fichier(dataDir), profil);
  createJournal(dossier(dataDir)).reset(cas.base, actions);
  const jeu = ouvrir({ ...options, dataDir });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.alert, notice.replayed, notice.total], [false, actions.length, actions.length], notice.text);
    const vm = jeu.bridge.vm, lire = c => JSON.parse(vm.run('JSON.stringify(' + c + ')'));
    return { graine: vm.seed(), caisse: lire('club().cash'),
      aide: lire('S.ledger.filter(e=>e.title.endsWith(nativeClubBudget.LIBELLE_AIDE_RELEGATION)).map(e=>e.amount)'),
      grandLivre: sha256(vm.run('JSON.stringify(S.ledger)')) };
  } finally { jeu.fermer(); }
}

test('Pro D2 : le dernier versement de l’aide écrit par main (marqué 2) est rejoué à 13 000 €', () => {
  assert.deepEqual([...new Set(cas.actions.map(a => a.contrats))], [2]);
  assert.deepEqual(cas.attendu.aide, [13000]);
  assert.deepEqual(reprendre('marque', cas.actions), cas.attendu);
});

test('Pro D2 : le même journal sans marque est rejoué à 13 000 €', () => {
  const actions = cas.actions.map(({ contrats, ...a }) => a);
  assert.deepEqual(reprendre('sans-marque', actions), cas.attendu);
});
