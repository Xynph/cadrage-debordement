'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { compileFunction } = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const racine = path.join(__dirname, '../native/godot/ui');
const lire = nom => fs.readFileSync(path.join(racine, nom + '.gd'), 'utf8');

function compilerPreparation() {
  const vue = lire('international_view');
  const corps = vue.match(/^static func preparer_lecture[^\n]*\n([\s\S]*?)(?=^\tif lecture\.get\("section"\))/m)?.[1];
  assert.ok(corps, 'La préparation de l’édition précède le filtre des disponibilités');
  const js = [];
  let niveau = 1;
  // Seul le préambule qui prépare la destination est exécuté, sans le rendu Godot.
  for (const ligne of corps.trimEnd().split(/\r?\n/)) {
    const prochain = ligne.match(/^\t*/)[0].length;
    while (niveau > prochain) {
      js.push('}');
      niveau--;
    }
    const instruction = ligne.trim()
      .replace(/\bvar (\w+): Dictionary = /g, 'const $1 = ')
      .replace(/\((\w+\.\w+) as Dictionary\)/g, '$1')
      .replace(/\b([\w.]+\.get\("edition"\)) is Dictionary/g, 'isDictionary($1)')
      .replace(/\band\b/g, '&&')
      .replace(/(\.get\("tables", \[\]\))\.is_empty\(\)/g, '$1.length === 0');
    const condition = instruction.match(/^if (.*?):(?: (.+))?$/);
    const boucle = instruction.match(/^for (\w+): Dictionary in (.+):$/);
    if (condition?.[2]) js.push(`if (${condition[1]}) ${condition[2]};`);
    else if (condition || boucle) {
      js.push(condition ? `if (${condition[1]}) {` : `for (const ${boucle[1]} of ${boucle[2]}) {`);
      niveau++;
    } else js.push(`${instruction};`);
  }
  while (niveau-- > 1) js.push('}');
  return compileFunction(js.join('\n'), ['app', 'lecture', 'str', 'isDictionary']);
}

function dictionnaire(donnees = {}) {
  return Object.assign({}, donnees, {
    get(cle, defaut) { return this[cle] ?? defaut; },
    duplicate() { return dictionnaire(this); },
  });
}

test('Monde : la pastille de l’Agenda affiche les rencontres d’une édition sans classement', () => {
  const jeu = ouvrir({ simulation: true, testVm: true });
  try {
    const model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'JPN' });
    const { editions, nation } = model.international;
    const proposeUneRencontre = e => e.fixtures.some(f => f.homeId === nation || f.awayId === nation);
    const sansClassement = editions.find(e => !e.tables?.length && proposeUneRencontre(e));
    const avecClassement = editions.find(e => e.tables?.length && proposeUneRencontre(e));
    assert.ok(sansClassement && avecClassement, 'La carrière fournit deux cibles d’Agenda différentes');
    const source = lire('agenda_calendrier');
    const clic = source.match(/Visuel\._pilule\("Compétition", r\.couleur, func\(\):\r?\n([\s\S]*?), "AgendaDetailCompetition", "trophy", 20\)/u);
    assert.ok(clic, 'La pastille est connectée au détail du match');
    const cliquer = compileFunction(clic[1].replace(/\bvar (\w+): Dictionary = /g, 'const $1 = '), ['app', 'r', '_fermer', '_iv']);
    const preparer = compilerPreparation();
    assert.match(lire('navigation_controller'), /"menu":[\s\S]*?preparer_lecture\(app, target\)/);
    const isDictionary = d => !!d && typeof d === 'object' && !Array.isArray(d);
    const cas = [[sansClassement, 0, 1], [sansClassement, 2, 1], [avecClassement, 0, 0], [avecClassement, 1, 1]];
    for (const [edition, modeMemorise, attendu] of cas) {
      const app = {
        model: dictionnaire({ international: dictionnaire({ editions: editions.map(dictionnaire) }) }),
        management_ui: dictionnaire({ international_editions: dictionnaire({ mode: modeMemorise }) }),
        navigation_controller: { open_entity: cible => preparer(app, dictionnaire({ ...cible, edition: dictionnaire(cible.edition) }), String, isDictionary) },
      };
      cliquer(app, { edition }, () => {}, () => ({ _edition_year: e => e.year }));
      const lecture = app.management_ui.international_editions;
      assert.equal(lecture.edition, edition.id);
      assert.equal(lecture.mode, attendu, edition.id);
    }
    // Le mode 1 (« Rencontres ») ouvre la liste des rencontres de l’édition.
    assert.match(lire('international_view'), /if mode == 1:[\s\S]*?load\("res:\/\/ui\/selections_rencontres\.gd"\)\.vue\(app, view, current,/);
    assert.match(lire('selections_rencontres'), /for f: Dictionary in edition\.get\("fixtures", \[\]\):/);
  } finally {
    jeu.fermer();
  }
});
