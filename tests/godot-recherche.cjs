'use strict';
// Écran Recherche (Ctrl K), variante A « quatre familles côte à côte » : interface Godot réelle, carrière Monde.
// CD_RECHERCHE_CAPTURES=<dossier> : fenêtre réelle et captures à 1280, 1920 et 2560 ; le profil est jetable.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

// Les intitulés de staff les plus longs des registres du jeu, et un à la limite de 160 caractères d'une sauvegarde.
function fonctionsLongues() {
  const intitules = new Set();
  (function lire(o) {
    if (Array.isArray(o)) o.forEach(lire);
    else if (o && typeof o === 'object') for (const [cle, v] of Object.entries(o)) {
      if ((cle === 'role' || cle === 'roleLabel') && typeof v === 'string') intitules.add(v);
      lire(v);
    }
  })(['staff-registry.json', 'world-staff-registry.json'].map(f => require(path.join(racine, 'native', 'engine', f))));
  const longs = [...intitules].sort((a, b) => b.length - a.length || a.localeCompare(b));
  return [`${longs[0]} et ${longs[1]} ${longs[2]}`.slice(0, 160), ...longs.slice(0, 59)];
}

test('Recherche : quatre familles, sans défilement ni texte coupé', { skip: !godot && 'SDK Godot requis' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recherche-'));
  try {
    const captures = process.env.CD_RECHERCHE_CAPTURES || '';
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-recherche.gd')], {
      cwd: racine, encoding: 'utf8', timeout: 420000, windowsHide: true,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_RECHERCHE_CAPTURES: captures ? path.resolve(captures) : '', CD_RECHERCHE_FONCTIONS: JSON.stringify(fonctionsLongues()) },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('RECHERCHE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('RECHERCHE '.length));
    console.log('Contrôles : ' + rapport.checks);
    console.log((journal.match(/^ETAPE [^\r\n]*/gm) || []).join(' | '));
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
