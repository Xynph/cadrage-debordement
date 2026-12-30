'use strict';
// Mémoire longue (30/12/2026) en vrai Godot : lettres souvenir à 1, 2, 3 et 5 ans écrites par le moteur (titre, montée, records,
// sélection, victoires marquantes), Club › Histoire › Souvenirs avec les beaux moments, bande Reprise du Bureau. Rien de coupé.
// CD_SOUVENIR_CAPTURES=<dossier> : captures (hors --headless).
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    const run = src => jeu.bridge.vm.run(src, 600000), json = src => JSON.parse(run(`JSON.stringify(${src})`));
    const semaine0 = json('S.worldMode.week');
    run("S.courrierSansLimite={version:2};S.clubMail=null;nativeSystems.domain('clubMail').observe();''");
    const jour = json('S.clubMail.last');
    const [a, b] = json('S.clubs[S.club].players.slice(16,18).map(p=>({id:String(p.id),nom:p.name}))');
    const faits = [
      [2, { genre: 'titre', info: 'elite', adversaire: 5, pour: 27, contre: 20, semaine: 4 }], [3, { genre: 'montee', info: 'elite', champion: true, adversaire: 6, pour: 31, contre: 12, semaine: 4 }],
      [4, { genre: 'selection', info: 'ITA', joueur: a, semaine: 4 }], [6, { genre: 'record', info: 'toi', adversaire: 7, pour: 62, contre: 5, semaine: 4 }],
      [2, { genre: 'derby', info: '', adversaire: 8, pour: 19, contre: 16, semaine: 12 }], [3, { genre: 'record', info: 'matchs', joueur: b, pour: 312, adversaire: 9, semaine: 12 }],
      [4, { genre: 'large', info: '', adversaire: 10, pour: 48, contre: 3, semaine: 12 }], [6, { genre: 'arrachee', info: '', adversaire: 11, pour: 21, contre: 20, semaine: 12 }],
    ];
    // Un fait à la fois : la lettre qu'on veut voir, au délai voulu ; la dernière est datée du jour (bande Reprise).
    faits.forEach(([saison, x], i) => run(`S.memoireClub={version:1,saisons:[]};S.season=1;nativeSystems.domain('memoireClub').moment(S,${JSON.stringify({ saison: 1, date: '2026-08-0' + (i + 1), ...x })});
      S.season=${saison};S.worldMode.week=${x.semaine};S.clubMail.memo.lastType={};delete S.clubMail.memo.souvenirsSaison;nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(jour)});''`));
    assert.equal(json("S.clubMail.mails.filter(m=>m.type==='souvenir').length"), faits.length, 'huit lettres écrites par le moteur');
    // Les lettres sont écrites : la saison truquée s'efface, les moments restent dans la mémoire du club.
    run(`S.season=1;S.worldMode.week=${semaine0};S.memoireClub={version:1,saisons:[]};''`);
    faits.forEach(([, x], i) => run(`nativeSystems.domain('memoireClub').moment(S,${JSON.stringify({ saison: 1, date: '2026-08-0' + (i + 1), ...x })});''`));
    run(`nativeSystems.domain('memoireClub').souvenir(S,{saison:1,date:'2026-08-05',adversaire:12,pour:6,contre:41,genre:'lourde',joueur:null,mail:''});''`);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Mémoire longue : lettres, page Souvenirs et bande Reprise, à 1280, 1920 et 2560', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000,
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-memoire-longue-'));
  try {
    preparer(profile);
    const graphique = !!process.env.CD_SOUVENIR_CAPTURES;
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-memoire-longue.gd'),
    ], { env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile }, encoding: 'utf8', windowsHide: true, timeout: 600000 });
    // Machine sans synthèse vocale (captures en ligne) : ligne du moteur Godot, sans rapport avec l'écran.
    const output = ((result.stdout || '') + (result.stderr || '')).replace(/^ERROR: Parameter "synth" is null\.$/gm, '');
    console.log(output.trim());
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output);
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /MÉMOIRE LONGUE : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
