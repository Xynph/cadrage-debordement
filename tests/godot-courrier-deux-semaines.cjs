'use strict';
// Deux semaines de courrier (Léo, 02/01/2027) : vieilles lettres parties, étoile connue du moteur, ligne en bas de la liste, lien mort sans casse.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Réception : deux semaines de courrier, étoile gardée, ligne discrète en bas de la liste', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-deux-semaines-'));
  const graphique = process.env.CD_COURRIER_GRAPHICS === '1';
  try {
    // Carrière jouée au hasard : un rendez-vous du club (point médical) peut barrer les premiers jours ; on repart d'une
    // carrière neuve, une seule fois, et seulement dans ce cas précis (aucun contrôle n'est assoupli).
    let r;
    for (let essai = 0; essai < 2; essai++) {
      // CD_HARNAIS_FEUILLE_HISTORIQUE=0 : la partie du joueur, où la règle vaut (les autres suites gardent la carrière de test).
      r = spawnSync(godot, [
        ...(graphique ? ['--windowed', '--resolution', process.env.CD_COURRIER_TAILLE || '2560x1440'] : ['--headless']),
        '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-courrier-deux-semaines.gd'),
      ], {
        cwd: racine, encoding: 'utf8', timeout: 600000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
      });
      const sortie = (r.stdout || '') + (r.stderr || '');
      if (!/Worker réel · delegate · Rendez-vous du club/.test(sortie)) break;
    }
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('SEMAINES '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('SEMAINES '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
