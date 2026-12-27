'use strict';
// Point de crise (16/12/2026) : une carrière Monde jouée jusqu'à trois défaites de suite, puis le courrier de Gabi ouvert
// dans le vrai jeu et ses quatre lignes actionnées (godot-point-de-crise.gd). Captures : CD_CRISE_CAPTURES=<dossier>.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
// Effectif de Vannes affaibli à la création : les trois défaites viennent dès les premiers matchs, quels que soient les
// réglages du match (sans cela, la carrière en jouait jusqu'à vingt et dépassait les 900 s de la CI). Les matchs restent vrais.
const CLUB = 13, AFFAIBLI = 20;

function enCrise(dossier) {
  const jeu = Monde.ouvrir({ dataDir: dossier, deferredCommits: true, testVm: true, journal: true, savePolicy: 'semaine', mandatoryPress: false, internationalCareer: false });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, start: 'veille' }));
    jeu.bridge.vm.run(`S.clubs[S.club].players.forEach(p=>{p.rating=Math.max(40,p.rating-${AFFAIBLI});});0`);
    for (let k = 0; k < 20 && !m.clubLife?.clubMail?.pointCrise; k++) {
      m = Monde.jusquAuMatch(jeu, m);
      m = Monde.jouerLeMatch(jeu, m);
      m = Monde.jusquALaSemaineSuivante(jeu, m);
    }
    assert.ok(m.clubLife?.clubMail?.pointCrise, 'trois défaites de suite atteintes');
    jeu.call('save', {});
  } finally { jeu.fermer(); }
}

test('Point de crise : le courrier de Gabi se lit et se règle dans la Réception', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-crise-'));
  try {
    const donnees = path.join(profil, 'data');
    enCrise(donnees);
    const captures = process.env.CD_CRISE_CAPTURES || '';
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-point-de-crise.gd')], {
      encoding: 'utf8', windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: donnees },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /^(FAIL|POINT_CRISE)/.test(l)).join('\n'));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
    assert.match(journal, /POINT_CRISE \d+ controles, 0 echec/, journal.slice(-4000));
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
