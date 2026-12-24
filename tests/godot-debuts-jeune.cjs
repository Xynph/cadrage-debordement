'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// « Les débuts d'un jeune » (maquette B, 14/12/2026) : le vrai moteur prépare une carrière Monde (club 32) où un jeune formé
// au club est convoqué, puis titulaire et marque à la 63e minute (même appel que la fin d'un match officiel), le courrier
// est écrit par le moteur ; le vrai Godot rouvre la partie : fiche du moment dans son courrier (plus de bandeau), « Ouvrir » ouvre l'onglet
// Parcours de sa fiche. CD_DEBUTS_CAPTURES=<dossier> : captures à 1280×720 et 1920×1080.
function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  let jeu = ouvrir();
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    const run = src => jeu.bridge.vm.run(src, 600000);
    const ids = JSON.parse(run('JSON.stringify(S.clubs[S.club].players.slice(0,23).map(p=>String(p.id)))'));
    const jeune = ids[18];
    run(`(()=>{const p=S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(jeune)});p.trainingOrigin={clubId:S.club};p.age=18;})()`);
    const match = (initial, essais, minute) => run(`(()=>{
      // Notes de match comme les écrit enregistrer() : totaux de la saison des joueurs qui ont joué.
      S.matchNotes=S.matchNotes||{saison:S.season,joueurs:{}};S.matchNotes.joueurs=S.matchNotes.joueurs||{};
      for(const id of ${JSON.stringify(essais)}){const j=S.matchNotes.joueurs[id]||(S.matchNotes.joueurs[id]={s:Array(14).fill(0),f:[]});j.s[0]++;j.s[2]+=80;j.s[3]++;}
      const l={pair:[S.club,S.club===0?1:0],score:[17,10],sheets:[{initial:${JSON.stringify(initial)}},{initial:[]}]};
      const notes={joueurs:${JSON.stringify(Object.fromEntries(essais.map(id => [id, { essais: 1, minutes: 80 }])))}};
      const journal=${JSON.stringify(essais.map(id => ({ min: minute, scene: { kind: 'try', team: 0, actor: id } })))};
      nativeSystems.domain('memoireJoueurs').noterDebuts(S,l,notes,0,new Set(${JSON.stringify(initial)}),journal);
      nativeSystems.domain('clubMail').observe();return '';})()`);
    const reste = ids.filter(id => id !== jeune);
    match([...reste.slice(0, 18), jeune, ...reste.slice(18, 22)], [], 0);
    // Quelques semaines plus tard (jours du vrai calendrier), le jeune est titulaire et marque.
    for (let i = 0; i < 16; i++) { try { jeu.regler(jeu.call('advance_day', {})); } catch (e) { break; } }
    match([jeune, ...reste.slice(0, 14), ...reste.slice(14, 22)], [jeune], 63);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    const model = jeu.regler(jeu.call('snapshot'));
    assert.ok(model.clubLife.clubMail.mails.filter(m => m.type === 'debut_jeune').length >= 2, 'courriers écrits par le moteur');
    assert.equal(model.clubLife.memoireJoueurs.debuts.filter(d => d[0] === jeune).length, 3, 'journal rechargé');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

function lancer(profile, autreClub) {
  const graphique = !!process.env.CD_DEBUTS_CAPTURES && !autreClub;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-debuts-jeune.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile, CD_DEBUTS_AUTRE_CLUB: autreClub ? '1' : '' },
    encoding: 'utf8', windowsHide: true, timeout: 600000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /DEBUTS JEUNE : [1-9][0-9]* contrôles, 0 échec/);
}

for (const autreClub of [false, true]) {
  test(autreClub ? 'Débuts d’un jeune : au nouveau club, aucune fiche pour un jeune de l’ancien club' : 'Débuts d’un jeune : fiche dans le courrier, onglet Parcours, à 1280 et 1920', {
    skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
    timeout: 900000,
  }, () => {
    const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-debuts-jeune-'));
    try { preparer(profile); lancer(profile, autreClub); } finally { fs.rmSync(profile, { recursive: true, force: true }); }
  });
}
