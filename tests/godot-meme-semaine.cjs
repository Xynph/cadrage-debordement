'use strict';
// « Comme la semaine dernière » (11/12/2026), vrai jeu Godot, carrière Monde importée : sur l'écran Composition,
// un bouton court (sans phrase ni bulle) reprend en un clic la feuille de la semaine passée ; absent au premier tour.
// Carrières préparées ici : l'une sans historique (premier tour), l'autre après une semaine jouée, feuille changée depuis.
// CD_MEME_CAPTURES=<dossier> (+ CD_MEME_TAILLE=LxH) : captures meme-semaine-*.png.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

function preparer(dossier) {
  const jeu = M.ouvrir({ testVm: true });
  try {
    let model = M.creer(jeu, 102);
    fs.writeFileSync(path.join(dossier, 'sans.json'), jeu.call('export').meta.exportText);
    // Semaine passée : le moteur la retient à la clôture de chaque semaine (testée dans tests/meme-semaine.cjs) ; ici on la retient au jour du match.
    model = M.jusquAuMatch(jeu, model);
    const vm = jeu.bridge.vm;
    vm.run('nativeSystems.domain("memeSemaine").retenir()');
    const S = expr => JSON.parse(vm.run('JSON.stringify(' + expr + ')'));
    jeu.regler(jeu.call('snapshot'));
    // Cette semaine : deux ailiers échangés et un banc vidé ; ce que le clic doit défaire.
    vm.run('{const l=S.lineup;[l[10],l[13]]=[l[13],l[10]];S.reserves[3]=null;}');
    const decale = S('[S.lineup,S.reserves]');
    fs.writeFileSync(path.join(dossier, 'avec.json'), jeu.call('export').meta.exportText);
    // Attendu : ce que le moteur donne au clic, sur la même carrière.
    jeu.call('meme_semaine');
    const reprise = S('[S.lineup,S.reserves]');
    assert.notDeepEqual(reprise, decale, 'la feuille préparée diffère de celle de la semaine passée');
    fs.writeFileSync(path.join(dossier, 'attendu.json'), JSON.stringify({ decale: decale.flat(), reprise: reprise.flat() }));
  } finally { jeu.fermer(); }
}

test('Comme la semaine dernière (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  // CD_MEME_GARDER=<dossier> : réutilise des carrières déjà préparées (essais locaux plus rapides).
  const profile = process.env.CD_MEME_GARDER || fs.mkdtempSync(path.join(os.tmpdir(), 'cd-meme-semaine-'));
  fs.mkdirSync(profile, { recursive: true });
  if (!fs.existsSync(path.join(profile, 'attendu.json'))) preparer(profile);
  const captures = process.env.CD_MEME_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-meme-semaine.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_MEME_DOSSIER: profile },
    encoding: 'utf8', windowsHide: true, timeout: 400000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  fs.writeFileSync(path.join(profile, 'godot.log'), output);
  console.log(output.trim().split('\n').filter(l => /MEME-SEMAINE|FAIL|ERROR|DEBUG/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /MEME-SEMAINE \d+ controles, 0 echec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  if (!process.env.CD_MEME_GARDER) fs.rmSync(profile, { recursive: true, force: true });
});
