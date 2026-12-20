'use strict';
// Lettre de niveau de NOTRE effectif : l'écran (notation_staff.gd) et le moteur (caps-joueurs.cjs, qui fonde les « caps »)
// doivent donner la même lettre à chaque joueur, sinon une pastille de cap annoncerait une lettre que l'Effectif ne montre pas.
// Vraie carrière Monde (club 102) après quelques semaines ; le modèle réel et les lettres du moteur sont écrits dans un fichier,
// le vrai Godot relit ce modèle et compare joueur par joueur (voir godot-caps-reference.gd).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE;
const depot = path.resolve(__dirname, '..');

test('Caps : la lettre du moteur est celle de l’Effectif, pour chaque joueur de notre effectif', {
  skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000,
}, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-godot-caps-ref-'));
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  try {
    let model = M.creer(jeu, 102);
    for (let semaine = 0; semaine < 4; semaine++) model = M.jusquALaSemaineSuivante(jeu, model);
    model = jeu.call('snapshot');
    const attendu = JSON.parse(jeu.bridge.vm.run(`(()=>{
      const T=nativeSystems.domain('capsJoueurs')._tests, club=S.clubs[S.club];
      const nc=typeof CDNiveauCalcule!=='undefined'?CDNiveauCalcule:niveauCalculeModule;
      const ref=T.referenceClub(S,club.players), lettres={}, valeurs={};
      for(const p of club.players){const n=nc.niveauJoueur(T.vu(p));if(n&&typeof n.niveau==='number'&&Number.isFinite(n.niveau)){const v=n.niveau+T.erreur(S)*T.empreinte(T.graineClub(S.club)+'|'+p.id+'|n');valeurs[p.id]=[n.niveau,v];lettres[p.id]=T.indice(v,ref);}}
      return JSON.stringify({ref,jugement:T.jugement(S),erreur:T.erreur(S),lettres,valeurs});})()`, 600000));
    assert.ok(Object.keys(attendu.lettres).length >= 20, 'effectif du moteur lu');
    const fichier = path.join(dossier, 'reference.json');
    fs.writeFileSync(fichier, JSON.stringify({ model, attendu }));
    const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--log-file', path.join(dossier, 'godot.log'),
      '--path', path.join(depot, 'native/godot'), '--script', path.join(__dirname, 'godot-caps-reference.gd')], {
      cwd: depot, encoding: 'utf8', windowsHide: true, timeout: 600000,
      env: { ...process.env, CD_CAPS_REFERENCE: fichier, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0' },
    });
    if (resultat.error) throw resultat.error;
    const journal = (resultat.stdout || '') + (resultat.stderr || '');
    console.log(journal.split('\n').filter(l => /CAPS REFERENCE|ECART/.test(l)).join('\n'));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.equal(resultat.status, 0, journal.slice(-4000));
    assert.match(journal, /CAPS REFERENCE : \d+ joueurs comparés, 0 écart/, journal.slice(-4000));
  } finally {
    jeu.fermer();
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
