'use strict';
// Compétitions › Phases finales (maquette A « Tableau projeté ») : vrai écran Godot sur de vrais modèles du moteur,
// carrière Monde. Formats à 4, 6, 8 et 16 qualifiés, barrages entre divisions, division sans titre à tableau, avant la
// 1re journée, tableau projeté, tableau publié et joué, champion ; aucun défilement aux trois tailles.
// CD_PHASES_CAPTURES=<dossier> (+ CD_PHASES_TAILLE=LxH) : captures (rendu fenêtré). CD_PHASES_SAISON=1 : joue aussi la
// saison entière pour montrer des phases finales réelles (long ; sinon un tableau joué est simulé dans la suite).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

function modeles(dossier) {
  const { context } = require('./monde-harness.cjs');
  const h = context(4242, { club: 29 });
  const ecrire = nom => {
    const fichier = path.join(dossier, nom + '.json');
    fs.writeFileSync(fichier, JSON.stringify(h.command('snapshot')));
    return fichier;
  };
  try {
    const sortie = { ouverture: ecrire('ouverture') };
    h.week(8, { validate: false });
    sortie.projete = ecrire('projete');
    if (process.env.CD_PHASES_SAISON === '1') {
      // Premier tour de coupe joué, championnats encore en cours ; puis la saison terminée.
      let semaines = 0;
      while (h.run("S.phase!=='ended'&&!S.history.some(r=>r.competitionId==='champions'&&r.phase==='quarter')") && semaines++ < 60) h.week(1, { validate: false });
      sortie.coupes = ecrire('coupes');
      h.season();
      sortie.fin = ecrire('fin');
    }
    return sortie;
  } finally { h.close(); }
}

test('Phases finales : arbre, règle des places, états et tailles (carrière Monde)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const travail = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-phases-test-'));
  try {
    const captures = process.env.CD_PHASES_CAPTURES;
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_PHASES_TAILLE || '1920x1080'] : ['--headless'];
    const fichiers = modeles(travail);
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-phases.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(travail, 'profil'), CD_PHASES_CAPTURES: captures ? path.resolve(captures) : '', CD_PHASES_MODELES: JSON.stringify(fichiers) },
      encoding: 'utf8', windowsHide: true, timeout: captures || process.env.CD_PHASES_SAISON === '1' ? 900000 : 240000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /PHASES_FINALES|FAIL|ERROR/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /PHASES_FINALES \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(travail, { recursive: true, force: true }); }
});
