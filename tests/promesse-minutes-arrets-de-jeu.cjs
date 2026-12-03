'use strict';

const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const h = context(827381, { club: 102, career: { start: 'veille' } });
try {
  const { run } = h.toMatch();
  assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
  run('const titulaire = starters().find(p => !p.injury).id; const suivi = () => player(titulaire).satisfaction');
  assert.equal(run('PROMISE_MINUTES.titulaire'), 200);
  assert.equal(run('makePlayingPromise(titulaire, "titulaire")'), true);

  // On fixe le temps de jeu sur chaque feuille pour isoler le crédit et la clôture
  // de la promesse des aléas du match.
  for (const [index, minutes] of [80, 80, 81].entries()) {
    assert.ok(run(`(() => {
      const match = createRugbyMatch(nextMatch());
      const feuille = match.sheets[match.userSide];
      if (!feuille.on.includes(titulaire)) return false;
      match.minute = ${minutes};
      match.finished = true;
      feuille.minutes[titulaire] = match.minute;
      recordDevelopmentMatch(match);
      return recordSatisfactionRound(match);
    })()`));
    if (index < 2) {
      assert.equal(run('suivi().promise.completed'), index + 1);
      assert.equal(run('suivi().promise.minutes'), 80 * (index + 1));
    }
  }
  const bilan = () => run('JSON.stringify(suivi().history.at(-1))');
  const attendu = bilan();
  assert.deepEqual(JSON.parse(attendu), {
    season: run('S.season'), round: run('S.round'), status: 'kept', minutes: 241, target: 'titulaire',
  });
  assert.equal(run('suivi().promise'), null);
  h.command('save');
  const { meta: { exportText } } = h.command('export');
  run('suivi().history.pop()');
  h.command('import', { text: exportText });
  assert.equal(bilan(), attendu, 'La promesse tenue à 241 minutes est rechargée');

  run(`suivi().history.at(-1).minutes = 720;
    suivi().promise = { target: 'titulaire', season: S.season, round: S.round, completed: 2, minutes: 480 }`);
  assert.doesNotThrow(() => run('validateCareer(S)'));
  run('suivi().promise.minutes = 481');
  assert.throws(() => run('validateCareer(S)'), /données de carrière incohérentes/);
  run('suivi().promise.minutes = 480; suivi().history.at(-1).minutes = 721');
  assert.throws(() => run('validateCareer(S)'), /données de carrière incohérentes/);
  run('suivi().history.at(-1).minutes = 100000');
  assert.throws(() => run('validateCareer(S)'), /données de carrière incohérentes/);
  console.log('Monde : promesse tenue à 241 min sauvegardée et rechargée, plafonds 480/720 vérifiés.');
} finally {
  h.close();
}
