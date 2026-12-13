'use strict';
// Ancien direct (sans bancVersion), en pause, pilier gauche fatigué désigné comme sortant : le banc 2D reste celui de
// main. Aucun remplaçant n'est marqué « Pas 1re ligne », aucune ligne apte n'est éteinte (lien de fiche compris), et
// le moteur rend les options de changement dans la forme de main.
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

test('Ancien direct : banc 2D identique à main quand un pilier est désigné', async t => {
  const jeu = context(4242, { club: 102 });
  let enPause;
  try {
    jeu.toMatch();
    jeu.run(`globalThis.nativeBancVersion = 0;
      try { beginMatch(); } finally { delete globalThis.nativeBancVersion; }
      if (bancRules(S.live)) throw Error('ancien direct attendu');
      delete S.live.pilotage;
      delete S.live.pilotageVersion;
      const coteBanc = S.live.userSide;
      matchPlayer(S.live, coteBanc, S.live.sheets[coteBanc].on[0]).condition = 30;
      pauseMatch();`);
    enPause = jeu.command('snapshot').live;
  } finally {
    jeu.close();
  }
  assert.equal(enPause.paused, true);
  const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
  await t.test('lignes du banc 2D', { skip: process.argv.includes('--projection-seule') || (!godot && 'SDK Godot requis') }, () => {
    const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-banc-ancien-'));
    try {
      const projection = path.join(dossier, 'direct.json');
      fs.writeFileSync(projection, JSON.stringify({ enPause }));
      const resultat = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy',
        '--path', path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-banc-ancien-direct.gd')], {
        env: { ...process.env, CD_BANC_LISTE: projection, CD_GODOT_SELF_TEST: '0' },
        encoding: 'utf8', windowsHide: true, timeout: 150000,
      });
      if (resultat.error) throw resultat.error;
      const journal = resultat.stdout + resultat.stderr;
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
      assert.equal(resultat.status, 0, journal);
      assert.match(journal, /BANC_ANCIEN_DIRECT OK/);
    } finally {
      fs.rmSync(dossier, { recursive: true, force: true });
    }
  });
  // Projection du moteur : options de changement dans la forme de main, ancien direct signalé au banc 2D.
  assert.equal(enPause.ancienBanc, true);
  for (const option of enPause.substitutions) assert.deepEqual(Object.keys(option), ['slot', 'label', 'outId', 'inIds'], 'options de main');
});
