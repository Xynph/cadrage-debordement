'use strict';
// Tirage au sort en cérémonie (maquettes A et C, choix du 08/12/2026) dans le vrai jeu : courrier, « Voir le tirage »,
// une boule, « Tout tirer », sortie par le fil d'Ariane, trois tailles sans défilement. Godot réel + worker réel,
// carrière Monde.
//   - Coupe (A) : vraie carrière (graine 7, club 0) jouée par le vrai moteur jusqu'au début de la saison 2 (passage
//     saison 1 → 2), sauvegarde importée dans Godot ; rien d'injecté : le courrier et la cérémonie viennent du jeu.
//   - Mondial (C) : l'édition 2031, la première tirée par le jeu (servie à partir du 14/11/2027), produite par le vrai
//     module (native/engine/tirages-projection.cjs) et posée sur le modèle.
// CD_TIRAGE_CAPTURES=<dossier> : captures (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const P = require('../native/engine/tirages-projection.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

const GRAINE = 7, CLUB = 0;

// Début de la saison 2 d'une vraie carrière : sauvegarde du jeu et cérémonie servie par le worker.
function carriere() {
  const { ouvrirSaison } = require('./helpers/carriere-reprise.cjs');
  const { jeu, model } = ouvrirSaison({ graine: GRAINE, saison: 2, carriere: { club: CLUB } });
  try {
    // Le pont rapide des simulations sert un modèle allégé : même lecture que le worker (tirageEurope puis projection).
    const run = src => jeu.bridge.vm.run(src);
    const entree = JSON.parse(run('JSON.stringify(CDWorldCareer.tirageEurope(S))'));
    const europe = P.europe(entree);
    const engagee = europe.filter(c => c.engage);
    const jour = run('CDWorldCareer.calendarToday(S)');
    console.log(`SAISON 2 : ${jour}, club ${run('S.club')}, coupes ${europe.map(c => c.id + (c.engage ? '*' : '')).join(' ')}`);
    assert.equal(engagee.length, 1, 'saison 2 : une coupe tirée où le club est engagé');
    assert.equal(jour >= engagee[0].depuis, true, 'cérémonie servie dès le début de la saison');
    const tirageMoteur = JSON.parse(run("JSON.stringify((S.clubMail?.mails||[]).filter(m=>m.type==='tirage').map(m=>m.date))"));
    console.log(`SAISON 2 : courriers « tirage » du moteur : ${JSON.stringify(tirageMoteur)}`);
    return { sauvegarde: jeu.call('export').meta.exportText, europe };
  } finally { jeu.fermer?.(); }
}

test('Tirage au sort : courrier, cérémonie A (coupe) et C (Mondial), trois tailles', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-idees-tirages-'));
  try {
    const { sauvegarde, europe } = carriere();
    const mondial = P.mondialDuJour('2027-11-14');
    assert.equal(mondial.length, 1);
    const fixture = path.join(profil, 'tirages.json'), save = path.join(profil, 'saison2.json');
    fs.writeFileSync(fixture, JSON.stringify({ europe, mondial }));
    fs.writeFileSync(save, sauvegarde);
    const captures = (process.env.CD_TIRAGE_CAPTURES || '').trim();
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-tirage-ceremonie.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_TIRAGE_FIXTURE: fixture, CD_TIRAGE_SAUVEGARDE: save, CD_TIRAGE_CLUB: String(CLUB), CD_TIRAGE_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: captures ? 1500000 : 600000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /TIRAGE_CEREMONIE|FAIL|ERROR|CAPTURE|COURRIER/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /TIRAGE_CEREMONIE \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
