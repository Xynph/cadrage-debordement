'use strict';
// Générateur du profil figé de tests/aide-relegation-rejeu-main.cjs (tests/fixtures/journal-aide-relegation-main-profil.json.br).
// À lancer EN CONNAISSANCE DE CAUSE, sur une copie du moteur de main qui a produit cas.base (accord du directeur
// 04/12/2026) : le profil doit être octet pour octet celui donné au moteur de main, sinon le rejeu ne prouve plus rien.
//   CD_HARNAIS_FEUILLE_HISTORIQUE=1 node scripts/fixture-aide-relegation-profil.cjs [sortie.json.br]
// Fin de la première saison en Pro D2 après la descente, avant la dernière clôture : sauvegarde complète du 1er juillet.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), zlib = require('node:zlib');
const { ouvrir, creer } = require('../tests/helpers/carriere-monde.cjs');
const { preparerFin } = require('../tests/helpers/fin-de-saison-monde.cjs');
const { sha256 } = require('../native/engine/action-journal.cjs');

const options = { journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, leanModel: true,
  mandatoryPress: false, internationalCareer: false };
const fichier = dataDir => path.join(dataDir, 'PrototypeGodot', 'donnees.json');
const cas = require('../tests/fixtures/journal-aide-relegation-main.json');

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

const sortie = path.resolve(process.argv[2] || path.join(__dirname, '..', 'tests', 'fixtures', 'journal-aide-relegation-main-profil.json.br'));
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-aidefix-gen-'));
try {
  preparer(racine);
  const profil = fs.readFileSync(fichier(racine));
  const empreinte = sha256(profil);
  console.log('sha256', empreinte, empreinte === cas.base ? '== cas.base' : '!= cas.base ' + cas.base);
  assert.equal(empreinte, cas.base, 'profil identique à celui donné au moteur de main');
  fs.writeFileSync(sortie, zlib.brotliCompressSync(profil, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11 } }));
  console.log('écrit', sortie, fs.statSync(sortie).size, 'octets (brut', profil.length, ')');
} finally { fs.rmSync(racine, { recursive: true, force: true }); }
