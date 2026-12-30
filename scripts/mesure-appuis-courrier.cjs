'use strict';
// Mesure : appuis sur « Continuer » pour lire le courrier, par semaine et par rythme, dans le vrai jeu (Godot + moteur).
//   CD_GODOT_EXECUTABLE=… node scripts/mesure-appuis-courrier.cjs [--rythme express,equilibre,complet] [--semaines 10]
//     [--club 102] [--depart premiers-clubs] [--graine 3] [--duree 500] [--detail]
// Avant / après : lancer le même script dans deux copies du dépôt, mêmes options (même carrière).
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const opt = (nom, defaut) => { const i = process.argv.indexOf('--' + nom); return i < 0 ? defaut : process.argv[i + 1]; };
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const racine = path.resolve(__dirname, '..');
for (const rythme of opt('rythme', 'express,equilibre,complet').split(',')) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-appuis-'));
  const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.join(racine, 'native/godot'), '--script', path.join(__dirname, 'mesure-appuis-courrier.gd')], {
    encoding: 'utf8', timeout: (Number(opt('duree', '500')) + 80) * 1000, maxBuffer: 1 << 28,
    env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_GODOT_SEED: opt('graine', '3'), CD_HARNAIS_COURRIER_LU: '0', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_HARNAIS_PRESSE_ARRIVEE: '1',
      CD_APPUIS_RYTHME: rythme, CD_APPUIS_SEMAINES: opt('semaines', '10'), CD_APPUIS_CLUB: opt('club', '102'), CD_APPUIS_DEPART: opt('depart', 'premiers-clubs'), CD_APPUIS_DUREE: opt('duree', '500') },
  });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (process.argv.includes('--detail')) console.log(journal.split('\n').filter(l => /^APPUI |SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
  console.log(journal.split('\n').find(l => l.startsWith('APPUIS ')) || 'ÉCHEC ' + rythme + '\n' + journal.slice(-3000));
  fs.rmSync(profil, { recursive: true, force: true });
}
