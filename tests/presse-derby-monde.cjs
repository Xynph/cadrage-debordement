'use strict';
// Derby (carrière Monde, world-champ, club 5, cadence journalière comme dans le jeu). Depuis le 29/11/2026 il n'y a plus de
// conférence de presse : ni rentrée, ni après-match, ni conférence « Derby » deux jours avant. Ce qui reste vérifié :
// aucune conférence ni invitation de presse tout au long de la saison jusqu'au derby, et le prochain match porte
// `next.derby` (tension) dans la projection envoyée à Godot.
// Rivalités semées par DERBYS (dist/rugby.js) : le club 5 reçoit ou rend visite à son rival (club 4) à la journée 13.
const test = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

test('Presse : aucune conférence avant le derby, le prochain match porte next.derby', { timeout: 900000 }, () => {
  const jeu = M.ouvrir();
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 5, start: 'premiers-clubs' });
    let derby = null, jours = 0;
    for (let j = 0; j < 400 && !derby; j++) {
      const press = model.clubLife.press;
      assert.equal(press.conference.available, false, 'aucune conférence (' + model.meta.calendarToday + ')');
      assert.deepEqual(press.invitations, [], 'aucune invitation de presse');
      if (model.next?.derby) { derby = model.next; break; }
      model = jeu.regler(model);
      if (model.meta.calendarCadence?.matchReady && model.next) {
        if (model.next.derby) { derby = model.next; break; }
        model = M.jouerLeMatch(jeu, model);
        continue;
      }
      assert.equal(model.meta.calendarCadence?.canAdvance, true, 'journée autorisée (' + model.meta.calendarToday + ')');
      model = jeu.call('advance_day', { fromDate: model.meta.calendarToday }); jours++;
    }
    assert.ok(derby, 'un derby est annoncé en 400 journées');
    assert.ok(derby.derby.tension >= 60, 'next.derby projeté (tension)');
    console.log('derby annoncé après', jours, 'jours :', JSON.stringify(derby.derby));
  } finally { jeu.fermer(); }
});
