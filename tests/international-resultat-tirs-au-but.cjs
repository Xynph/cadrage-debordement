'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const callups = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');

const lire = nom => fs.readFileSync(path.join(__dirname, '../native/godot/ui', nom + '.gd'), 'utf8').replace(/\r\n/g, '\n');
const agenda = lire('agenda_calendrier');
const fiche = lire('selections_nation');

// Exécute les expressions de la fonction de verdict lues dans le GDScript.
// La traduction couvre uniquement ses variables, ses accès au dictionnaire et ses conditions.
function expression(source) {
  const choix = /^("[^"]*") if (.+?) else (.+)$/.exec(source);
  if (choix) return `(${choix[2]} ? ${choix[1]} : ${expression(choix[3])})`;
  return source.replace(/\bint\(/g, 'Number(')
    .replace(/\.get\(([^,()]+),/g, (_, cle) => `.get(${expression(cle)},`);
}

function instruction(source) {
  const variable = /^var (\w+)\s*(?::(?: [^=]+)?)?= (.+)$/.exec(source);
  if (variable) return `const ${variable[1]} = ${expression(variable[2])};`;
  const retour = /^return (.+)$/.exec(source);
  if (retour) return `return ${expression(retour[1])};`;
  const condition = /^if (.+?): (return .+)$/.exec(source);
  if (condition) return `if (${condition[1]}) ${instruction(condition[2])}`;
  assert.fail('Instruction non prise en charge : ' + source);
}

function verdictAgenda() {
  const corps = /^static func _code_nation\([^\n]+\n((?:\t[^\n]+\n)+)/m.exec(agenda)?.[1];
  assert.ok(corps, 'Le calcul du verdict national est présent');
  const evaluer = new Function('res', 'domicile', 'nation', corps.trim().split('\n').map(ligne => instruction(ligne.trim())).join('\n'));
  return (match, nation) => evaluer({
    get: (cle, defaut = null) => match.result[cle] ?? defaut,
  }, match.homeId === nation, nation);
}

test('La demi-finale à 40–40 donne une victoire et une défaite, le vrai nul reste un nul', () => {
  const jeu = Monde.ouvrir({ seed: 13, testVm: true, simulation: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 102, nationalRole: 'nation', nation: 'ENG' });
    const moteur = createInternationalCareer(competitions, callups, { players: {} });
    // Rejoue l'historique jusqu'au lendemain de la demi-finale et projette ce point d'arrêt dans la carrière Monde.
    jeu.bridge.vm.ctx.etatCoupe = JSON.stringify(moteur.initial('2027-11-06', 13));
    jeu.bridge.vm.run('S.national.career=JSON.parse(etatCoupe); delete globalThis.etatCoupe');
    const matchs = jeu.call('snapshot').international.editions.flatMap(edition => edition.fixtures);
    const demie = matchs.find(match => match.id === 'rugby-world-cup-2027-sf-1');
    assert.deepEqual([demie.homeId, demie.awayId], ['NZL', 'ENG']);
    assert.deepEqual([demie.result.home, demie.result.away, demie.result.winnerId, demie.result.decidedBy],
      [40, 40, 'ENG', 'kicking-competition']);
    const nul = matchs.find(match => match.id === 'nations-championship-2026-r2-5');
    assert.deepEqual([nul.result.home, nul.result.away, nul.result.winnerId], [31, 31, null]);
    const verdict = verdictAgenda();
    assert.deepEqual([verdict(demie, 'ENG'), verdict(demie, 'NZL'), verdict(nul, nul.homeId)],
      ['V', 'D', 'N'], 'Le score égal ne suffit pas à classer un match nul');
  } finally {
    jeu.fermer();
  }
});

test('Agenda, bilan et ligne de la fiche appliquent le même verdict', () => {
  assert.ok(/var code := _code_nation\(res, domicile, nation\) if joue and a_nous else ""/.test(agenda),
    'L’agenda transmet la nation au calcul du verdict');
  assert.ok(/static func lire\([\s\S]*?var lettre := Agenda\._code_nation\(res, domicile, id\)\s+if lettre == "V": bilan\.v \+= 1\s+elif lettre == "D": bilan\.d \+= 1\s+else: bilan\.n \+= 1/.test(fiche),
    'Le bilan compte le verdict');
  assert.ok(/static func _resultat\([\s\S]*?var lettre := Agenda\._code_nation\(res, domicile, str\(d\.id\)\)[\s\S]*?var pour := int\(res\.get\("home" if domicile else "away", 0\)\)\s+var contre := int\(res\.get\("away" if domicile else "home", 0\)\)\s+return _pastille\("%s %d – %d" % \[lettre, pour, contre\]/.test(fiche),
    'La fiche affiche le verdict avec le score du moteur, celui de la sélection d’abord (27/12/2026, comme l’agenda)');
});
