'use strict';
// Ancien direct (sans bancVersion) : fenêtre Équipe du vrai Godot sur la projection du vrai moteur, poste de talonneur
// choisi, en jeu puis en pause. Le banc est estompé comme sur main (tests/godot-equipe-ancien-direct.gd).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

test('Ancien direct : fenêtre Équipe estompée comme sur main', async t => {
  const jeu = context(4242, { club: 102 });
  let enJeu, enPause;
  try {
    jeu.toMatch();
    jeu.run(`globalThis.nativeBancVersion = 0;
      try { beginMatch(); } finally { delete globalThis.nativeBancVersion; }
      if (bancRules(S.live)) throw Error('ancien direct attendu');
      delete S.live.pilotage;
      delete S.live.pilotageVersion;`);
    enJeu = jeu.command('snapshot').live;
    jeu.run('pauseMatch()');
    enPause = jeu.command('snapshot').live;
  } finally {
    jeu.close();
  }
  assert.equal(enJeu.paused, false);
  assert.equal(enPause.paused, true);
  assert.ok(enJeu.substitutions.every(o => o.inIds.length === 0), 'hors pause : aucun entrant (main)');
  const talonneur = enPause.substitutions.find(o => o.slot === 1).inIds;
  assert.ok(enPause.reserves.some(j => j.dispo === 'dispo' && !talonneur.includes(j.id)), 'un remplaçant prêt hors du poste de talonneur');
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  await t.test('tuiles de la fenêtre Équipe', { skip: process.argv.includes('--projection-seule') || (!godot && 'SDK Godot requis') }, () => {
    const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-equipe-ancien-'));
    try {
      const projection = path.join(dossier, 'direct.json');
      fs.writeFileSync(projection, JSON.stringify({ enJeu, enPause }));
      const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy',
        '--path', path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-equipe-ancien-direct.gd')], {
        env: { ...process.env, CD_EQUIPE_ANCIEN: projection, CD_GODOT_SELF_TEST: '0' },
        encoding: 'utf8', windowsHide: true, timeout: 150000,
      });
      if (resultat.error) throw resultat.error;
      const journal = resultat.stdout + resultat.stderr;
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-3000));
      assert.equal(resultat.status, 0, journal.slice(-3000));
      assert.match(journal, /EQUIPE_ANCIEN_DIRECT OK/);
    } finally {
      fs.rmSync(dossier, { recursive: true, force: true });
    }
  });
});
