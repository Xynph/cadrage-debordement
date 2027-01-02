'use strict';
// Film et images de l'enveloppe de l'ancien coach (branche de captures seulement).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const sortie = path.resolve(process.env.CD_ENVELOPPE_CAPTURES); fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-film-'));
// La taille du film est celle du projet : 1920x1080 le temps de l'enregistrement.
const reglage = path.resolve(__dirname, '../native/godot/override.cfg');
fs.writeFileSync(reglage, '[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\nwindow/size/mode=0\n');
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--fixed-fps', '30', '--disable-vsync', '--write-movie', path.join(sortie, 'brut.avi'), '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'film-son-enveloppe.gd')], {
  env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0' }, encoding: 'utf8', timeout: 2400000, maxBuffer: 1 << 27 });
fs.rmSync(reglage);
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^SON|^DEBUT|^CAPTURE|^CLIC|^FILM|^LETTRE|^ATTENTE|FAIL|ERROR|^\s+at: /.test(l)).slice(0, 150).join('\n'));
if (!spawnSync('ffmpeg', ['-version']).stdout) spawnSync('sudo', ['apt-get', 'install', '-y', '--no-install-recommends', 'ffmpeg'], { stdio: 'ignore' });
const debut = +(j.match(/^DEBUT (\d+)/m) || [])[1], fin = +(j.match(/^FILM FIN (\d+)/m) || [])[1];
console.log('BRUT', fs.existsSync(path.join(sortie, 'brut.avi')) && fs.statSync(path.join(sortie, 'brut.avi')).size, debut, fin);
console.log(String(spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'stream=codec_name,width,height,nb_frames,duration,sample_rate', '-of', 'csv', path.join(sortie, 'brut.avi')]).stdout));
// Son complet à part (sans perte) pour les mesures ; film coupé au début de la scène.
const coupe = ['-ss', String(debut / 30), '-i', path.join(sortie, 'brut.avi'), '-t', String((fin - debut) / 30)];
spawnSync('ffmpeg', ['-y', ...coupe, '-vn', '-ac', '1', '-c:a', 'flac', path.join(sortie, 'son.flac')]);
let f;
for (const crf of ['19', '21', '23', '25', '27']) {
  f = spawnSync('ffmpeg', ['-y', ...coupe, '-c:v', 'libx264', '-crf', crf, '-preset', 'veryslow', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart', path.join(sortie, 'film-son.mp4')], { encoding: 'utf8' });
  const o = f.status === 0 ? fs.statSync(path.join(sortie, 'film-son.mp4')).size : 0;
  console.log('FFMPEG', f.status, 'crf', crf, o);
  if (f.status || o < 1040000) break;
}
fs.rmSync(path.join(sortie, 'brut.avi'), { force: true });
fs.rmSync(profil, { recursive: true, force: true });
if (r.error || !/FILM FIN/.test(j) || /SCRIPT ERROR|SHADER ERROR|FAIL/.test(j)) { console.log(j.slice(-3000)); process.exitCode = 1; }
