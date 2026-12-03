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
function compteur(availability, id) {
  const expression = chiffres.match(/^\tvar n(?:: int =| :=) (.+)$/m)[1]
    .replace('.size()', '.length')
    .replace('func(p: Dictionary): return ', '(p) => ');
  function dictionnaire(data) {
    return { get: (cle, defaut) => {
      const valeur = data[cle] ?? defaut;
      return valeur && typeof valeur === 'object' && !Array.isArray(valeur) ? dictionnaire(valeur) : valeur;
    } };
  }
  return vm.runInNewContext(expression, {
    d: { id }, disponibilites: dictionnaire(availability),
    absents: availability.players.map(dictionnaire), str: String, int: Number,
  });
}

test('la tuile compte les joueurs du club confirmés une seule fois par nation', async t => {
  const jeu = ouvrir({ seed: 13, testVm: true, simulation: true });
  try {
    for (const role of ['dual', 'nation']) {
      await t.test(role === 'dual' ? 'club et sélection' : 'sélection seule', () => {
        jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: role, nation: 'FRA' });
        const moteur = jeu.bridge.vm;
        // Garde le contrôle du rassemblement de la sélection sur la projection naturelle.
        moteur.run('S.national.career.date = "2027-02-06"');
        const { international: rassemblement } = jeu.call('snapshot');
        assert.ok(rassemblement.squad.length > 23, 'la sélection est bien rassemblée');
        const absences = rassemblement.availability.players;
        const absentsFrance = absences.filter(p => p.nation === 'FRA');
        if (role === 'dual') {
          assert.ok(absentsFrance.length > 0 && absentsFrance.length < rassemblement.squad.length);
          assert.ok(absences.some(p => p.nation !== 'FRA'), 'le club libère aussi des joueurs pour d’autres nations');
        } else {
          assert.equal(absences.length, 0, 'aucun club dirigé');
        }

        const [joueursDuClub, autreClub] = JSON.parse(moteur.run(
          'JSON.stringify([S.clubs.find(c => c.id === 0).players.map(p => p.id), S.clubs.find(c => c.id !== 0).players[0].id])',
        ));
        const [francais, anglais] = joueursDuClub;
        const idsClub = new Set(joueursDuClub);
        // Convocations confirmées le dimanche, avant la libération par le club.
        const france = { nation: 'FRA', competitionId: 'six-nations-2027', from: '2027-01-31', through: '2027-02-07', playerIds: [francais, autreClub] };
        const camps = [
          france,
          { ...france, competitionId: 'nations-championship-2027', playerIds: [francais] },
          { ...france, nation: 'ENG', playerIds: [anglais] },
        ];
        moteur.run(`S.national.career.date = ${JSON.stringify(france.from)}; S.national.career.callups = ${JSON.stringify(camps)}`);
        const { international: { role: roleAffiche, availability, callups } } = jeu.call('snapshot');
        const clubDirige = role === 'dual';
        assert.equal(roleAffiche, role);
        assert.equal(availability.clubManaged, clubDirige);
        const campsFrance = callups.filter(camp => camp.nation === 'FRA');
        assert.equal(campsFrance.filter(camp => camp.playerIds.includes(francais)).length, 2);
        assert.ok(campsFrance.some(camp => camp.playerIds.includes(autreClub)));
        if (clubDirige) {
          assert.ok(callups.some(camp => camp.nation === 'ENG' && camp.playerIds.includes(anglais)));
          assert.equal(availability.players.some(p => p.id === francais), false, 'le joueur convoqué par la France est encore au club');
        } else {
          assert.equal(availability.players.length, 0, 'aucun club dirigé');
        }
        assert.equal(compteur(availability, 'FRA'), clubDirige ? 1 : 0, 'joueur français unique du club');
        const convoquesAngleterre = new Set(callups.filter(camp => camp.nation === 'ENG')
          .flatMap(camp => camp.playerIds).filter(id => idsClub.has(id)));
        assert.equal(compteur(availability, 'ENG'), clubDirige ? convoquesAngleterre.size : 0, 'joueurs uniques du club convoqués par l’Angleterre');
        assert.equal(compteur(availability, 'ZZZ'), 0, 'aucune convocation confirmée pour cette nation');
      });
    }
    assert.match(chiffres, /var disponibilites: Dictionary = load\("res:\/\/ui\/international_availability\.gd"\)\.data\(app\.model\)/);
    assert.match(chiffres, /if n > 0 and not disponibilites\.is_empty\(\): voir_convoques = func\(\): _ouvrir_disponibilites\(app, str\(d\.id\)\)/);
  } finally {
    jeu.fermer();
  }
});
