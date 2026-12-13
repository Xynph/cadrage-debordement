'use strict';
// Composition « comme FM », décisions du 03/12/2026 :
//  A. une partie du joueur d'avant ce réglage passe en « Je fais moi-même » au chargement, sauf délégation permanente de
//     la composition cochée par le joueur (« Le staff fait la composition ») ; la feuille en place ne bouge pas ;
//  B. le maintien « historique » des carrières sans réglage n'est posable que par le harnais de test ;
//  C. preuve sur une VRAIE partie ancienne (code de la base, CD_FEUILLE_BASE=<checkout de la base>), chargée par le
//     vrai chemin du jeu : le moteur lancé comme programme, comme le fait engine_bridge.gd.
// Parties déjà créées (accélère un rejeu) : CD_FEUILLE_ANCIENNES=<dossier> contenant manuel/, durable/ et leurs .json.
// Partie 5/5 (découpe pour le délai CI) ; aides dans helpers/feuille-reprise-commun.cjs.
const { test } = require('node:test');
const { assert, fs, os, path, readline, spawn, spawnSync, RACINE, WORKER, DRAPEAU, temp, moteur, partieAncienne, feuilleDe } = require('./helpers/feuille-reprise-commun.cjs');

test('B : le jeu ne peut pas produire « historique » ; seul le harnais le pose', async () => {
  // Lecture : le jeu lance le moteur comme programme, sans le drapeau ; aucun module du jeu ne le charge ni ne lit le drapeau.
  const bridge = fs.readFileSync(path.join(RACINE, 'native/godot/engine_bridge.gd'), 'utf8');
  assert.match(bridge, /OS\.execute_with_pipe\(node_path, PackedStringArray\(NODE_MEMORY_ARGS \+ \[worker_path, "--events", "--data-dir", data_dir\]\)/);
  const fichiers = [];
  const parcourir = d => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) { if (!['art', '.godot', 'node_modules'].includes(e.name)) parcourir(p); } else if (/\.(c?js|gd|tscn|cfg|json)$/.test(e.name)) fichiers.push(p); } };
  for (const d of ['native', 'dist']) parcourir(path.join(RACINE, d));
  for (const f of fichiers) {
    if (path.resolve(f) === WORKER) continue;
    const texte = fs.readFileSync(f, 'utf8');
    assert.ok(!texte.includes(DRAPEAU), 'drapeau du harnais lu par le jeu : ' + f);
    assert.ok(!/require\([^)]*worker(\.cjs)?['"]\)/.test(texte), 'module du jeu qui charge le moteur comme bibliothèque : ' + f);
  }
  const source = fs.readFileSync(WORKER, 'utf8');
  assert.equal(source.split(DRAPEAU).length - 1, 3, 'drapeau : posé (bibliothèque) et lu (programme) seulement');
  // Contrôle : un processus qui charge le moteur comme bibliothèque (harnais) pose le drapeau ; le moteur du jeu non.
  const env = { ...process.env }; delete env[DRAPEAU];
  const lu = spawnSync(process.execPath, ['-e', `require(${JSON.stringify(WORKER)});process.stdout.write(String(process.env.${DRAPEAU}))`], { env, encoding: 'utf8' });
  assert.equal(lu.stdout, '1');
  // Le jeu : nouvelle carrière sans réglage envoyé → « Je fais moi-même » ; le harnais : historique.
  const jeu = path.join(temp, 'jeu'), harnais = path.join(temp, 'harnais');
  fs.mkdirSync(jeu); fs.mkdirSync(harnais);
  const [cree] = await moteur(jeu, [['new_career', { mode: 'world-champ', club: 102 }]]);
  assert.equal(cree.ok, true, cree.error);
  assert.equal(cree.model.meta.feuilleMode, 'manuel');
  const [test] = await moteur(harnais, [['new_career', { mode: 'world-champ', club: 102 }]], { harnais: true });
  assert.equal(test.ok, true, test.error);
  assert.equal(test.model.meta.feuilleMode, 'historique');
  // La partie de test rouverte par le jeu (sans drapeau) passe en manuel : rien de la sauvegarde ne garde « historique ».
  const [rouverte] = await moteur(harnais, [['snapshot', {}]]);
  assert.equal(rouverte.model.meta.feuilleMode, 'manuel');
});
