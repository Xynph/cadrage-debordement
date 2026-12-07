'use strict';
// Photo du manager importée (écran « Qui es-tu ? », 07/12/2026) : chargement, recadrage 512 × 512, copie locale
// <sha256>.webp relue par visage_manager.gd, fenêtre de recadrage (glisser, molette, ✓, ✕, Échap, Entrée, refus).
// Captures facultatives (rendu fenêtré) : CD_VISAGE_PHOTO_CAPTURES=<dossier> → recadrage-1920.png et recadrage-1280.png.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const script = path.resolve(__dirname, 'godot-visage-photo.gd');

function lancer(args, env) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-photo-agent-'));
  try {
    const r = spawnSync(godot, [...args, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', script], {
      cwd: racine, encoding: 'utf8', timeout: 240000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, ...env },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(process.env.CD_VISAGE_PHOTO_JOURNAL === '1' ? journal : journal.split('\n').filter(l => /^(VISAGEPHOTO|CAPTURE) /.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('VISAGEPHOTO '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('VISAGEPHOTO '.length));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
    return { rapport, journal };
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
}

test('Photo du manager : charger, recadrer, enregistrer, fenêtre de recadrage', { skip: !godot && 'SDK Godot requis' }, () => {
  const { rapport } = lancer(['--headless'], {});
  assert.ok(rapport.checks >= 60, 'contrôles : ' + rapport.checks);
});

const captures = process.env.CD_VISAGE_PHOTO_CAPTURES;
test('Photo du manager : captures de la fenêtre de recadrage', { skip: (!godot && 'SDK Godot requis') || (!captures && 'CD_VISAGE_PHOTO_CAPTURES absent') }, () => {
  lancer(['--windowed', '--resolution', '1920x1080'], { CD_VISAGE_PHOTO_CAPTURES: captures });
  for (const nom of ['recadrage-1920', 'recadrage-1280']) assert.ok(fs.existsSync(path.join(captures, nom + '.png')), nom);
});
