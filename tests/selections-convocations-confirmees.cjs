'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const { runInNewContext } = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const source = fs.readFileSync(path.join(__dirname, '../native/godot/ui/selections_nation.gd'), 'utf8');
const chiffres = source.split('static func _chiffres(')[1];

// Rejoue l'expression du compteur sur la projection du moteur. Le clic est vérifié dans Godot.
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
  return runInNewContext(expression, { d: { id }, disponibilites: dictionnaire(availability),
    absents: availability.players.map(dictionnaire), str: String, int: Number });
}

test('Monde : la fiche compte les convocations confirmées avant le départ et une fois par joueur', () => {
  const jeu = ouvrir({ testVm: true, simulation: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'dual', nation: 'FRA' });
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
    const [joueur, autre] = JSON.parse(vm.run('JSON.stringify([S.lineup[1], S.clubs.find(club => club.id !== S.club).players[0].id])'));
    const dimanche = '2027-01-31';
    vm.run(`S.national.career.date = ${JSON.stringify(dimanche)}`);
    const fenetre = jeu.call('snapshot').international.availability.nationWindows.FRA;
    assert.equal(fenetre.from, dimanche);
    const camp = { nation: 'FRA', competitionId: fenetre.competitionId, from: fenetre.from, through: fenetre.through, playerIds: [joueur, autre] };
    const double = { ...camp, competitionId: 'nations-championship-2027', playerIds: [joueur] };
    vm.run(`S.national.career.callups = ${JSON.stringify([camp, double])}`);
    const { availability, callups } = jeu.call('snapshot').international;
    assert.equal(availability.clubManaged, true);
    assert.equal(callups.filter(c => c.nation === 'FRA' && c.playerIds.includes(joueur)).length, 2);
    assert.equal(availability.players.some(p => p.id === joueur), false, 'encore disponible pour le club');
    assert.equal(compteur(availability, 'FRA'), 1, 'un joueur convoqué malgré deux convocations et aucun absent');
    assert.match(chiffres, /if n > 0 and not disponibilites\.is_empty\(\): voir_convoques = func\(\): _ouvrir_disponibilites\(app, str\(d\.id\)\)/);
    assert.match(source, /"section": "availability", "nation": nid/);

    jeu.call('new_career', { mode: 'world-champ', club: 0, nationalRole: 'nation', nation: 'FRA' });
    vm.run(`S.national.career.date = ${JSON.stringify(dimanche)}; S.national.career.callups = ${JSON.stringify([camp])}`);
    const sansClub = jeu.call('snapshot').international.availability;
    assert.equal(sansClub.clubManaged, false);
    assert.equal(compteur(sansClub, 'FRA'), 0);
  } finally {
    jeu.fermer();
  }
});
