'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { compileFunction } = require('node:vm');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const racine = path.join(__dirname, '../native/godot');
const lire = nom => fs.readFileSync(path.join(racine, nom), 'utf8');

function compilerGarde(source) {
  const corps = source.match(/^func _blocked\([^\n]*\n((?:\t[^\n]*\n)+)/m)?.[1];
  assert.ok(corps, 'Le contrôleur expose la garde de navigation');
  // Exécute les conditions lues dans le jeu sur une coque et une fenêtre simulées.
  const js = corps.trimEnd()
    .replace(/\bvar (\w+): bool = /g, 'const $1 = ')
    .replace(/\band\b/g, '&&')
    .replace(/\bor\b/g, '||')
    .replace(/\bnot\s+/g, '!')
    .replace(/app\.last_error\.is_empty\(\)/g, '(app.last_error.length === 0)')
    .replace(/app\.actions_obligatoires\(\)\.is_empty\(\)/g, '(app.actions_obligatoires().length === 0)')
    .replace(/^\t+if (.*): return (.*)$/gm, 'if ($1) return $2;')
    .replace(/^\tif (.*):[\s\S]*?(?=^\treturn)/m, bloc => bloc
      .replace(/^\tif (.*):\r?\n/, 'if ($1) {\n') + '}\n');
  return compileFunction(js, ['app', 'ignore', 'save_shortcut', 'lecture_selections', 'is_instance_valid', '_has_popup']);
}

test('Monde : après un refus acquitté, les raccourcis des Sélections répondent et les blocages actifs restent prioritaires', () => {
  const jeu = ouvrir({ simulation: true, testVm: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'JPN' });
    const refus = jeu.brut('advance_day', { fromDate: '2000-01-01' });
    assert.equal(refus.ok, false, 'Une avance datée d’une autre journée est refusée');
    assert.ok(refus.error);
    const contrôleur = lire('ui/navigation_controller.gd');
    const garde = compilerGarde(contrôleur);
    let fenêtre = true;
    let acquitté = false;
    let stockage = false;
    const app = {
      last_error: refus.error,
      last_command: 'advance_day',
      get_meta: cle => cle === 'refus_acquitte' && acquitté,
      _storage_has_error: () => stockage,
      actions_obligatoires: () => [],
      contextual_director: { active_meeting: () => false, match_immersed: () => false },
    };
    const bloqué = (lecture = true) => garde(app, null, false, lecture, Boolean, () => fenêtre);
    assert.equal(bloqué(), true, 'Le refus visible conserve la main');
    fenêtre = false;
    assert.equal(bloqué(), true, 'Un refus jamais acquitté reste bloquant');
    acquitté = true;
    assert.equal(bloqué(), false, 'Le refus récupérable acquitté ne bloque plus le clic vers les Sélections');
    assert.equal(bloqué(false), true, 'Les autres commandes de navigation conservent leur garde');
    fenêtre = true;
    assert.equal(bloqué(), true, 'Une autre fenêtre ouverte conserve la main');
    fenêtre = false;
    for (const champ of ['waiting', 'closing', 'connection_error']) {
      app[champ] = true;
      assert.equal(bloqué(), true, champ);
      app[champ] = false;
    }
    stockage = true;
    assert.equal(bloqué(), true, 'Une erreur de stockage reste bloquante');
    stockage = false;
    app.actions_obligatoires = () => [{}];
    assert.equal(bloqué(), true, 'Une action obligatoire en attente reste bloquante');
    app.actions_obligatoires = () => [];
    app.contextual_director.active_meeting = () => true;
    assert.equal(bloqué(), true, 'Un rendez-vous obligatoire reste bloquant');
    app.contextual_director.active_meeting = () => false;
    app.contextual_director.match_immersed = () => true;
    assert.equal(bloqué(), true, 'Un match en cours conserve la main');

    assert.match(contrôleur, /var lecture_selections[^\n]*"menu"[^\n]*"Sélections"[^\n]*"editions"[\s\S]*?if _blocked\(source, false, lecture_selections\):/);
    const moteur = lire('main_moteur.gd');
    assert.match(moteur, /d\.confirmed\.connect\(acquitter\)/);
    assert.match(moteur, /d\.canceled\.connect\(acquitter\)/);
    assert.match(moteur, /m\.set_meta\("refus_acquitte", false\)\r?\n\tm\.last_error = message/);
  } finally {
    jeu.fermer();
  }
});
