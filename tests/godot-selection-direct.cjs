'use strict';
// Match de la sélection joué en direct avec les écrans du club (double poste, 11/12/2026) : jour double préparé côté Node
// (club 102, graine 4242, Japon ; le 12/09/2026 le club joue un amical, le Japon la demi-finale contre les États-Unis),
// puis le vrai jeu Godot en vrais clics (tests/godot-selection-direct.gd) : « Jouer » grisé tant que le club n'a pas joué,
// club d'abord, « Continuer » → feuille de la sélection (glisser-déposer), avant-match, « Moi », direct, après-match,
// Réception et compte rendu ; puis, sur une copie du même jour, « Le staff s’en charge » (coup d’envoi délégué, match joué, compte rendu complet).
// CD_SELECTION_DIRECT_CAPTURES=<dossier> : lancement fenêtré (bureau caché) et captures 1280×720 et 2560×1440.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test, after } = require('node:test');
const F = require('./helpers/feuille-selection-commun.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { couper } = require('./helpers/effets-simules.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const captures = process.env.CD_SELECTION_DIRECT_CAPTURES || '';
const JOUR = '2026-09-12';
let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Jusqu'au jour double (même parcours que tests/selection-direct.cjs) : matchs du club délégués, amicaux laissés au
// staff, sélection d'avant confiée au staff. Le jour double s'ouvre avec l'amical du club encore à jouer.
function jourDouble(base) {
  const { jeu, nation } = F.selectionneur('dual', 'staff', { dataDir: base });
  try {
    assert.equal(nation, 'JPN');
    let model = jeu.regler(jeu.call('snapshot'));
    for (let n = 0; n < 200 && model.meta.calendarToday < JOUR; n++) {
      model = jeu.regler(model);
      const cur = model.international?.currentManagedFixture;
      if (cur) { model = jeu.regler(jeu.call('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id })); continue; }
      const amical = model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical';
      if (!amical && model.meta.calendarCadence?.matchReady && model.next) { model = jeu.regler(M.jouerLeMatch(jeu, model)); continue; }
      const r = amical ? null : jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      model = jeu.regler(r?.ok ? r.model : jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    }
    assert.equal(model.meta.calendarToday, JOUR);
    assert.equal(model.next?.competitionId, 'amical', 'le club d’abord');
    jeu.call('save');
  } finally { jeu.bridge.close(); }
}

function lancer(profil, variante) {
  const resultat = spawnSync(godot, [
    ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.join(__dirname, 'godot-selection-direct.gd'),
  ], {
    windowsHide: true, encoding: 'utf8', timeout: 1100000, maxBuffer: 64 * 1024 * 1024,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath,
      CD_GODOT_DATA_DIR: profil, CD_SELECTION_DIRECT_VARIANTE: variante, CD_MATCH_TEMPS_FORTS_VITESSE: '4',
      CD_HARNAIS_COURRIER_LU: process.env.CD_HARNAIS_COURRIER_LU ?? '1' },
  });
  const journal = (resultat.stdout || '') + (resultat.stderr || '');
  console.log(journal.split('\n').filter(l => /contrôles|FAIL|ERROR|DIAG|Parcours/.test(l)).join('\n'));
  if (resultat.error) throw resultat.error;
  assert.equal(resultat.status, 0, journal.slice(-6000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
  assert.match(journal, /SELECTION EN DIRECT \(\w+\) : \d+ contrôles ; 0 échec/);
}

test('Match de la sélection joué avec les écrans du club : feuille, avant-match, direct, après-match, Réception ; le staff s’en charge', { skip: !godot && 'SDK Godot requis', timeout: 2400000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-selection-direct-godot-'));
  const base = path.join(racine, 'base');
  jourDouble(base);
  if (captures) fs.mkdirSync(captures, { recursive: true });
  const staff = path.join(racine, 'staff');
  couper(base, staff);
  lancer(base, 'moi');
  lancer(staff, 'staff');
});
