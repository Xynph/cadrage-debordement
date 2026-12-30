'use strict';
// SONDE TEMPORAIRE (retirée avant la fin) : quatre premières heures jouées au clic, deux par deux.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawn } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE, sortie = path.resolve(process.env.CD_PH_CAPTURES);
const env0 = { ...process.env };
for (const k of Object.keys(env0)) if (/^CD_HARNAIS_/.test(k)) delete env0[k];
const jouer = (club, depart) => new Promise(fin => {
  const nom = club + '-' + depart, dossier = path.join(sortie, nom), profil = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-'));
  fs.mkdirSync(dossier, { recursive: true });
  const log = fs.createWriteStream(path.join(dossier, 'godot.txt'));
  const p = spawn(godot, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '30', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'sonde-premiere-heure.gd')], {
    env: { ...env0, CD_GODOT_SEED: '4242', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: path.join(profil, 'PrototypeGodot'), CD_PH_CLUB: club, CD_PH_DEPART: depart, CD_PH_SORTIE: dossier } });
  let tout = '';
  for (const f of [p.stdout, p.stderr]) f.on('data', d => { log.write(d); tout += d; });
  const t = setTimeout(() => p.kill('SIGKILL'), 2250000);
  p.on('close', code => { clearTimeout(t); log.end(); console.log('=== ' + nom + ' code ' + code + '\n' + tout.split('\n').filter(l => /^PH |SCRIPT ERROR|Parse Error/.test(l)).join('\n')); fs.rmSync(profil, { recursive: true, force: true }); fin(); });
});
const lot = (process.env.CD_PH_LOT || 'petit:veille,grand:veille,petit:premiers-clubs,grand:premiers-clubs').split(',').map(x => x.split(':'));
Promise.all(lot.map(x => jouer(...x)));
