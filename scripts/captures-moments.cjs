'use strict';
// Images et films des grands moments (branche de captures seulement).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const sortie = path.resolve(process.env.CD_MOMENTS_CAPTURES); fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-film-')), film = fs.existsSync(path.join(__dirname, 'moments-film'));
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--fixed-fps', '30', '--disable-vsync', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-moments.gd')], {
  env: { ...process.env, CD_MOMENTS_FILM: film ? '1' : '0', CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_HARNAIS_ARRIVEE_CLUB: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0' }, encoding: 'utf8', timeout: 3400000, maxBuffer: 1 << 27 });
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^CLUB|^CAPTURE|^FILM|FAIL|ERROR|^\s+at: /.test(l)).slice(0, 150).join('\n'));
if (film) {
  if (!spawnSync('ffmpeg', ['-version']).stdout) spawnSync('sudo', ['apt-get', 'install', '-y', '--no-install-recommends', 'ffmpeg'], { stdio: 'ignore' });
  for (const g of fs.readdirSync(sortie).filter(x => x.startsWith('film-'))) {
    for (const crf of ['20', '22', '24', '25', '27', '29', '31']) {
      const f = spawnSync('ffmpeg', ['-y', '-framerate', '30', '-i', path.join(sortie, g, '%04d.jpg'), '-c:v', 'libx264', ...(crf > 24 ? ['-vf', 'scale=1280:-2'] : []), '-crf', crf, '-preset', 'veryslow', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', path.join(sortie, g + '.mp4')], { encoding: 'utf8' });
      const o = f.status === 0 ? fs.statSync(path.join(sortie, g + '.mp4')).size : 0;
      console.log('FFMPEG', g, f.status, 'crf', crf, o);
      if (f.status || o < 1040000) break;
    }
    fs.rmSync(path.join(sortie, g), { recursive: true });
  }
}
fs.rmSync(profil, { recursive: true, force: true });
if (r.error || !/FILM FIN/.test(j) || /SCRIPT ERROR|SHADER ERROR|FAIL/.test(j)) { console.log(j.slice(-6000)); process.exitCode = 1; }
