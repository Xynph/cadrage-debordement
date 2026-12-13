'use strict';
// Prévision de fin de saison pendant la semaine ouverte (séance jouée, clôture à venir). La clôture débite le staff selon le
// reçu de la séance (staff-services.cjs, payesParSeance), pas selon la répartition du moment. Si une cible change après la
// séance, la semaine en cours coûte donc à la clôture ce que la séance a fixé : la prévision doit le compter ainsi.
// Contrôle sans hasard : deux parties identiques, l'une sans cible (témoin), l'autre avec une cible réglée après la séance.
// Leur écart de prévision avant la clôture doit être celui d'après la clôture (la semaine en cours ne les distingue pas).

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { context } = require('./monde-harness.cjs');

const TOULOUSE = 0, GRAINE = 4242;
const prevue = run => JSON.parse(run('JSON.stringify(budgetCalculPrevision(budgetForces(), budgetRepere()).prevision.tresoreriePrevue)'));

function deuxParties(regler) {
  const h = context(GRAINE, { club: TOULOUSE, console: false, bridge: { leanModel: true } });
  try {
    const { run } = h;
    if (regler.avant !== undefined) h.command('staff_services_target', { service: 'coaching', cible: regler.avant });
    h.command('train', { mode: 'normal' });
    const seance = h.checkpoint();
    const temoin = { ouverte: prevue(run) };
    run('finishRound()');
    temoin.close = prevue(run);
    h.restore(seance);
    h.command('staff_services_target', { service: 'coaching', cible: regler.apres });
    const cible = { ouverte: prevue(run) };
    run('finishRound()');
    cible.close = prevue(run);
    return { avant: cible.ouverte - temoin.ouverte, apres: cible.close - temoin.close };
  } finally { h.close(); }
}

for (const [nom, regler] of [
  ['première cible réglée après la séance', { apres: 1 }],
  ['cible baissée après la séance', { avant: 1, apres: 0 }],
  ['cible montée après la séance', { avant: 0, apres: 1 }],
]) {
  test(`Prévision de la semaine ouverte, ${nom} : l’écart avec le témoin est celui que la clôture confirme`, () => {
    const { avant, apres } = deuxParties(regler);
    console.log(`# ${nom} : écart de prévision ${avant} € avant la clôture, ${apres} € après`);
    // Arrondis à la centaine par ligne de la semaine type : au plus 200 € (1 100 € d'écart avant ce correctif).
    assert.ok(Math.abs(avant - apres) <= 200, `écart avant clôture ${avant} €, après ${apres} €`);
  });
}
