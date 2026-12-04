'use strict';

const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

test('Les écrans natifs suivent les trois périodes de salaire et le moteur reçoit des euros hebdomadaires', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis' }, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaires-affichage-'));
  try {
    const sauvegarde = path.join(dossier, 'carriere.json');
    const preparation = path.join(dossier, 'preparation');
    fs.mkdirSync(preparation);
    const jeu = Monde.ouvrir({ dataDir: preparation });
    try {
      Monde.creer(jeu, 0);
      fs.writeFileSync(sauvegarde, jeu.call('export').meta.exportText);
    } finally {
      jeu.fermer();
    }

    const resultat = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
      '--script', path.join(__dirname, 'godot-salaires-affichage.gd'),
    ], {
      cwd: path.resolve(__dirname, '..'),
      encoding: 'utf8',
      windowsHide: true,
      timeout: 120000,
      env: {
        ...process.env,
        APPDATA: path.join(dossier, 'AppData'),
        LOCALAPPDATA: path.join(dossier, 'LocalAppData'),
        XDG_DATA_HOME: path.join(dossier, 'data'),
        XDG_CONFIG_HOME: path.join(dossier, 'config'),
        CD_GODOT_SELF_TEST: '0',
        CD_GODOT_GUIDE_MODULE_TEST: '1',
        CD_NODE_EXECUTABLE: process.execPath,
        CD_GODOT_DATA_DIR: path.join(dossier, 'profil'),
        CD_SALAIRES_CARRIERE: sauvegarde,
      },
    });
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    if (resultat.error) throw new Error(resultat.error.message + '\n' + journal, { cause: resultat.error });
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:|Assertion failed/, journal);
    assert.match(journal, /^SALAIRES_AFFICHAGE \d+ contrôles, 0 échec\(s\)$/m, journal);
    assert.equal(resultat.status, 0, journal);
    console.log(journal.trim());
  } finally {
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
