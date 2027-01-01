'use strict';
// Courriers d'arrivée qui présentent le groupe (02/01/2027) : les huit fiches dessinées depuis les exemples du contrat, sans
// carrière ni moteur (modèle réduit dans tests/fixtures/arrivee-groupe.json.gz). Textes entiers, rien hors de la fiche, valeurs
// inconnues retirées, joueurs cliquables, lettre « ? » pour un joueur jamais observé ; 1280×720, 1440×900, 1920×1080, 2560×1440.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), zlib = require('node:zlib');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('Arrivée dans un club : huit fiches du groupe, entières aux quatre tailles', { skip: !godot && 'SDK Godot requis' }, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-arrivee-groupe-'));
  try {
    const exemples = path.join(dossier, 'exemples.json');
    fs.writeFileSync(exemples, zlib.gunzipSync(fs.readFileSync(path.join(__dirname, 'fixtures/arrivee-groupe.json.gz'))));
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-arrivee-groupe.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 180000, maxBuffer: 1 << 26,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: dossier, CD_ARRIVEE_EXEMPLES: exemples },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('ARRIVEE_GROUPE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('ARRIVEE_GROUPE '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.ok(rapport.checks >= 300, 'contrôles joués : ' + rapport.checks);
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(dossier, { recursive: true, force: true }); }
});
