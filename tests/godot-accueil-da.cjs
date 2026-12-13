'use strict';
// Accueil, DA « Affiche et carnet » : première fois, reprise, liens qui agissent, sous-pages sans fenêtre, un seul or (la reprise).
// Godot réel + worker réel, carrière Monde (world-champ).
// CD_ACCUEIL_DA_CAPTURES=<dossier> : captures des Paramètres en 720p et 1080p. CD_ACCUEIL_DA_SIZE=LxH fixe la taille des autres captures.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Accueil DA : première fois, reprise, sous-pages sans fenêtre, un seul or', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-accueil-da-'));
  try {
    const prototype = path.join(profil, 'PrototypeGodot');
    fs.mkdirSync(prototype);
    fs.writeFileSync(path.join(prototype, 'donnees.json'), JSON.stringify({
      protocol: 1, seed: 271, clock: Date.UTC(2026, 6, 1),
      store: { 'identity-pack-champ-creation': 'recette-pack-retire' },
    }));
    const captures = process.env.CD_ACCUEIL_DA_CAPTURES || '';
    const taille = process.env.CD_ACCUEIL_DA_SIZE || '1920x1080';
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', taille] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-accueil-da.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 420000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_ACCUEIL_DA_CAPTURES: captures ? path.resolve(captures) : '', CD_ACCUEIL_DA_SIZE: taille },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('ACCUEIL_DA '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('ACCUEIL_DA '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
    if (captures) {
      for (const taille of ['1280x720', '1920x1080']) {
        for (const page of ['parametres', 'identites-packs']) {
          const nom = `accueil-${page}-${taille}`;
          assert.ok(rapport.captures.includes(nom), `Capture écrite pendant la recette : ${nom}.png`);
        }
      }
    } else {
      assert.deepEqual(rapport.captures, [], 'Aucune capture sans CD_ACCUEIL_DA_CAPTURES');
    }
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
