'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const lire = fichier => fs.readFileSync(path.join(__dirname, '../native/godot/ui', fichier), 'utf8');

// Lecture statique des deux replis employés quand l'écho n'a pas de phaseLabel.
function libelle(table, phase) {
  const valeur = table.match(new RegExp(`"${phase}"\\s*:\\s*("[^"]+"|World\\.Club\\.phase_name\\("${phase}"\\))`))?.[1];
  if (!valeur || valeur.startsWith('"')) return valeur && JSON.parse(valeur);
  const source = lire('club_views.gd').match(/static func phase_name[^\n]*\r?\n\s*return (\{[^\n]+?\})\.get\(/);
  assert.ok(source, 'dictionnaire des libellés de compétition');
  return JSON.parse(source[1])[phase];
}

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
let echo;
try {
  creer(jeu, 58);
  assert.equal(jeu.bridge.vm.run('CDWorldCareer.edition(S).mode'), 'world-champ');
  echo = JSON.parse(jeu.bridge.vm.run(`
    const adversaire = S.worldMode.leagues.srp.members.find(id => id !== S.club);
    const resultat = {fixtureId:'srp:2027:elimination:m1', competitionId:'srp', phase:'elimination',
      week:40, round:40, season:S.season, pair:[S.club,adversaire], score:[21,14], winner:S.club};
    S.worldMode.week = S.round = resultat.week;
    S.history.push(resultat);
    worldRecordResult(resultat);
    JSON.stringify(nativeSystems.domain('clubWorld').project().events.find(e => e.fixtureId === resultat.fixtureId));
  `));
} finally {
  jeu.fermer();
}

assert.equal(echo.phase, 'elimination');
const rivalites = lire('immersive08/rivalry_canvas.gd');
const phases = rivalites.match(/^const PHASES := (\{[^\n]+\})/m);
const compact = lire('club_memory_view.gd').match(/event\.get\("phaseLabel", (\{[^\n]+?\})\.get\(event\.get\("phase", ""\), "([^"]+)"\)/);
assert.ok(phases && rivalites.includes('event.get("phaseLabel", PHASES.get(event.get("phase")'), 'repli affiché dans Rivalités');
assert.ok(compact, 'repli affiché dans le carnet compact');
const attendu = echo.phaseLabel ?? libelle(phases[1], echo.phase);
assert.equal(attendu, 'Match de barrage');
assert.equal(echo.phaseLabel ?? libelle(compact[1], echo.phase) ?? compact[2], attendu,
  'le carnet compact donne le même libellé de barrage que Rivalités');
console.log('Super Rugby Monde : même libellé « Match de barrage » dans les replis des deux vues.');
