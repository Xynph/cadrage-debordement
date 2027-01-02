'use strict';
// Film et images de l'enveloppe de l'ancien coach (branche de captures seulement).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const sortie = path.resolve(process.env.CD_ENVELOPPE_CAPTURES); fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-film-'));
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--fixed-fps', '30', '--disable-vsync', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-enveloppe.gd')], {
  env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0' }, encoding: 'utf8', timeout: 2400000, maxBuffer: 1 << 27 });
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^CAPTURE|^CLIC|^FILM|^LETTRE|^ATTENTE|FAIL|ERROR|^\s+at: /.test(l)).slice(0, 150).join('\n'));
if (!spawnSync('ffmpeg', ['-version']).stdout) spawnSync('sudo', ['apt-get', 'install', '-y', '--no-install-recommends', 'ffmpeg'], { stdio: 'ignore' });
// La branche des résultats refuse plus de 1 Mo par film : qualité la plus haute qui y tient.
let f;
for (const crf of ['17', '19', '21', '23', '25']) {
  f = spawnSync('ffmpeg', ['-y', '-framerate', '30', '-i', path.join(sortie, 'film/%04d.jpg'), '-c:v', 'libx264', '-crf', crf, '-preset', 'veryslow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', path.join(sortie, 'film.mp4')], { encoding: 'utf8' });
  const o = f.status === 0 ? fs.statSync(path.join(sortie, 'film.mp4')).size : 0;
  console.log('FFMPEG', f.status, 'crf', crf, o);
  if (f.status || o < 1040000) break;
}
if (f.status === 0) fs.rmSync(path.join(sortie, 'film'), { recursive: true });
fs.rmSync(profil, { recursive: true, force: true });
if (r.error || !/FILM FIN/.test(j) || /SCRIPT ERROR|SHADER ERROR|FAIL/.test(j)) { console.log(j.slice(-3000)); process.exitCode = 1; }
