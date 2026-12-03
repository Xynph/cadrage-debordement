'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const ui = file => fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08', file), 'utf8');

test('Le Bureau annonce samedi au survol du compte à rebours à J-2', () => {
  const jeu = ouvrir({ rapide: true, testVm: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 102 });
    jeu.bridge.vm.run(`{
      const fixture = S.worldMode.fixtures.find(f => f.homeId === S.club || f.awayId === S.club);
      S.round = fixture.week;
      S.worldMode.day = 3;
    }`);
    const model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, '2026-09-17');
    const date = model.next?.date;
    assert.equal(date, '2026-09-19');

    const affiche = ui('office_affiche.gd');
    assert.match(affiche, /jx\.tooltip_text = compte_a_rebours\(app, next\)/);
    const calcul = affiche.match(/^static func compte_a_rebours\([^\r\n]+\r?\n((?:\t[^\r\n]*\r?\n)+)/m)?.[1];
    assert.ok(calcul, 'Calcul de l’info-bulle trouvé dans le Bureau');
    const expression = calcul.match(/^\s*var nom: String = (.+)$/m)?.[1];
    assert.ok(expression, 'Expression qui fournit le jour annoncé');
    const JOURS = JSON.parse(ui('office_socle.gd').match(/^const JOURS := (.+)$/m)[1]);

    // Exécute l’expression de production. L’API Time de Godot omet weekday si le second argument vaut false.
    const Time = {
      get_datetime_dict_from_datetime_string(iso, calculerJour) {
        const valeurs = calculerJour ? { weekday: new Date(iso).getUTCDay() } : {};
        return { get: (cle, defaut) => valeurs[cle] ?? defaut };
      },
      get_datetime_dict_from_unix_time(secondes) {
        return { weekday: new Date(secondes * 1000).getUTCDay() };
      },
    };
    const arrivee = Date.parse(date) / 1000;
    const jourAnnonce = vm.runInNewContext(expression, { date, arrivee, JOURS, Time, int: Math.trunc });
    assert.equal(jourAnnonce, 'SAMEDI');
  } finally {
    jeu.fermer();
  }
});
