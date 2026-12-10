'use strict';
// Barre « Qui mène le match ? » : à la Préparation, le clic garde le choix de la rencontre sans rien envoyer au moteur ;
// le jour du match, le grand bouton de l'avant-match lance ce qui est choisi (« Simuler » = match délégué).
// Tenue à 1280, 1920 et 2560. Exécution native Godot, ignorée sans SDK.
// Captures (hors CI) : CD_QUI_MENE_CAPTURES=<dossier> sous un affichage réel.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');

test('« Qui mène le match ? » : choix gardé à la préparation, suivi par le coup d’envoi', { skip: !godot && 'SDK Godot requis', timeout: 600000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-qui-mene-'));
  try {
    // Partie à 22 préparée par le vrai moteur (club de Nationale, pilier de remplacement manquant le jour du match).
    const sauvegarde = path.join(profil, 'feuille-a-22.json');
    const jeu = Monde.ouvrir({ testVm: true });
    try {
      Monde.jusquAuMatch(jeu, Monde.creer(jeu, 90));
      jeu.bridge.vm.run(`(()=>{const c=S.clubs[S.club],starter=S.lineup[0];for(const p of c.players)if(p.id!==starter&&(p.pos==='Pilier gauche'||p.nationaleQualifications?.includes('Pilier gauche')))p.injury=3;S.reserves[1]=null;S.trained=true;})()`);
      assert.deepEqual(jeu.call('snapshot').selection.reducedBench, { size: 22, vacantNumber: 17 }, 'feuille à 22 au jour du match');
      fs.writeFileSync(sauvegarde, jeu.call('export').meta.exportText);
    } finally { jeu.fermer(); }
    const captures = process.env.CD_QUI_MENE_CAPTURES || '';
    const affichage = captures ? ['--rendering-driver', 'opengl3', '--windowed'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-qui-mene-barre.gd')], {
      cwd: racine, windowsHide: true, encoding: 'utf8', timeout: 540000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_QUI_MENE_CAPTURES: captures ? path.resolve(captures) : '', CD_QUI_MENE_SAUVEGARDE: sauvegarde },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    const ligne = journal.split('\n').find(l => l.startsWith('QUI_MENE '));
    assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
    const rapport = JSON.parse(ligne.slice('QUI_MENE '.length));
    console.log('Contrôles : ' + rapport.checks);
    assert.deepEqual(rapport.failures, [], journal.slice(-3000));
    assert.equal(r.status, 0, journal.slice(-3000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
