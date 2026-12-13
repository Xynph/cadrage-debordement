'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');

test('Équilibrer les charges en carrière Monde', async t => {
  const h = context(827381, { club: 0, career: { detailedLeagues: [] }, bridge: { dailyCalendar: true, deferredCommits: true } });
  t.after(() => h.close());
  const play = (command, payload) => settleClubMeetings(h.command(command, payload), h.command);
  assert.equal(h.run('CDWorldEditions.forState(S).mode'), 'world-champ');

  // Seul le point de départ médical est préparé. Le plan, les choix et la guérison passent par le jeu.
  const ids = JSON.parse(h.run(`JSON.stringify((()=>{
    const players = club().players.filter(p => !S.lineup.includes(p.id) && !S.reserves.includes(p.id)).slice(0, 7);
    const plans = ['collective', 'intense', 'normal', 'normal', 'collective', 'collective', 'collective'];
    for (const [i, p] of players.entries()) {
      p.injury = i < 5 ? 1 : 0;
      p.condition = 90;
      p.physicalLoad = { version: 1, fatigue: i === 6 ? 50 : 0, plan: plans[i] };
    }
    return players.map(p => p.id);
  })())`));
  assert.equal(ids.length, 7);
  const [auto, manual, manualRest, nonAuto, legacy, fit, tired] = ids;
  const prepared = play('import', { text: h.run('JSON.stringify(createSaveDocument())') });
  const initial = h.checkpoint();
  const player = (model, id) => {
    const p = model.squad.find(p => p.id === id);
    assert.ok(p, `joueur ${id} présent dans le relevé`);
    return p;
  };
  const row = (model, id) => {
    const p = player(model, id);
    return [p.injury, p.loadPlan, p.loadMode];
  };

  assert.deepEqual(row(prepared, nonAuto), [1, 'normal', 'repos']);

  const support = prepared.clubLife.clubSupport;
  const preview = support.training.plans.find(p => p.key === 'equilibrer');
  const injured = preview.players.find(p => p.id === auto);
  assert.deepEqual([injured.injured, injured.plan, injured.effectiveMode], [true, 'repos', 'repos']);
  const apply = () => play('training_plan', { context: support.context, plan: 'equilibrer' });
  assert.deepEqual(row(apply(), auto), [1, 'repos', 'repos']);
  const applied = apply();
  assert.deepEqual(row(applied, auto), [1, 'repos', 'repos']);
  play('set_player_load', { playerId: manual, mode: 'normal' });
  play('set_player_load', { playerId: manualRest, mode: 'repos' });

  // Reproduit la forme exacte produite par l'ancien moteur pour un blessé mis au repos par le plan.
  h.ctx.legacyPlayer = legacy;
  h.run("{ const p = player(legacyPlayer); p.physicalLoad = {version:1, fatigue:p.physicalLoad.fatigue, plan:'repos'}; }");
  play('save');
  const { meta: { exportText } } = play('export');
  h.restore(initial);
  h.ctx.autoPlayer = auto;
  assert.equal(h.run('physicalPlan(player(autoPlayer))'), 'collective');
  const imported = play('import', { text: exportText });
  const healed = play('train', { mode: 'normal' });

  await t.test('a. revenu en Auto dès le relevé de guérison, même après deux applications', () => {
    assert.deepEqual(row(healed, auto), [0, 'collective', 'normal']);
  });
  await t.test('b. Normale et Repos, tous deux choisis après le plan, sont conservés', () => {
    assert.deepEqual(row(imported, manual), [1, 'normal', 'repos']);
    assert.deepEqual(row(healed, manual), [0, 'normal', 'normal']);
    assert.deepEqual(row(healed, manualRest), [0, 'repos', 'repos']);
  });
  await t.test('c. un joueur valide reste soumis aux mêmes règles de forme', () => {
    assert.deepEqual(row(applied, fit), [0, 'collective', 'normal']);
    assert.deepEqual(row(healed, fit), [0, 'collective', 'normal']);
    assert.deepEqual(row(applied, tired), [0, 'repos', 'repos']);
    assert.deepEqual(row(healed, tired), [0, 'repos', 'repos']);
  });
  await t.test('d. sauvegarde, export et import préservent un réglage antérieur différent d’Auto', () => {
    assert.deepEqual(row(imported, nonAuto), [1, 'repos', 'repos']);
    assert.deepEqual(row(healed, nonAuto), [0, 'normal', 'normal']);
  });
  await t.test('e. l’ancien repos sans provenance se charge et reste en place', () => {
    assert.deepEqual(row(imported, legacy), [1, 'repos', 'repos']);
    assert.deepEqual(row(healed, legacy), [0, 'repos', 'repos']);
  });
  await t.test('la validation refuse les valeurs de retour hors de l’énumération', () => {
    for (const value of ['inconnu', ['collective'], null]) {
      h.ctx.invalidPlan = JSON.stringify(value);
      assert.throws(() => h.run(`{
        const load = player(legacyPlayer).physicalLoad;
        load.returnPlanAfterInjury = JSON.parse(invalidPlan);
        try { validateCareer(S); } finally { delete load.returnPlanAfterInjury; }
      }`), /Réglage de reprise invalide/);
    }
  });
});
