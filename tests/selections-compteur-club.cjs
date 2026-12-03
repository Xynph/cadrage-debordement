'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/selections_nation.gd'), 'utf8');
const chiffres = source.split('static func _chiffres(')[1];

// Exécute uniquement l'expression GDScript du compteur avec des données moteur.
// Les appels et le rendu des contrôles restent à vérifier dans Godot.
function compteur(international, id) {
  const expression = chiffres.match(/^\tvar n(?:: int =| :=) (.+)$/m)[1]
    .replace(' as Array', '')
    .replace('.size()', '.length')
    .replace('func(p: Dictionary): return ', '(p) => ');
  const d = { id, convoques: international.callups.filter(camp => camp.nation === id).flatMap(camp => camp.players) };
  const absents = international.availability.players.map(p => ({ get: (name, fallback) => p[name] ?? fallback }));
  return vm.runInNewContext(expression, { d, absents, str: String });
}

test('la tuile de la fiche ne compte que les absents du club convoqués par cette nation', async t => {
  const jeu = ouvrir({ seed: 13, testVm: true, simulation: true });
  try {
    for (const role of ['dual', 'nation']) {
      await t.test(role === 'dual' ? 'club et sélection' : 'sélection seule', () => {
        jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: role, nation: 'FRA' });
        // Reproduit la projection à la date du rassemblement, sans simuler les mois de club.
        jeu.bridge.vm.run('S.national.career.date = "2027-02-06"');
        const { international } = jeu.call('snapshot');
        assert.equal(international.role, role);
        assert.ok(international.squad.length > 23, 'la sélection est bien rassemblée');
        const absences = international.availability.players;
        const france = absences.filter(p => p.nation === 'FRA');
        if (role === 'dual') {
          assert.ok(france.length > 0 && france.length < international.squad.length);
          assert.ok(absences.some(p => p.nation !== 'FRA'), 'le club libère aussi des joueurs pour d’autres nations');
        } else {
          assert.equal(absences.length, 0, 'aucun club dirigé');
        }
        assert.equal(compteur(international, 'FRA'), france.length, 'seuls les absents du club pour la France');
      });
    }
    assert.match(chiffres, /var disponibilites: Dictionary = load\("res:\/\/ui\/international_availability\.gd"\)\.data\(app\.model\)\s+var absents: Array = disponibilites\.get\("players", \[\]\)/);
    assert.match(chiffres, /if n > 0 and not disponibilites\.is_empty\(\): voir_convoques = func\(\): _ouvrir_disponibilites\(app, str\(d\.id\)\)/);
  } finally {
    jeu.fermer();
  }
});
