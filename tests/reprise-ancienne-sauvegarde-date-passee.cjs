'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const journal = require('../native/engine/action-journal.cjs');

// Club 31 (Monde) : fin de saison le 5 juillet 2027, date habituelle de reprise le 21 juin 2027, déjà passée.
const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const dateReprise = jeu => jeu.bridge.vm.run('CDReprise.project().club.date');

// Carrière en fin de saison, telle que l'écrivait la base : aucune décision de reprise, aucun champ ajouté
// par le lot. Retourne le dossier d'une partie sauvegardée et, pour le journal, la ligne de commande de la base.
function sauvegardeFinDeSaison(racine, nom, decision) {
  const partie = path.join(racine, nom);
  const jeu = ouvrir({ ...options, dataDir: partie });
  let ligne = null;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 31, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    jeu.call('save');
    assert.equal(jeu.bridge.vm.run('S.phase'), 'ended');
    assert.equal(jeu.bridge.vm.run('S.reprise.choice'), null, 'aucune décision de reprise dans la sauvegarde');
    if (decision) {
      const copie = path.join(racine, nom + '-sans-journal');
      fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
      fs.copyFileSync(profil(partie), profil(copie));
      jeu.call('reprise_choose', decision);
      const lignes = fs.readFileSync(path.join(path.dirname(profil(partie)), journal.FILE), 'utf8').trim().split('\n');
      const ecrite = JSON.parse(lignes.at(-1));
      // La base notait la commande sans durée : on retire les champs que le lot ajoute à la ligne.
      delete ecrite.repriseWeeks; delete ecrite.repriseHabitual;
      assert.deepEqual(ecrite.p, decision);
      journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, [ecrite]);
      return copie;
    }
  } finally { jeu.fermer(); }
  return partie;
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

test('Monde : ancienne sauvegarde sans journal, date habituelle passée', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancienne-date-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const r = saisonSuivante(sauvegardeFinDeSaison(racine, 'partie'));
  assert.equal(r.fin, '2027-07-05');
  assert.equal(r.notice, null, 'aucun journal rejoué');
  assert.equal(r.habituelle, '2027-06-21');
  assert.ok(r.date >= r.fin, `la reprise ne remonte pas avant le jour de fin de saison (${r.date})`);
  assert.equal(r.date, '2027-07-05', 'premier lundi encore possible');
});

test('Monde : journal de la base « date habituelle » rejoué à l’identique', t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ancien-journal-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const r = saisonSuivante(sauvegardeFinDeSaison(racine, 'partie', { habitual: true }));
  assert.equal(r.notice?.replayed, 1, r.notice?.text);
  assert.equal(r.notice.alert, false, r.notice.text);
  assert.equal(r.date, '2027-06-21', 'le choix journalisé se rejoue comme dans la base');
});
