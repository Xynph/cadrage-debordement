'use strict';
// Capture de la page Personnalisation avec un fichier factice actif (recette de l'Accueil recopiée, une capture ajoutée).
// usage (depuis le worktree) : node capture-fichier-actif.cjs <dossier des captures>
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = process.cwd();
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-atelier-ecrans-accueil-'));
try {
  fs.mkdirSync(path.join(profil, 'PrototypeGodot'));
  fs.writeFileSync(path.join(profil, 'PrototypeGodot', 'donnees.json'), JSON.stringify({ protocol: 1, seed: 271, clock: Date.UTC(2026, 6, 1), store: { 'identity-pack-champ-creation': 'recette-pack-retire' } }));
  const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080',
    '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.join(__dirname, 'rl27-capture-actif.gd')], {
    cwd: racine, encoding: 'utf8', timeout: 420000,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath,
      CD_GODOT_DATA_DIR: profil, CD_ACCUEIL_DA_CAPTURES: path.resolve(process.argv[2]), CD_ACCUEIL_DA_SIZE: '1920x1080' },
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  console.log(journal.split('\n').filter(l => /ACCUEIL_DA|CHEC|FAIL|SCRIPT ERROR|Parse Error/.test(l)).join('\n').slice(-3000));
  process.exitCode = r.status ?? 1;
} finally {
  fs.rmSync(profil, { recursive: true, force: true });
}
