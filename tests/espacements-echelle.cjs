'use strict';
// Échelle d'espacements du jeu (oui de Léo, 25/12/2026) : aucun nouvel écart hors de native/godot/ui/espacements.gd dans les
// écrans. Une valeur voulue s'ajoute à EXCEPTIONS avec sa raison ; une exception devenue inutile se retire.
// Ne lit que les séparations de conteneurs, marges intérieures et constantes GAP, ECART, MARGE… : pas les positions dessinées à la main.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path');
const { echelle, horsEchelle, ecarts, fichiers, jeu } = require('../scripts/espacements.cjs');

const DIRECT = 'tailles du direct choisies par Léo';
const TEMPS_FORTS = 'temps forts : tailles du direct choisies par Léo, écran repris par un autre chantier';
const PRESAISON = 'Entraînement et La reprise : écrans pris par le programme de pré-saison';
// fichier → [valeurs hors échelle, triées, raison]
const EXCEPTIONS = {
  'ui/contextual/live_view_bandeau.gd': [[9, 10, 10, 14, 14, 18], DIRECT],
  'ui/contextual/live_view_menu.gd': [[18], DIRECT],
  'ui/contextual/live_view_plaques.gd': [[7, 7], DIRECT],
  'ui/contextual/match_multiplex_b.gd': [[10, 10, 14, 14, 14, 14, 14, 18, 18, 20], DIRECT],
  'ui/contextual/match_pause_barre.gd': [[14], DIRECT],
  'ui/contextual/match_reglages.gd': [[5, 5, 10, 14, 20, 30, 30], DIRECT],
  'ui/contextual/match_temps_forts_bandeau.gd': [[18, 20, 30], TEMPS_FORTS],
  'ui/contextual/match_temps_forts_moments.gd': [[3, 14, 14], TEMPS_FORTS],
  'ui/contextual/training_view.gd': [[10], PRESAISON],
  'ui/contextual/training_visuels.gd': [[5, 5, 10], PRESAISON],
  'ui/immersive08/tests_physiques.gd': [[20], PRESAISON],
  'ui/immersive08/training_calendrier.gd': [[22], PRESAISON],
  'ui/immersive08/training_group_plans.gd': [[14], PRESAISON],
  'ui/reprise_ecran.gd': [[10], PRESAISON],
  'ui/reprise_view.gd': [[18], PRESAISON],
  'ui/semaine_defile.gd': [[3, 5, 7, 9, 9], PRESAISON],
};

test('l’échelle est celle validée', () => {
  assert.deepEqual(echelle(), [2, 4, 6, 8, 12, 16, 24, 32]);
});

test('le relevé lit les formes d’écriture du projet', () => {
  const lu = t => ecarts(t).map(e => e.valeur);
  assert.deepEqual(lu('ligne.add_theme_constant_override("separation", C.px(10))'), [10]);
  assert.deepEqual(lu('m.add_theme_constant_override("margin_" + cote, 14)'), [14]);
  assert.deepEqual(lu('s.content_margin_left = px(18); s.content_margin_right = 7.0'), [18, 7]);
  assert.deepEqual(lu('col.add_theme_constant_override("separation", C.px(8 if serre else 18))'), [8, 18]);
  assert.deepEqual(lu('r.add_theme_constant_override("separation", Identite._ri(.5))'), [8]);
  assert.deepEqual(lu('const GAP := 14.0'), [14]);
  assert.deepEqual(lu('# separation", 9)\nvar x := 9'), []);
  assert.equal(horsEchelle('s.content_margin_top = 1\ns.content_margin_top = 34\ns.content_margin_top = 9').length, 1);
});

test('aucun écart hors échelle dans les écrans', () => {
  const nouveaux = [], perimees = [];
  for (const f of fichiers()) {
    const trouves = horsEchelle(fs.readFileSync(path.join(jeu, f), 'utf8'));
    const reste = [...(EXCEPTIONS[f]?.[0] ?? [])];
    for (const e of trouves) {
      const i = reste.indexOf(e.valeur);
      if (i >= 0) reste.splice(i, 1);
      else nouveaux.push(`${f}:${e.ligne} : ${e.brut}`);
    }
    if (reste.length) perimees.push(`${f} : ${reste.join(', ')}`);
  }
  for (const f of Object.keys(EXCEPTIONS)) if (!fs.existsSync(path.join(jeu, f))) perimees.push(`${f} : fichier absent`);
  assert.deepEqual(nouveaux, [], `écart hors échelle (${echelle().join(', ')}) : prendre une valeur de ui/espacements.gd`);
  assert.deepEqual(perimees, [], 'exception devenue inutile : la retirer');
});
