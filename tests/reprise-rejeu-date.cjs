'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const journal = require('../native/engine/action-journal.cjs');

test('Monde : le journal conserve la durée validée à la fin de saison', async t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-date-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie');
  const copie = path.join(racine, 'coupure');
  const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois',
    mandatoryPress: false, internationalCareer: false };
  const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
  let jeu = ouvrir({ ...options, dataDir: partie });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    terminerCalendrier(jeu.bridge.vm);
    jeu.call('save');
    fs.mkdirSync(path.dirname(profil(copie)), { recursive: true });
    fs.copyFileSync(profil(partie), profil(copie));
    jeu.call('reprise_choose', { date: '2027-07-12' });
    assert.equal(jeu.bridge.vm.run('S.reprise.choice'), 7);
    const lignes = fs.readFileSync(path.join(path.dirname(profil(partie)), journal.FILE), 'utf8').trim().split('\n');
    const action = JSON.parse(lignes.at(-1));
    assert.equal(action.c, 'reprise_choose');
    // Ancien premier match le 25 septembre 2026 : lundi 21 septembre + 364 jours.
    const ancienne = date => ({ c: action.c, p: { date }, k: action.k, s: action.s, e: action.e, w: action.w });
    const aout = ancienne('2027-08-02'), juillet = ancienne('2027-07-12');
    for (const [nom, entree, semaines] of [['ancien 2 août', aout, 7], ['ancien 12 juillet', juillet, 10], ['nouveau 12 juillet', action, 7]]) {
      await t.test(nom, () => {
        if (entree === action) assert.equal(entree.repriseWeeks, semaines, 'durée validée dans la ligne publiée');
        const choix = jeu.bridge.vm.run(`nativeSystems.domain('reprise').execute('reprise_choose',${JSON.stringify(entree.p)},${JSON.stringify(entree)}).reprise.choice`);
        assert.equal(choix, semaines);
        assert.equal(jeu.bridge.vm.run('S.reprise.choice'), semaines, 'durée inscrite dans la carrière');
      });
    }
    // Une coupure, un seul rechargement complet des trois décisions. La dernière date
    // est ambiguë : la relire comme une nouvelle commande donnerait 7 semaines.
    journal.createJournal(path.dirname(profil(copie))).reset(JSON.parse(lignes[0]).base, [action, aout, juillet]);
  } finally { jeu.fermer(); jeu = null; }
  const reprise = ouvrir({ ...options, dataDir: copie });
  try {
    const notice = reprise.call('snapshot').meta.autosave.notice;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, 3);
    assert.equal(reprise.bridge.vm.run('S.reprise.choice'), 10);
  } finally { reprise.fermer(); }
});
