'use strict';
// Réactivité : temps d'ouverture de tous les écrans principaux et des fiches (joueur, club), première et deuxième fois.
// Godot réel + moteur réel, carrière Monde. Les temps sont imprimés (tableau), sans limite ; les contrôles portent sur ce qui
// rendait ces ouvertures lentes (voir l'en-tête de tests/godot-reactivite-tous-ecrans.gd).
// CD_OUVERTURE_SAUVEGARDE=<carrière exportée> mesure une carrière avancée ; CD_OUVERTURE_VUES=nom,nom quelques écrans.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Réactivité de tous les écrans : ouverture mesurée, thème commun intact, recherche de nœuds fidèle', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ouverture-tous-'));
  try {
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-reactivite-tous-ecrans.gd')], {
      encoding: 'utf8', windowsHide: true, timeout: 280000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '12345', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('OUVERTURE_ECRANS '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const { failures, checks, ecrans } = JSON.parse(ligne.slice('OUVERTURE_ECRANS '.length));
    console.log('| Écran | 1re ouverture (ms) | 2e ouverture (ms) |\n| --- | ---: | ---: |');
    for (const [nom, m] of Object.entries(ecrans).sort((a, b) => b[1][1].affiche - a[1][1].affiche))
      console.log(`| ${nom} | ${Math.round(m[0].affiche)}${m[0].moteur ? ' (lecture du moteur comprise)' : ''} | ${Math.round(m[1].affiche)} |`);
    assert.deepEqual(failures, []);
    assert.ok(checks > 50, checks + ' contrôles');
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
