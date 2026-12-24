'use strict';
// Réception sobre (Léo, 22/12/2026) : trois vues, recherche, archives ; états d'une ligne ; rien de supprimé ni marqué lu.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Réception sobre : Tous, Non lus, À traiter, recherche, étiquettes et états des lignes', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-courrier-replie-'));
  const graphique = process.env.CD_COURRIER_GRAPHICS === '1';
  try {
    // Carrière jouée au hasard : un rendez-vous du club (point médical) peut barrer les premiers jours ; on repart d'une
    // carrière neuve, une seule fois, et seulement dans ce cas précis (aucun contrôle n'est assoupli).
    let r;
    for (let essai = 0; essai < 2; essai++) {
      r = spawnSync(godot, [
        ...(graphique ? ['--windowed', '--resolution', process.env.CD_COURRIER_TAILLE || '2560x1440'] : ['--headless']),
        '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-courrier-replie.gd'),
      ], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_COURRIER_LU: '1', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
      });
      const sortie = (r.stdout || '') + (r.stderr || '');
      if (!/Worker réel · delegate · Rendez-vous du club/.test(sortie)) break;
    }
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('REPLIE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('REPLIE '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
