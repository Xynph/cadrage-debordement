'use strict';
// Conférence de presse d'arrivée (audit « débutant » du 28/12/2026) : annoncée à la création « dès ton premier jour »,
// elle est convoquée le premier jour (marque `presseArrivee`) ; « Continuer » ne repart pas sans elle. Sans la marque
// (carrières et suites d'avant), elle reste celle de la semaine du premier match officiel.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const nouvelle = jeu => jeu.call('new_career', { mode: 'world-champ', club: 0, start: 'premiers-clubs' });
const avancer = (jeu, model) => jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday, stops: {} });

test('premier jour : la conférence d’arrivée attend, puis « Continuer » repart', () => {
  const jeu = M.ouvrir({ testVm: true, presseArrivee: true });
  try {
    const model = jeu.reglerSaufPresse(nouvelle(jeu));
    const scene = model.clubLife.clubMeetings.scene;
    assert.equal(scene?.kind, 'press', 'conférence en attente le premier jour');
    const questions = model.clubLife.press.conference.questions.map(q => q.id);
    assert.ok(questions.length && questions.every(id => !/^carriere-(?!2-)/.test(id)), 'ni départ ni bilan le jour de l’arrivée : ' + questions.join(' '));
    const refus = avancer(jeu, model);
    assert.equal(refus.ok, false);
    assert.match(refus.error, /conf[ée]rence/i);
    assert.equal(refus.model ? refus.model.meta.calendarToday : model.meta.calendarToday, model.meta.calendarToday);
    const apres = jeu.regler(model);
    assert.ok(!apres.clubLife.clubMeetings.scene, 'conférence tenue');
    const suite = avancer(jeu, apres);
    assert.equal(suite.ok, true, suite.error);
    assert.ok(suite.model.meta.calendarToday > apres.meta.calendarToday);
  } finally { jeu.fermer(); }
});

test('sans la marque : aucune conférence le premier jour', () => {
  const jeu = M.ouvrir({ testVm: true });
  try {
    const model = jeu.reglerSaufPresse(nouvelle(jeu));
    assert.notEqual(model.clubLife.clubMeetings.scene?.kind, 'press');
  } finally { jeu.fermer(); }
});

test('sélectionneur sans club : aucune conférence du club', () => {
  const jeu = M.ouvrir({ testVm: true, presseArrivee: true });
  try {
    const model = jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'nation', nation: 'USA' });
    assert.notEqual(model.clubLife?.clubMeetings?.scene?.kind, 'press');
  } finally { jeu.fermer(); }
});

test('rouverte : la marque du journal rend la même conférence', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-presse-arrivee-'));
  const options = { dataDir, testVm: true, presseArrivee: true, journal: true, savePolicy: 'mois' };
  try {
    let jeu = M.ouvrir(options);
    const avant = nouvelle(jeu);
    assert.equal(avant.clubLife.press.invitations.filter(i => i.status === 'pending').length, 1);
    jeu.fermer();
    jeu = M.ouvrir({ ...options, presseArrivee: false });
    try {
      const apres = jeu.call('snapshot');
      assert.deepEqual(apres.clubLife.press.invitations, avant.clubLife.press.invitations);
    } finally { jeu.fermer(); }
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
});
