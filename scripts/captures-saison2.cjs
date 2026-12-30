'use strict';
// Écrans d'une deuxième saison dans le vrai jeu : joue une carrière Monde neuve jusqu'à la saison 2
// (scripts/carriere-saison2.cjs), la reprend dans Godot à trois moments et photographie les écrans.
//   bash ci/en-ligne.sh --captures saison-deux
// CD_S2_OUTPUT=<dossier>, CD_S2_GRAINE (7), CD_S2_CLUB (102), CD_S2_CARRIERE=<dossier déjà joué>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { generer } = require('./carriere-saison2.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_S2_OUTPUT || 'temp/captures-saison2');
let carriere = process.env.CD_S2_CARRIERE;
if (!carriere) {
  carriere = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-saison2-'));
  generer(carriere, { graine: Number(process.env.CD_S2_GRAINE || 7), club: Number(process.env.CD_S2_CLUB || 102) });
}
let echec = false;
for (const [moment, fichier] of [['fin', 'fin'], ['juillet', 'juillet'], ['saison2', 'saison2']]) {
  for (const taille of moment === 'fin' ? ['720', '1080', '1440'] : ['720', '1080']) {
    const dossier = path.join(sortie, moment);
    fs.mkdirSync(dossier, { recursive: true });
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-saison2-profil-'));
    const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
      '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, '../tests/d29-saison2.gd')], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
        CD_HARNAIS_NEGO_CLASSIQUE: '0', CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil,
        CD_PLANCHER_CAPTURES: dossier, CD_PLANCHER_TAILLE: taille, CD_S2_MOMENT: moment,
        CD_S2_SAUVEGARDE: path.join(carriere, fichier + '.json') },
      encoding: 'utf8', windowsHide: true, timeout: 600000, maxBuffer: 1 << 28,
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(`== ${moment} ${taille}\n` + journal.split('\n').filter(l => /^(S2|PLANCHER-TOUS-DEFAUT|FAIL)|SCRIPT ERROR|Parse Error/.test(l)).join('\n'));
    if (r.error || !/S2 : parcours terminé/.test(journal) || /SCRIPT ERROR|Parse Error/.test(journal)) { echec = true; console.log(journal.slice(-3000)); }
    fs.rmSync(profil, { recursive: true, force: true });
  }
}
process.exit(echec ? 1 : 0);
