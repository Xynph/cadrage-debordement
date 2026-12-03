'use strict';
// Composition « comme FM », décisions du 03/12/2026 :
//  A. une partie du joueur d'avant ce réglage passe en « Je fais moi-même » au chargement, sauf délégation permanente de
//     la composition cochée par le joueur (« Le staff fait la composition ») ; la feuille en place ne bouge pas ;
//  B. le maintien « historique » des carrières sans réglage n'est posable que par le harnais de test ;
//  C. preuve sur une VRAIE partie ancienne (code de la base, CD_FEUILLE_BASE=<checkout de la base>), chargée par le
//     vrai chemin du jeu : le moteur lancé comme programme, comme le fait engine_bridge.gd.
// Parties déjà créées (accélère un rejeu) : CD_FEUILLE_ANCIENNES=<dossier> contenant manuel/, durable/ et leurs .json.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const readline = require('node:readline');
const { spawn, spawnSync } = require('node:child_process');
const { test } = require('node:test');

const RACINE = path.resolve(__dirname, '..');
const WORKER = path.join(RACINE, 'native/engine/worker.cjs');
const DRAPEAU = 'CD_HARNAIS_FEUILLE_HISTORIQUE';
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-feuille-reprise-'));
process.on('exit', () => fs.rmSync(temp, { recursive: true, force: true }));

// Le moteur du jeu : programme lancé avec --data-dir, une requête JSON par ligne. Environnement sans drapeau du harnais.
async function moteur(dossier, requetes, { harnais = false } = {}) {
  const env = { ...process.env };
  if (harnais) env[DRAPEAU] = '1'; else delete env[DRAPEAU];
  const enfant = spawn(process.execPath, ['--max-old-space-size=4096', WORKER, '--data-dir', dossier], { env, stdio: ['pipe', 'pipe', 'inherit'], windowsHide: true });
  const lignes = readline.createInterface({ input: enfant.stdout })[Symbol.asyncIterator]();
  const reponses = [];
  try {
    let id = 0;
    for (const [command, payload] of [...requetes, ['shutdown', {}]]) {
      enfant.stdin.write(JSON.stringify({ id: ++id, command, payload }) + '\n');
      const { value } = await lignes.next();
      reponses.push(JSON.parse(value));
    }
  } finally { enfant.stdin.end(); await new Promise(r => enfant.exitCode !== null ? r() : enfant.once('exit', r)); }
  return reponses.slice(0, -1);
}

// Partie ancienne : créée par le code de la base (tests/helpers/ancienne-partie.cjs), copiée dans un dossier jetable.
function partieAncienne(cas) {
  const dossier = path.join(temp, cas);
  const pretes = process.env.CD_FEUILLE_ANCIENNES;
  if (pretes && fs.existsSync(path.join(pretes, cas + '.json'))) {
    fs.cpSync(path.join(pretes, cas), dossier, { recursive: true });
    return JSON.parse(fs.readFileSync(path.join(pretes, cas + '.json'), 'utf8'));
  }
  const base = process.env.CD_FEUILLE_BASE;
  if (!base) console.log('Sans CD_FEUILLE_BASE : partie sans réglage créée par le harnais de ce dépôt (même forme).');
  fs.mkdirSync(dossier);
  const r = spawnSync(process.execPath, ['--max-old-space-size=4096', path.join(__dirname, 'helpers/ancienne-partie.cjs'), base || RACINE, dossier, cas], { encoding: 'utf8', windowsHide: true, maxBuffer: 1 << 26 });
  assert.equal(r.status, 0, r.stderr);
  return JSON.parse(r.stdout.trim().split('\n').pop());
}

const feuilleDe = model => [...model.lineup, ...model.reserves];

test('A/C : partie ancienne du joueur → « Je fais moi-même », feuille intacte, jour de match bloqué vers la Composition', async () => {
  const avant = partieAncienne('manuel');
  assert.equal(avant.delegation.lineup, false);
  assert.equal(avant.delegation.matchLineup, true, 'case d’un seul match cochée, pas la délégation permanente');
  assert.equal(avant.feuille.filter(Boolean).length, 22);
  const dossier = path.join(temp, 'manuel');
  const [vue, pause, direct, delegue] = await moteur(dossier, [
    ['snapshot', {}],
    ['advance_until_event', { fromDate: avant.aujourdhui }],
    ['begin_match', {}],
    ['begin_match', { delegated: true, composition: true }],
  ]);
  assert.equal(vue.ok, true, vue.error);
  assert.equal(vue.model.meta.feuilleMode, 'manuel');
  assert.equal(vue.model.decisions.delegation.lineup, false);
  assert.deepEqual(feuilleDe(vue.model), avant.feuille, 'feuille ni vidée ni modifiée');
  assert.deepEqual(vue.model.meta.feuille, { complete: false, compte: 22, requis: 23 });
  assert.equal(pause.ok, true, pause.error);
  assert.equal(pause.model.meta.advanceUntilEvent.stop.kind, 'match');
  assert.match(pause.model.meta.advanceUntilEvent.stop.detail, /Feuille 22\/23/u, 'Continuer s’arrête et mène à la Composition');
  for (const r of [direct, delegue]) {
    assert.equal(r.ok, false, 'coup d’envoi refusé');
    assert.match(r.error, /Complète la feuille\./u);
  }
  // La partie reste lisible et garde son réglage au chargement suivant.
  const [relue] = await moteur(dossier, [['snapshot', {}]]);
  assert.equal(relue.ok, true, relue.error);
  assert.ok(!relue.model.meta.profileError, relue.model.meta.profileError);
  assert.equal(relue.model.meta.feuilleMode, 'manuel');
  assert.deepEqual(feuilleDe(relue.model), avant.feuille);
});

test('A/C : délégation permanente cochée par le joueur → « Le staff fait la composition », feuille intacte au chargement', async () => {
  const avant = partieAncienne('durable');
  assert.equal(avant.delegation.lineup, true);
  const [vue] = await moteur(path.join(temp, 'durable'), [['snapshot', {}]]);
  assert.equal(vue.ok, true, vue.error);
  assert.equal(vue.model.meta.feuilleMode, 'staff');
  assert.equal(vue.model.decisions.delegation.lineup, true);
  assert.deepEqual(feuilleDe(vue.model), avant.feuille, 'le chargement ne recompose pas');
  assert.equal(vue.model.meta.feuille.complete, true);
});

// Partie enregistrée en plein match délégué par une version précédente : la composition de ce match (matchLineup) ne
// compte pas ; seule la délégation permanente cochée par le joueur donne « Le staff fait la composition ».
for (const [cas, durable] of [['durable-match', true], ['manuel-match', false]]) {
  test(`A/C : partie ancienne enregistrée en plein match délégué, délégation permanente ${durable ? 'cochée → staff' : 'non cochée → manuel'}`, async () => {
    const avant = partieAncienne(cas);
    assert.equal(avant.live, true, 'enregistrée en plein match');
    assert.equal(avant.delegation.matchLineup, true, 'composition de ce match confiée au staff');
    assert.equal(avant.delegation.lineup, durable);
    const [vue] = await moteur(path.join(temp, cas), [['snapshot', {}]]);
    assert.equal(vue.ok, true, vue.error);
    assert.ok(!vue.model.meta.profileError, vue.model.meta.profileError);
    assert.ok(vue.model.live, 'le match reprend');
    assert.equal(vue.model.meta.feuilleMode, durable ? 'staff' : 'manuel');
    assert.equal(vue.model.decisions.delegation.lineup, durable);
  });
}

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
