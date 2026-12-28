'use strict';
// Montée du moral freinée près de 100 (Léo, 28/12/2026, marque de journal `plafondMoral`), carrière Monde : un gain compte de moins
// en moins au-delà de 80, les baisses restent entières, une commande du jeu passe par le frein, un ancien journal garde l'ancien calcul.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, seed: 7 });
after(() => jeu.fermer());
const run = code => jeu.bridge.vm.run(code);
const freine = (a, b) => run(`nativeSystems.domain('moralVestiaire').freine(${a},${b})`);
M.creer(jeu, 29);

test('en dessous de 80 rien ne change ; au-dessus, plus le moral est haut, moins le gain compte', () => {
  assert.equal(freine(60, 68), 68);
  assert.equal(freine(72, 80), 80);
  const gains = [80, 85, 90, 95].map(m => freine(m, m + 5) - m);
  assert.deepEqual(gains, [...gains].sort((a, b) => b - a));
  assert.ok(gains[0] >= 4 && gains[3] <= 1, 'gains de 5 points : ' + gains);
});

test('100 reste rare : des petits gains répétés ne l’atteignent pas', () => {
  let m = 75;
  for (let i = 0; i < 100; i++) m = freine(m, Math.min(100, m + 4));
  assert.ok(m >= 90 && m < 100, 'après cent gains de 4 : ' + m);
  assert.ok(freine(99, 100) < 100);
});

test('les baisses restent entières', () => {
  assert.equal(freine(100, 93), 93);
  assert.equal(freine(90, 70), 70);
  assert.equal(freine(88, 88), 88);
});

test('une commande du jeu passe par le frein ; une carrière d’avant garde l’ancien calcul', () => {
  const conference = ancien => {
    run(`globalThis.nativeAncienPlafondMoral=${ancien};0`);
    const essai = ci => run(`(()=>{const d=nativeSystems.domain('moralVestiaire');S.morale=${ci};d.freiner(S.club,S.season,90);return S.morale;})()`);
    const out = essai(98);
    run('delete globalThis.nativeAncienPlafondMoral;0');
    return out;
  };
  assert.equal(conference(true), 98);
  assert.ok(conference(false) < 98);
  // Autre saison ou autre club : un moral repris n'est pas un gain.
  assert.equal(run(`(()=>{S.morale=98;nativeSystems.domain('moralVestiaire').freiner(S.club,S.season-1,75);return S.morale;})()`), 98);
});

test('conférence de presse réelle : moral freiné, et le bilan montre le même chiffre', () => {
  let model = jeu.reglerSaufPresse(M.creer(jeu, 29));
  for (let jour = 0; jour < 90 && !model.clubLife.press.conference.available; jour++) model = model.meta.calendarCadence?.matchReady && model.next ? M.jouerLeMatch(jeu, model) : jeu.reglerSaufPresse(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  const press = model.clubLife.press, c = press.conference;
  assert.ok(c.available, 'aucune conférence en 90 jours');
  const choix = c.questions.map(q => [...q.answers].sort((a, b) => b.effects.morale - a.effects.morale)[0]);
  const gain = choix.reduce((n, a) => n + a.effects.morale, 0);
  assert.ok(gain > 1, 'gain proposé : ' + gain);
  run('S.morale=92;0');
  model = jeu.call('press_conference', { context: press.context, answers: c.questions.map((q, i) => ({ questionId: q.id, answerId: choix[i].id })), ...(typeof c.invitationId === 'string' ? { invitationId: c.invitationId } : {}) });
  const moral = run('S.morale');
  assert.equal(moral, freine(92, Math.min(100, 92 + gain)));
  assert.ok(moral < Math.min(100, 92 + gain));
  assert.equal(model.clubLife.press.lastOutcome.after.morale, moral);
});
