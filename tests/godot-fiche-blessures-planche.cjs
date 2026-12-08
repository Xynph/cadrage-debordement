'use strict';
// Onglet Blessures en planche anatomique (choix 28 C de Léo, 07/12/2026) : silhouettes, fiches reliées à leur zone,
// blessure sans zone jamais placée, reprise à droite ; 1280, 1920 et 2560 sans chevauchement ni texte coupé.
// Carrière Monde préparée ici avec des titulaires revenus de blessure (tools/ecrans-filmes/preparer-carriere.cjs
// --reprises), importée dans le vrai jeu. CD_FB_CAPTURES=<dossier> : captures final-<L>.png.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const { preparer } = require('../tools/ecrans-filmes/preparer-carriere.cjs');

test('Fiche Blessures : planche anatomique (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-fiche-blessures-'));
  try {
    const exportPath = path.join(profile, 'carriere.json');
    preparer({ sortie: exportPath, club: 102, graine: 4242, matchs: 1, reprises: 5 });
    const captures = process.env.CD_FB_CAPTURES;
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-fiche-blessures-planche.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_FB_EXPORT: exportPath },
      encoding: 'utf8', windowsHide: true, timeout: 420000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim().split('\n').filter(l => /FICHE_BLESSURES|FAIL|SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/, output.slice(-6000));
    assert.match(output, /FICHE_BLESSURES \d+ controles, 0 echec/, output.slice(-6000));
    assert.equal(result.status, 0, output.slice(-6000));
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
