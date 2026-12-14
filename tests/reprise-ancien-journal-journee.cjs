'use strict';
// Ancien journal (avant la date de reprise « premier lundi encore possible ») : la journée d’intersaison
// internationale se rejoue comme dans la base, sans date figée ; une ligne du jeu actuel garde la nouvelle règle.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const journal = require('../native/engine/action-journal.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const convocations = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const { createManagerRole } = require('../native/engine/international-manager.cjs');

const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const CHAMPS_BASE = ['c', 'p', 'k', 's', 'e', 'w', 'contrats'];

// Fin de saison sauvegardée, puis une commande notée au journal. La copie reçoit la sauvegarde et la ligne,
// réduite aux champs de la base si `ancien`.
function partieAvecJournal(racine, club, preparer, commande, ancien) {
  const partie = path.join(racine, 'partie'), copie = path.join(racine, 'copie');
  const jeu = ouvrir({ ...options, dataDir: partie });
  try {
    jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    preparer?.(jeu.bridge.vm);
    jeu.call('save');
    fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
    fs.copyFileSync(profil(partie), profil(copie));
    const [nom, payload] = commande(jeu.bridge.vm);
    jeu.call(nom, payload);
    const lignes = fs.readFileSync(path.join(path.dirname(profil(partie)), journal.FILE), 'utf8').trim().split('\n');
    const ligne = JSON.parse(lignes.at(-1));
    assert.equal(ligne.c, nom);
    if (ancien) for (const k of Object.keys(ligne)) if (!CHAMPS_BASE.includes(k)) delete ligne[k];
    journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, [ligne]);
  } finally { jeu.fermer(); }
  return copie;
}

function reprendre(dossier, suite) {
  const jeu = ouvrir({ ...options, dataDir: dossier });
  try {
    const notice = jeu.call('snapshot').meta.autosave?.notice ?? null;
    assert.equal(notice?.replayed, 1, notice?.text);
    assert.equal(notice.alert, false, notice.text);
    return suite(jeu);
  } finally { jeu.fermer(); }
}

// Club 30, intersaison internationale au 19 juillet 2027 (cas de reprise-date-internationale).
const calendrier = createInternationalCareer(competitions, convocations);
const dateInternationale = jour => vm => vm.run(`S.national=${JSON.stringify(
  { career: calendrier.initial(jour, 4242), role: createManagerRole({ date: jour }, []), mail: [] })}`);
// Journée d'intersaison écrite par un jeu d'avant le 14/12/2026 (« Nouvelle saison » s'ouvrait à l'ouverture du calendrier,
// la journée du jour de la reprise était permise) : le jeu actuel la refuse, l'essai l'enregistre sous l'ancienne règle.
const journee = vm => { vm.run('globalThis.nativeAncienRepriseOuvre=true'); return ['advance_day', { fromDate: '2027-07-19' }]; };
// Journée d'intersaison du jeu actuel : la veille du jour de la reprise (19/07), jamais le jour même (« Nouvelle saison »).
const veille = () => ['advance_day', { fromDate: '2027-07-18' }];
const decisionReprise = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify([S.reprise.season,S.reprise.choice])'));

test('Monde : ancien journal, journée d’intersaison internationale sans décision de reprise', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancien-journal-journee-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const copie = partieAvecJournal(racine, 30, dateInternationale('2027-07-19'), journee, true);
  assert.deepEqual(reprendre(copie, decisionReprise), [1, null], 'la base ne fixait aucune date en quittant le jour');
});

test('Monde : journal actuel, la journée d’intersaison de la veille de la reprise se rejoue sans date figée', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-journee-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const copie = partieAvecJournal(racine, 30, dateInternationale('2027-07-18'), veille, false);
  // Le jour de la reprise (19/07) n'est plus quitté : « Nouvelle saison » s'ouvre ; rien n'est figé avant le clic.
  assert.deepEqual(reprendre(copie, decisionReprise), [1, null]);
});
