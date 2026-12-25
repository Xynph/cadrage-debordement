'use strict';
// « Continuer » jusqu'au prochain événement : interface Godot réelle + worker réel, carrière Monde au 13/07/2026.
//   0. tests/godot-continuer-arrivee.gd : où arrive Continuer (règles pures, 3 sauvegardes) ; libellé fixe, sans destination.
//   0b. tests/godot-continuer-parcours.gd : parcours réel jusqu'au premier match, arrivées variées.
//   0c. tests/godot-action-obligatoire.gd : bouton rouge « ACTION À FAIRE » et avance bloquée tant qu'un courrier obligatoire attend.
//   0d. tests/godot-bulle-bouton-rouge.gd : la bulle de Gabi (spontanée ou manuelle) ne recouvre jamais le bouton rouge, 2560/1920/1280.
//   1. tests/godot-career-progression.gd : choix du bouton principal (« Continuer »), « Jour suivant » d'un seul
//      jour, jamais le jour d'un match, réglages d'arrêt transmis au moteur.
//   2. tests/godot-continuer.gd : clic sur « Continuer », panneau de progression, arrêt motivé, « + 1 j » et
//      Ctrl+J, « Arrêter » au milieu d'une avance.
// Moteur seul (règle d'arrêt, équivalence avec N « Jour suivant ») : tests/continuer-evenement-monde.cjs.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { lancer: enParallele } = require('./helpers/deux-a-la-fois.cjs');
const { describe, test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE;
const arguments_ = script => ['--headless', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, script)];
const environnement = env => ({ ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', ...env });
const journal = output => console.log(output.trim().split('\n').filter(l => /CD_CONTINUER|contrôles|FAIL|ERROR/.test(l)).join('\n'));
const controler = (result, output) => {
  assert.equal(result.status, 0, (result.signal ? 'signal ' + result.signal + '\n' : '') + output.slice(-6000));
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
};
const lancer = async (script, env = {}, timeout = 120000) => {
  const result = await enParallele(godot, arguments_(script), { env: environnement(env), timeout });
  journal(result.output);
  if (result.error) throw result.error;
  controler(result, result.output);
  return result.output;
};
const profilNeuf = async travail => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-continuer-'));
  try { await travail(profile); } finally { fs.rmSync(profile, { recursive: true, force: true }); }
};

// Huit clubs indépendants (une carrière neuve chacun), partagés entre deux jeux simultanés, chacun avec son profil : mêmes clubs, mêmes
// contrôles, deux cœurs au lieu d'un (25/12/2026 : ≈ 30 min l'un après l'autre). Le balayage des écrans se fait une fois, sur le club 29.
// La répartition des arrivées se juge sur les huit clubs réunis, mêmes seuils que godot-continuer-parcours.gd à partir de six clubs.
const MOITIES = ['29,102,77,41', '7,55,13,17'];
async function parcours(clubs, rang, racine) {
  const profil = path.join(racine, 'jeu-' + rang), arrivees = path.join(racine, 'arrivees-' + rang + '.json');
  fs.mkdirSync(profil);
  const result = await enParallele(godot, arguments_('godot-continuer-parcours.gd'), { timeout: 4800000,
    env: environnement({ CD_GODOT_DATA_DIR: profil, CD_CONTINUER_CLUBS: clubs, CD_CONTINUER_ARRIVEES: arrivees, CD_CONTINUER_BALAYAGE: rang === 0 ? '1' : '0' }) });
  journal(result.output);
  if (result.error) throw result.error;
  controler(result, result.output);
  assert.match(result.output, /Parcours de Continuer · \d+ contrôles réussis/);
  return JSON.parse(fs.readFileSync(arrivees, 'utf8'));
}

// Deux tests à la fois : les autres contrôles passent pendant que la moitié la plus longue finit.
describe('Continuer', { concurrency: 2 }, () => {
  const moities = MOITIES.map(() => { const m = {}; m.arrivees = new Promise((resolve, reject) => Object.assign(m, { resolve, reject })); m.arrivees.catch(() => {}); return m; });
  for (const [rang, clubs] of MOITIES.entries()) test(`« Continuer » dans le vrai jeu, clubs ${clubs} : arrivées variées, libellé fixe, arrêts obligatoires intacts`, { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 4900000 }, () => profilNeuf(async racine => {
    try { moities[rang].resolve(await parcours(clubs, rang, racine)); } catch (e) { moities[rang].reject(e); throw e; }
  }));

  test('Bouton principal « Continuer » et « Jour suivant » (règles d’interface)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, async () => {
    const output = await lancer('godot-career-progression.gd');
    assert.match(output, /Parcours quotidien Godot · \d+ contrôles réussis/);
  });

  test('Arrivée de « Continuer » : arrêts obligatoires intacts, du neuf seulement, choix déterministe, mémoire', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, async () => {
    const output = await lancer('godot-continuer-arrivee.gd');
    assert.match(output, /Arrivée de Continuer · contrôles réussis/);
  });

  test('Courrier obligatoire : bouton rouge « ACTION À FAIRE », aucune avance tant que l’action n’est pas faite', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => profilNeuf(async profile => {
    const output = await lancer('godot-action-obligatoire.gd', { CD_GODOT_DATA_DIR: profile }, 480000);
    assert.match(output, /Action obligatoire Godot · \d+ contrôles réussis/);
  }));

  test('Bulle de Gabi : jamais sur le bouton rouge « ACTION À FAIRE » (2560, 1920, 1280)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 900000 }, () => profilNeuf(async profile => {
    const output = await lancer('godot-bulle-bouton-rouge.gd', { CD_GODOT_DATA_DIR: profile }, 720000);
    assert.match(output, /Bulle et bouton rouge Godot · \d+ contrôles réussis/);
  }));

  test('« Continuer » dans le jeu : panneau, arrêt motivé, « Arrêter », « Jour suivant » encore là', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 600000 }, () => profilNeuf(async profile => {
    const output = await lancer('godot-continuer.gd', { CD_GODOT_DATA_DIR: profile }, 480000);
    assert.match(output, /Continuer Godot · \d+ contrôles réussis/);
  }));

  test('« Continuer » dans le vrai jeu : répartition des arrivées sur les huit clubs', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 4900000 }, async () => {
    const tous = (await Promise.all(moities.map(m => m.arrivees))).flat(), occasionnelles = tous.filter(e => e !== 'Bureau'), ailleurs = occasionnelles.filter(e => e !== 'Réception');
    const part = (n, total) => n / Math.max(1, total), pct = v => Math.round(v * 100) + ' %';
    const bureau = part(tous.length - occasionnelles.length, tous.length), reception = part(occasionnelles.length - ailleurs.length, occasionnelles.length);
    const autres = [...new Set(occasionnelles)];
    console.log(`CD_CONTINUER répartition des huit clubs : ${tous.length} arrivées, Bureau ${pct(bureau)}, Réception ${pct(reception)} des occasionnelles, ailleurs ${pct(part(ailleurs.length, tous.length))}, ${autres.length} écrans`);
    assert.ok(bureau >= 0.4 && bureau <= 0.6, `Bureau : ${pct(bureau)} des ${tous.length} arrivées ordinaires (entre 40 % et 60 %)`);
    assert.ok(reception <= 0.45, `Réception : ${pct(reception)} des ${occasionnelles.length} arrivées occasionnelles (≤ 45 %)`);
    assert.ok(autres.length >= 5, 'Au moins 5 écrans occasionnels différents : ' + autres);
    assert.ok(part(ailleurs.length, tous.length) >= 0.25, `Au moins 25 % des clics ailleurs qu'au Bureau ou à la Réception : ${pct(part(ailleurs.length, tous.length))}`);
  });
});
