'use strict';
// Solutions à la blessure (choix A de Léo, 16/12) : sous la carte du blessé, dans le courrier du médecin, les
// doublures (aisance au poste puis note), les espoirs du centre, « Recruter un … » (grisé quand les joueurs libres sont
// fermés) et le joker médical s'il est ouvert. Carrière Monde préparée côté Node par le vrai moteur.
// CD_BLESSURE_CAPTURES=<dossier> : captures aux trois tailles (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Courrier de blessure : doublures, espoirs, recruter, joker', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-blessure-test-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, testVm: true, mandatoryPress: false, jokerMedical: true, reglesOfficielles: true });
    try {
      M.creer(jeu, 5);
      const run = s => jeu.bridge.vm.run(s);
      const lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
      run('CDJiff.initialize(S);for(const p of S.clubs[S.club].players)p.salary=Math.round(p.salary*0.7)');
      run(`S.clubs[S.club].players.filter(p=>/ouverture/i.test(p.pos)).sort((a,b)=>b.rating-a.rating)[0].injury=14`);
      const autre = lire('S.clubs[S.club].players.filter(p=>!(p.injury>0)).at(-1).id');
      jeu.regler(jeu.call('set_player_load', { playerId: autre, mode: 'normal' }));
      run("(()=>{const m=nativeSystems.domain('clubMail'),d=CDWorldCareer.calendarToday(S),sh=n=>new Date(Date.parse(d+'T00:00:00Z')+n*864e5).toISOString().slice(0,10);for(const n of [-3,-2,-1,0])m.recevoir(S,sh(n));})()");
      assert.ok(lire("S.clubMail.mails.some(m=>m.type==='blessure')"), 'courrier de blessure préparé');
      jeu.call('save');
    } finally { jeu.fermer(); }
    const captures = process.env.CD_BLESSURE_CAPTURES;
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-blessure-solutions.gd')], {
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_BLESSURE_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 180000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /BLESSURE_SOLUTIONS|FAIL|ERROR|^ +at:/.test(l)).slice(0, 60).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-4000));
    assert.match(sortie, /BLESSURE_SOLUTIONS \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
