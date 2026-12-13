'use strict';
// Joker médical dans le vrai jeu (joker-medical.cjs, ui/immersive08/joker_medical_page.gd) : carrière Monde (club 0)
// préparée côté Node par le vrai moteur (longues blessures, courrier du médecin), puis le vrai Godot ouvre le courrier,
// suit son bouton jusqu'à l'onglet, négocie, signe ; sans la règle (ancienne carrière) : aucun onglet.
// CD_JOKER_CAPTURES=<dossier> (+ CD_JOKER_TAILLE=LxH) : captures (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

test('Joker médical : courrier, onglet, négociation, signature', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-joker-test-'));
  try {
    const jeu = M.ouvrir({ dataDir: profil, testVm: true, mandatoryPress: false, jokerMedical: true, reglesOfficielles: true });
    try {
      M.creer(jeu, 0);
      const run = s => jeu.bridge.vm.run(s);
      const lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
      // Marge sous le plafond, puis trois longues blessures (deux lignes arrière, un pilier).
      run('CDJiff.initialize(S);for(const p of S.clubs[S.club].players)p.salary=Math.round(p.salary*0.7)');
      const sains = lire('S.clubs[S.club].players.filter(p=>!(p.injury>0)).map(p=>({id:p.id,pos:p.pos}))');
      const choisis = [sains.find(p => /Deuxième/u.test(p.pos)), sains.find(p => /Pilier/u.test(p.pos)), sains.find(p => /Centre/u.test(p.pos))];
      run(`for(const p of S.clubs[S.club].players)if(${JSON.stringify(choisis.map(p => p.id))}.includes(p.id))p.injury=24`);
      jeu.regler(jeu.call('set_player_load', { playerId: sains[sains.length - 1].id, mode: 'normal' }));
      run("(()=>{const m=nativeSystems.domain('clubMail'),d=CDWorldCareer.calendarToday(S),sh=n=>new Date(Date.parse(d+'T00:00:00Z')+n*864e5).toISOString().slice(0,10);for(const n of [-3,-2,-1,0])m.recevoir(S,sh(n));})()");
      assert.ok(lire("S.clubMail.mails.some(m=>m.type==='joker_medical')"), 'courrier préparé');
      jeu.call('save');
    } finally { jeu.fermer(); }
    const captures = process.env.CD_JOKER_CAPTURES;
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', process.env.CD_JOKER_TAILLE || '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-joker-medical.gd')], {
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil, CD_JOKER_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 140000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /JOKER_MEDICAL|FAIL|ERROR|^ +at:/.test(l)).slice(0, 60).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-4000));
    assert.match(sortie, /JOKER_MEDICAL \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
