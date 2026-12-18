'use strict';
// « Recherche ciblée » en fenêtre dessinée, carrière Monde, dans le vrai jeu (tests/godot-recherche-ciblee-ecran.gd).
// La carrière préparée a déjà des joueurs observés. Captures : CD_RECHERCHE_CAPTURES=<dossier>, CD_RECHERCHE_TAILLE=LxH ;
// CD_RECHERCHE_EXPORT=<fichier> : export déjà préparé (sinon préparé ici).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

function preparer(fichier) {
  const jeu = M.ouvrir({ testVm: true, rapide: true });
  try {
    // Joueurs déjà observés pour ce parcours : l'ancienne mission de repérage (la recherche « comme FM » est couverte par
    // tests/recherche-ciblee-fm.cjs et tests/godot-recrutement-recherches).
    jeu.bridge.vm.run('globalThis.nativeAncienneRechercheFM=true');
    let model = M.creer(jeu, 0);
    const scouts = model.clubLife.rechercheCiblee.recruteurs.map(x => x.id).slice(0, 1);
    model = jeu.call('scout_mission', { family: 7, position: 12, maxAge: 40, minAge: 18, budget: 10000000, maxWage: 100000, minNote: 0, minPotential: 0, role: '', priority: 'prioritaire', scouts, confirmed: true });
    for (let i = 0; i < 60 && model.clubLife.rechercheCiblee.missions.length; i++) {
      model = jeu.regler(model);
      if (model.meta.calendarCadence?.matchReady && model.next) model = M.jouerLeMatch(jeu, model);
      else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    fs.writeFileSync(fichier, jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
}

test('Recherche ciblée en fenêtre dessinée (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-recherche-'));
  const exporte = process.env.CD_RECHERCHE_EXPORT || path.join(profil, 'carriere.json');
  if (!fs.existsSync(exporte)) preparer(exporte);
  const captures = process.env.CD_RECHERCHE_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_RECHERCHE_TAILLE || '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-recherche-ciblee-ecran.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0',
      CD_GODOT_DATA_DIR: path.join(profil, 'donnees'), CD_RECHERCHE_EXPORT_LU: exporte },
    encoding: 'utf8', windowsHide: true, timeout: 420000, maxBuffer: 64 * 1024 * 1024,
  });
  const sortie = (result.stdout || '') + (result.stderr || '');
  console.log(sortie.trim().split('\n').filter(l => /RECHERCHE|FAIL|ERROR|at: /.test(l)).slice(0, 60).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, sortie.slice(-6000));
  assert.match(sortie, /RECHERCHE ECRAN \d+ controles, 0 echec/);
  assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
});
