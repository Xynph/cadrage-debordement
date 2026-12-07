'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const journal = require('../native/engine/action-journal.cjs');

// Club 31 (Monde) : fin de saison le 5 juillet 2027, date habituelle de reprise le 21 juin 2027, déjà passée.
const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const dateReprise = jeu => jeu.bridge.vm.run('CDReprise.project().club.date');

// Carrière en fin de saison, telle que l'écrivait la base : aucune décision de reprise, aucun champ ajouté
// par le lot. Une seule carrière pour les deux scénarios (05/12/2026, #1532 : deux carrières identiques coûtaient
// 116 s en CI et dépassaient 180 s sous charge) : la sauvegarde est copiée telle quelle avant toute décision
// (scénario sans journal), puis la décision de la base est prise sur la partie (scénario du journal), comme avant.
const DECISION_BASE = { habitual: true };
let commune = null, racineCommune = null;
after(() => { if (racineCommune) fs.rmSync(racineCommune, { recursive: true, force: true }); });
function finDeSaison() {
  if (commune) return commune;
  racineCommune = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancienne-date-'));
  const partie = path.join(racineCommune, 'partie');
  const jeu = ouvrir({ ...options, dataDir: partie });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 31, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    jeu.call('save');
    const etat = { phase: jeu.bridge.vm.run('S.phase'), choice: jeu.bridge.vm.run('S.reprise.choice') };
    // Partie sauvegardée sans décision, telle qu'elle reste sur disque (le verrou du profil ouvert n'est pas copié).
    const sansDecision = path.join(racineCommune, 'sauvegarde');
    fs.cpSync(partie, sansDecision, { recursive: true, filter: src => path.basename(src) !== 'profil.lock' });
    const copie = path.join(racineCommune, 'partie-sans-journal');
    fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
    fs.copyFileSync(profil(partie), profil(copie));
    jeu.call('reprise_choose', { ...DECISION_BASE });
    const lignes = fs.readFileSync(path.join(path.dirname(profil(partie)), journal.FILE), 'utf8').trim().split('\n');
    const ecrite = JSON.parse(lignes.at(-1));
    // La base notait la commande sans durée : on retire les champs que le lot ajoute à la ligne.
    delete ecrite.repriseWeeks; delete ecrite.repriseHabitual;
    journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, [ecrite]);
    commune = { etat, sansDecision, ecrite, copie };
  } finally { jeu.fermer(); }
  return commune;
}
// Retourne le dossier d'une partie sauvegardée et, avec `decision`, celui où la ligne de la base est au journal.
function sauvegardeFinDeSaison(decision) {
  const c = finDeSaison();
  assert.equal(c.etat.phase, 'ended');
  assert.equal(c.etat.choice, null, 'aucune décision de reprise dans la sauvegarde');
  if (!decision) return c.sansDecision;
  assert.deepEqual(c.ecrite.p, decision);
  return c.copie;
}

function saisonSuivante(dossier) {
  const jeu = ouvrir({ ...options, dataDir: dossier });
  try {
    const fin = jeu.bridge.vm.run('CDReprise.project().calendarToday');
    const notice = jeu.call('snapshot').meta.autosave?.notice ?? null;
    jeu.call('next_season', { confirmed: true });
    assert.equal(jeu.bridge.vm.run('S.season'), 2);
    return { fin, notice, date: dateReprise(jeu), habituelle: jeu.bridge.vm.run('CDReprise.project().club.habitual') };
  } finally { jeu.fermer(); }
}

test('Monde : ancienne sauvegarde sans journal, date habituelle passée', () => {
  const r = saisonSuivante(sauvegardeFinDeSaison());
  assert.equal(r.fin, '2027-07-05');
  assert.equal(r.notice, null, 'aucun journal rejoué');
  assert.equal(r.habituelle, '2027-06-21');
  assert.ok(r.date >= r.fin, `la reprise ne remonte pas avant le jour de fin de saison (${r.date})`);
  assert.equal(r.date, '2027-07-05', 'premier lundi encore possible');
});

test('Monde : journal de la base « date habituelle » rejoué à l’identique', () => {
  const r = saisonSuivante(sauvegardeFinDeSaison({ habitual: true }));
  assert.equal(r.notice?.replayed, 1, r.notice?.text);
  assert.equal(r.notice.alert, false, r.notice.text);
  assert.equal(r.date, '2027-06-21', 'le choix journalisé se rejoue comme dans la base');
});
