'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

test('Un lundi propre au calendrier de transition reste lisible dans un journal sans durée', () => {
  const jeu = ouvrir({ rapide: true, testVm: true, internationalCareer: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    const { vm } = jeu.bridge;
    vm.run("CDPreseason.open(S);CDReprise.handover(S);S.round=S.worldMode.week=CDWorldCareer.sizing(S).maxRound;S.phase='ended'");
    const payload = { date: '2027-06-14' };
    const ligne = { c: 'reprise_choose', p: payload };
    const rejouer = () => vm.run(`nativeSystems.domain('reprise').execute('reprise_choose',${JSON.stringify(payload)},${JSON.stringify(ligne)})`);
    // Lundi du premier match le 30 août (11 semaines), ou le 20 septembre sous l'ancien calcul
    // (14 semaines, hors des options). Le 14 juin identifie donc le calendrier sans ambiguïté.
    assert.doesNotThrow(rejouer);
    assert.equal(vm.run('S.reprise.choice'), 11);
    assert.throws(() => vm.run(`nativeSystems.execute('reprise_choose',${JSON.stringify(payload)})`), /non proposée/);
  } finally { jeu.fermer(); }
});

test('Le journal garde aussi la durée exacte d’une date habituelle en milieu de semaine', () => {
  const jeu = ouvrir({ testVm: true, leanModel: true, journal: true, savePolicy: 'mois', internationalCareer: false });
  try {
    const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 1, start: 'premiers-clubs' }));
    const club = model.clubLife.reprise.club;
    assert.equal(club.habitual, '2026-07-22');
    jeu.call('reprise_choose', { date: club.habitual });
    const fichier = path.join(jeu.dataDir, 'PrototypeGodot', FILE);
    const ligne = JSON.parse(fs.readFileSync(fichier, 'utf8').trim().split('\n').at(-1));
    const premier = new Date(club.firstMatch);
    const lundi = premier.getTime() - (premier.getUTCDay()+6)%7 * 86400000;
    assert.equal(ligne.repriseWeeks, (lundi-Date.parse(club.habitual))/604800000);
    assert.equal(ligne.c, 'reprise_choose');
    jeu.bridge.vm.run(`nativeSystems.domain('reprise').execute('reprise_choose',${JSON.stringify(ligne.p)},${JSON.stringify(ligne)})`);
    assert.equal(jeu.bridge.vm.run('S.reprise.choice'), null);
    assert.equal(jeu.call('snapshot').clubLife.reprise.club.date, club.habitual);
  } finally { jeu.fermer(); }
});
