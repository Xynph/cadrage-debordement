'use strict';
// Retraite d'un joueur marquant (ui/immersive08/hommage_retraite.gd, hommage_haie.gd) : Godot réel + worker réel, carrière Monde ;
// les scènes viennent des vraies fonctions du moteur sur une mémoire de club fabriquée (tests/helpers/hommage-scenes.cjs).
// CD_HOMMAGE_CAPTURES=<dossier> (écran réel) : images et film au lieu des contrôles seuls.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs'), H = require('./helpers/hommage-scenes.cjs');
  const jeu = M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  try {
    const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: Number(process.env.CD_HOMMAGE_CLUB) || 32, start: 'veille' }));
    jeu.call('save');
    const de = re => model.squad.filter(p => re.test(p.pos));
    const choisis = [de(/^Centre/)[0], de(/ouverture/)[0], de(/^Ailier/)[0], de(/^Pilier/)[0], de(/^Talonneur/)[0]];
    assert.ok(choisis.every(Boolean), 'cinq joueurs de postes différents');
    const noms = new Map(JSON.parse(jeu.bridge.vm.run('JSON.stringify((S.clubs||[]).map((c,i)=>[i,c?.name??null]))')));
    const scenes = H.cas(choisis.map(p => String(p.id))).map(k => ({ nom: k.nom, legendes: H.legendesDuCas(k, model.squad, model.club.id, { nomClub: i => noms.get(i) ?? null, feuille: model.lineup }) }));
    fs.writeFileSync(path.join(dossier, 'hommages.json'), JSON.stringify(scenes));
  } finally { jeu.fermer(); }
}

test('Retraite marquante : haie d’honneur, maillot accroché, souvenirs et mot, quatre tailles', { skip: !godot && 'SDK Godot requis', timeout: 900000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-hommage-'));
  try {
    preparer(profil);
    const images = process.env.CD_HOMMAGE_CAPTURES;
    const r = spawnSync(godot, [...(images ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-hommage-retraite.gd')], {
      cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 840000, maxBuffer: 1 << 26, windowsHide: true,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HOMMAGE_SCENES: path.join(profil, 'hommages.json') },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.slice(-6000));
    if (r.error) throw r.error;
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|SHADER ERROR/, journal.slice(-4000));
    assert.match(journal, /HOMMAGE RETRAITE : [1-9][0-9]* contrôles, 0 échec/);
    assert.equal(r.status, 0);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
