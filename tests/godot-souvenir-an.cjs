'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Courrier « Il y a un an » (19/12/2026) : le vrai moteur prépare une carrière Monde (club 32) dont la mémoire du club garde une
// plus large victoire et un essai de jeune de la saison précédente ; le courrier est écrit par le moteur, le vrai Godot rouvre la
// partie : le courrier de la Réception ouvre l'Histoire du club (victoire) ou la fiche du joueur (parcours), sans phrase d'aide.
// CD_SOUVENIR_CAPTURES=<dossier> : captures (hors --headless).
function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  let jeu = ouvrir();
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
    const run = src => jeu.bridge.vm.run(src, 600000);
    const json = src => JSON.parse(run(`JSON.stringify(${src})`));
    // Lettres écrites avant la mémoire longue (30/12/2026) : elles restent dans les boîtes et doivent s'afficher.
    run("globalThis.nativeAncienMemoireLongue=true;''");
    const semaine0 = json('S.worldMode.week');
    run("S.season=2;S.clubMail=null;nativeSystems.domain('clubMail').observe();''");
    const jour = json('S.clubMail.last');
    const [jeune, arrive] = json('S.clubs[S.club].players.slice(18,20).map(p=>String(p.id))');
    const adv = json('S.club===0?1:0');
    run(`S.memoireClub={version:1,saisons:[{saison:1,club:S.club,bilan:[10,0,5],pour:300,contre:200,largeVictoire:{pour:45,contre:7,adversaire:${adv},semaine:10},affluence:null,capitaine:null,joueurs:[]}]};
      S.memoireJoueurs={version:1,debut:null,courant:null,fiches:{zz1:['Aurélien Faux','Pilier',33,null,null,null],[${JSON.stringify(arrive)}]:['Kévin Arrivé','Ailier',24,null,null,null]},mouvements:[[1,S.club,-1,'zz1',11,null,70,'finContrat',null],[1,S.club,1,${JSON.stringify(arrive)},12,null,70,'transfert',null]],saisons:[{saison:1,club:S.club,matchs:20,joueurs:[['zz1',1400,70]]}],frais:[],grand:[],
       debuts:[[${JSON.stringify(jeune)},3,1,9,63,24,10,${adv},60,S.club]],suivi:{[S.club]:1}};S.worldMode.week=11;''`);
    const plus = n => new Date(Date.parse(jour + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
    run(`nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(plus(40))});nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(plus(70))});nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(plus(100))});nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(plus(130))});''`);
    assert.equal(json('S.clubMail.mails.filter(m=>m.type==="souvenir").length'), 4, 'quatre souvenirs écrits par le moteur');
    // Les courriers sont écrits : la mémoire fabriquée et la saison truquée s'effacent (la sauvegarde reste valide).
    run("delete S.memoireClub;delete S.memoireJoueurs;S.season=1;S.worldMode.week="+semaine0+";''");
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    const model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.clubLife.clubMail.mails.filter(m => m.type === 'souvenir').length, 4, 'courriers rechargés');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Courrier « Il y a un an » : lien vers l’Histoire et vers la fiche, à 1280 et 1920', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 900000,
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-souvenir-an-'));
  try {
    preparer(profile);
    const graphique = !!process.env.CD_SOUVENIR_CAPTURES;
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
      '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
      '--script', path.resolve(__dirname, 'godot-souvenir-an.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
      encoding: 'utf8', windowsHide: true, timeout: 600000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    console.log(output.trim());
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output);
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
    assert.match(output, /SOUVENIR AN : [1-9][0-9]* contrôles, 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
