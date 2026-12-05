'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

test('Banc 2D et Équipe : entrants du moteur au poste du pilier fatigué, en jeu puis en pause', async t => {
  const jeu = context(4242, { club: 102 });
  let enJeu, enPause;
  try {
    jeu.toMatch();
    jeu.run(`beginMatch();
      delete S.live.pilotage;
      delete S.live.pilotageVersion;
      const coteBanc = S.live.userSide;
      matchPlayer(S.live, coteBanc, S.live.sheets[coteBanc].on[0]).condition = 30;`);
    enJeu = jeu.command('snapshot').live;
    jeu.run('pauseMatch()');
    enPause = jeu.command('snapshot').live;
  } finally {
    jeu.close();
  }
  assert.equal(enJeu.paused, false);
  assert.equal(enPause.paused, true);
  const autorises = enPause.substitutions[0].inIds;
  assert.ok(autorises.length > 0 && autorises.length < enPause.reserves.length);
  assert.ok(enPause.reserves.some(j => j.dispo === 'dispo' && !autorises.includes(j.id)));
  const postesDesTroisPremiers = enPause.reserves.slice(0, 3).map(j =>
    enPause.substitutions.filter(option => option.inIds.includes(j.id)).length);
  t.diagnostic('Postes ouverts aux trois réservistes du scénario banc-lisible : ' + postesDesTroisPremiers.join(', '));
  assert.deepEqual(enJeu.substitutions[0].inIds, []);
  assert.deepEqual(enJeu.substitutions[0].eligibleIds, autorises);

  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  await t.test('lignes du banc et tuiles de la fenêtre Équipe', {
    skip: process.argv.includes('--projection-seule') || (!godot && 'SDK Godot requis'),
  }, () => {
    const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-entrants-'));
    try {
      const projection = path.join(dossier, 'direct.json');
      fs.writeFileSync(projection, JSON.stringify({ enJeu, enPause }));
      const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy',
        '--path', path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-banc-liste-moteur.gd')], {
        env: { ...process.env, CD_BANC_LISTE: projection, CD_GODOT_SELF_TEST: '0' },
        encoding: 'utf8', windowsHide: true, timeout: 150000,
      });
      if (resultat.error) throw resultat.error;
      const journal = resultat.stdout + resultat.stderr;
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
      assert.equal(resultat.status, 0, journal);
      assert.match(journal, /BANC_LISTE_MOTEUR OK/);
    } finally {
      fs.rmSync(dossier, { recursive: true, force: true });
    }
  });
});
