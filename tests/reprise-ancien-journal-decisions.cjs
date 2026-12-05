'use strict';
// Ancien journal (avant la date de reprise « premier lundi encore possible ») : les décisions de préparation
// prises avant tout choix de date (amicaux confiés à Gabi, jeunes convoqués) se rejouent comme dans la base,
// date habituelle comprise. Les lignes du jeu actuel gardent la nouvelle règle.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const journal = require('../native/engine/action-journal.cjs');

const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const CHAMPS_BASE = ['c', 'p', 'k', 's', 'e', 'w', 'contrats'];

// Fin de saison sauvegardée, puis une commande notée au journal. Chaque copie reçoit la sauvegarde et la ligne,
// réduite aux champs de la base pour la copie « ancien ». Une seule carrière par commande (05/12/2026, #1532 :
// trois carrières identiques coûtaient 172 s en CI et dépassaient 180 s sous charge) : la même partie fournit la
// copie « ancien journal » et la copie « journal actuel » des amicaux, chacune comme avant.
const preparees = new Map();
let racineCommune = null;
after(() => { if (racineCommune) fs.rmSync(racineCommune, { recursive: true, force: true }); });
function preparer(club, avant, commande) {
  if (preparees.has(commande)) return preparees.get(commande);
  racineCommune ??= fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancien-journal-decision-'));
  const racine = path.join(racineCommune, String(preparees.size));
  const partie = path.join(racine, 'partie'), copies = { true: path.join(racine, 'copie-ancien'), false: path.join(racine, 'copie') };
  const jeu = ouvrir({ ...options, dataDir: partie });
  let prete;
  try {
    jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    avant?.(jeu.bridge.vm);
    jeu.call('save');
    for (const copie of Object.values(copies)) {
      fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
      fs.copyFileSync(profil(partie), profil(copie));
    }
    const [nom, payload] = commande(jeu.bridge.vm);
    jeu.call(nom, payload);
    const lignes = fs.readFileSync(path.join(path.dirname(profil(partie)), journal.FILE), 'utf8').trim().split('\n');
    for (const [ancien, copie] of Object.entries(copies)) {
      const ligne = JSON.parse(lignes.at(-1));
      if (ancien === 'true') for (const k of Object.keys(ligne)) if (!CHAMPS_BASE.includes(k)) delete ligne[k];
      journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, [ligne]);
    }
    prete = { nom, c: JSON.parse(lignes.at(-1)).c, copies };
  } finally { jeu.fermer(); }
  preparees.set(commande, prete);
  return prete;
}
function partieAvecJournal(club, avant, commande, ancien) {
  const prete = preparer(club, avant, commande);
  assert.equal(prete.c, prete.nom);
  return prete.copies[ancien];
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

// Club 31 : saison finie le 5 juillet 2027, date habituelle (21 juin) déjà passée.
const dateApresBascule = jeu => {
  jeu.call('next_season', { confirmed: true });
  return jeu.bridge.vm.run('CDReprise.project().club.date');
};
const amicaux = () => ['reprise_decide', { decision: 'amicaux', option: 'staff' }];
const jeunes = vm => ['reprise_youth', { playerIds: vm.run('CDReprise.project().youth.candidates.slice(0,2).map(c=>c.id)') }];

for (const [nom, commande] of [['amicaux confiés à Gabi', amicaux], ['jeunes convoqués', jeunes]]) {
  test(`Monde : ancien journal, ${nom} avant la date, reprise habituelle de la base`, () => {
    const date = reprendre(partieAvecJournal(31, null, commande, true), dateApresBascule);
    assert.equal(date, '2027-06-21', 'la décision journalisée par la base garde la date habituelle');
  });
}

test('Monde : journal actuel, amicaux confiés à Gabi, premier lundi encore possible', () => {
  const date = reprendre(partieAvecJournal(31, null, amicaux, false), dateApresBascule);
  assert.equal(date, '2027-07-05');
});
