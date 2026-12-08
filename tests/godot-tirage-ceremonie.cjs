'use strict';
// Tirage au sort en cérémonie (maquettes A et C, choix du 08/12/2026) dans le vrai jeu : courrier, « Voir le tirage »,
// une boule, « Tout tirer », sortie par le fil d'Ariane, trois tailles sans défilement. Godot réel + worker réel,
// carrière Monde. Les cérémonies affichées sont produites par le vrai module (native/engine/tirages-projection.cjs) à
// partir d'un vrai tirage du moteur (Coupe Élite de la saison 2) et du vrai Mondial 2031 tiré par le jeu.
// CD_TIRAGE_CAPTURES=<dossier> : captures (rendu fenêtré).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const P = require('../native/engine/tirages-projection.cjs');
const C = require('../native/engine/world-competitions.cjs').factory();
const R = require('../native/engine/world-registry.json');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

const CLUB = 0;
function ceremonies() {
  // Comme annualEurope en saison 2 : participants, têtes de série (une par poule), ordre de tirage mélangé.
  const participants = R.initialEurope.champions.flat();
  const protegees = R.initialEurope.champions.map(p => p[0]);
  const order = participants.slice().sort((a, b) => ((a * 7919) % 97) - ((b * 7919) % 97));
  const clubs = R.clubs.map(c => ({ id: c.id, leagueId: c.leagueId, shield: c.shield ?? null }));
  const pools = C.drawPools({ competitionId: 'champions', clubs: R.clubs, participants, protectedIds: protegees, order });
  const europe = P.europe({ season: 2, annee: 2027, club: CLUB, clubs, coupes: { champions: { participants, protegees, pools, premier: '2027-10-16', politique: null } } });
  const mondial = P.mondialDuJour('2027-11-14');
  assert.equal(europe.length, 1); assert.equal(mondial.length, 1);
  assert.ok(europe[0].engage, 'le club du test est engagé');
  return { europe, mondial };
}

test('Tirage au sort : courrier, cérémonie A (coupe) et C (Mondial), trois tailles', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-idees-tirages-'));
  try {
    const fixture = path.join(profil, 'tirages.json');
    fs.writeFileSync(fixture, JSON.stringify(ceremonies()));
    const captures = (process.env.CD_TIRAGE_CAPTURES || '').trim();
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-tirage-ceremonie.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '12345', CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_TIRAGE_FIXTURE: fixture, CD_TIRAGE_CLUB: String(CLUB), CD_TIRAGE_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: captures ? 1500000 : 600000,
    });
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /TIRAGE_CEREMONIE|FAIL|ERROR|CAPTURE/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.equal(r.status, 0, sortie.slice(-6000));
    assert.match(sortie, /TIRAGE_CEREMONIE \d+ controles, 0 echec/);
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
