const assert=require('node:assert/strict');
const {selectTests,allTests,dependencies}=require('../ci/select-tests.cjs');
const equals=(changed,expected)=>assert.deepEqual(selectTests(changed),expected.sort());
assert.ok(allTests.length>=21,'La suite complète doit rester disponible');
assert.ok(allTests.includes('tests/saves.cjs'));
// La scène de match (matchScene) porte la loi 18 : ses régressions d'alignement suivent toute modification de dist/match2d.js.
for(const suite of ['lineout-side','lineout-geometry','lineout-approach'])assert.ok(selectTests(['dist/match2d.js']).includes('tests/'+suite+'.cjs'),'dist/match2d.js doit sélectionner '+suite);
assert.ok(allTests.includes('tests/v21-numerical-advice.cjs'));
assert.ok(allTests.includes('tests/v22-tactical-comparison.cjs'));
assert.ok(allTests.includes('tests/v23-local-zones.cjs'));
assert.ok(allTests.includes('tests/v24-four-zones.cjs'));
assert.ok(allTests.includes('tests/v25-whatif.cjs'));
assert.ok(allTests.includes('tests/v26-dual-whatif.cjs'));
assert.ok(allTests.includes('tests/v27-physical-load.cjs'));
assert.ok(allTests.includes('tests/v28-collective-preparation.cjs'));
assert.ok(allTests.includes('tests/v29-focused-development.cjs'));
assert.ok(allTests.includes('tests/v30-recruitment-intelligence.cjs'));
assert.ok(allTests.includes('tests/v31-finance-forecasts.cjs'));
assert.ok(allTests.includes('tests/v32-succession-planning.cjs'));
assert.ok(allTests.includes('tests/v33-contract-renewals.cjs'));
assert.ok(allTests.includes('tests/v34-counteroffers.cjs'));
assert.ok(allTests.includes('tests/v35-salary-demand.cjs'));
assert.ok(allTests.includes('tests/v36-satisfaction.cjs'));
assert.ok(allTests.includes('tests/v38-individual-objectives.cjs'));
assert.ok(allTests.includes('tests/v39-team-dynamics.cjs'));
assert.ok(allTests.includes('tests/v40-match-cockpit.cjs'));
assert.ok(allTests.includes('tests/world-career.cjs'));
assert.ok(allTests.includes('tests/ai-roster-cycle.cjs'));
for(const file of ['dist/economy.js','dist/manager.js','dist/development.js','dist/saves.js','dist/index.html'])assert.ok(selectTests([file]).includes('tests/ai-roster-cycle.cjs'),file);
for(const path of ['dist/game.js','dist/manager.js','dist/saves.js','dist/index.html'])assert.ok(selectTests([path]).includes('tests/world-career.cjs'),path);
for(const test of ['career-integration','finance-planning','board-planning','academy-planning','transfer-planning','career-history'])assert.ok(allTests.includes('tests/'+test+'.cjs'));
for(const p of ['dist/game.js','dist/economy.js','dist/development.js','dist/saves.js','dist/index.html'])assert.ok(selectTests([p]).includes('tests/career-integration.cjs'),p);
for(const p of ['dist/match2d.js','dist/rugby.js','dist/game.js','dist/match-cockpit.js'])assert.ok(selectTests([p]).includes('tests/v40-match-cockpit.cjs'),p);
for(const p of ['dist/rugby.js','dist/game.js','dist/saves.js'])assert.ok(selectTests([p]).includes('tests/v39-team-dynamics.cjs'),p);
for(const p of ['dist/economy.js','dist/game.js','dist/saves.js'])assert.ok(selectTests([p]).includes('tests/v38-individual-objectives.cjs'),p);
for(const p of ['dist/economy.js','dist/game.js','dist/saves.js','dist/development.js'])assert.ok(selectTests([p]).includes('tests/v36-satisfaction.cjs'),p);
assert.ok(!allTests.includes('tests/harness.cjs'));
// Arbitrage fin (dist/arbitrage.js) : suivi par sa suite dédiée, et par les modules qui l'appellent.
assert.ok(allTests.includes('tests/arbitrage-fin.cjs'));
for(const p of ['dist/arbitrage.js','dist/rugby.js','dist/restarts.js'])assert.ok(selectTests([p]).includes('tests/arbitrage-fin.cjs'),p);
for(const test of ['cartons-realistes','discipline','saves'])assert.ok(selectTests(['dist/arbitrage.js']).includes('tests/'+test+'.cjs'),test);

assert.ok(allTests.includes('tests/manager-mobility.cjs'));
for(const file of ['dist/manager-mobility.js','dist/game.js','dist/saves.js','dist/index.html'])assert.ok(selectTests([file]).includes('tests/manager-mobility.cjs'),file);

// PR/main utilisent toujours la suite complète ; un diff manquant doit échouer en mode sûr.
equals([],allTests.slice());
equals(['tests/harness.cjs'],allTests.slice());
equals(['dist/new-engine.js'],allTests.slice());
equals(['src/unknown.cjs'],allTests.slice());
equals(['tests/missing-test.cjs'],allTests.slice());

// Le code de gameplay sélectionne les dépendances critiques (sauvegardes incluses).
equals(['dist/tactical-plans.js'],[
 'tests/match-consignes-direct.cjs','tests/match-ia-decisions.cjs','tests/match-jeu-au-pied.cjs','tests/match-defense-regroupee.cjs','tests/match-equilibre-consignes.cjs','tests/match-notes-effets.cjs','tests/match-regles.cjs','tests/meteo-match.cjs','tests/tactical-plans.cjs','tests/v20-numerical-ai.cjs',
 'tests/v21-numerical-advice.cjs','tests/v22-tactical-comparison.cjs','tests/v23-local-zones.cjs','tests/v24-four-zones.cjs','tests/v25-whatif.cjs','tests/v26-dual-whatif.cjs','tests/saves.cjs'
]);
const rugby=selectTests(['dist/rugby.js']);
for(const test of ['tests/rugby.cjs','tests/frontrow.cjs','tests/discipline.cjs','tests/saves.cjs','tests/v21-numerical-advice.cjs']){
 assert.ok(rugby.includes(test),test);
}
equals(['dist/saves.js'],[
 'tests/manager-mobility.cjs',
 'tests/saves.cjs','tests/v20-numerical-ai.cjs','tests/v21-numerical-advice.cjs','tests/v22-tactical-comparison.cjs','tests/v23-local-zones.cjs','tests/v24-four-zones.cjs','tests/v25-whatif.cjs','tests/v26-dual-whatif.cjs','tests/v27-physical-load.cjs','tests/v28-collective-preparation.cjs','tests/v29-focused-development.cjs','tests/v30-recruitment-intelligence.cjs','tests/v32-succession-planning.cjs','tests/v33-contract-renewals.cjs','tests/v34-counteroffers.cjs','tests/v35-salary-demand.cjs','tests/v36-satisfaction.cjs','tests/v38-individual-objectives.cjs','tests/v39-team-dynamics.cjs','tests/career-integration.cjs','tests/world-career.cjs','tests/ai-roster-cycle.cjs',
 'tests/frontrow.cjs','tests/match-rules.cjs','tests/meteo-match.cjs'
]);
equals(['tests/v21-numerical-advice.cjs'],['tests/v21-numerical-advice.cjs']);
equals(['tests/v22-tactical-comparison.cjs'],['tests/v22-tactical-comparison.cjs']);
equals(['tests/v23-local-zones.cjs'],['tests/v23-local-zones.cjs']);
equals(['tests/v24-four-zones.cjs'],['tests/v24-four-zones.cjs']);
equals(['tests/v25-whatif.cjs'],['tests/v25-whatif.cjs']);
equals(['tests/v26-dual-whatif.cjs'],['tests/v26-dual-whatif.cjs']);
equals(['tests/v27-physical-load.cjs'],['tests/v27-physical-load.cjs']);
equals(['tests/v28-collective-preparation.cjs'],['tests/v28-collective-preparation.cjs']);
equals(['tests/v29-focused-development.cjs'],['tests/v29-focused-development.cjs']);
equals(['tests/v30-recruitment-intelligence.cjs'],['tests/v30-recruitment-intelligence.cjs']);
equals(['tests/v31-finance-forecasts.cjs'],['tests/v31-finance-forecasts.cjs']);
equals(['tests/v32-succession-planning.cjs'],['tests/v32-succession-planning.cjs']);
equals(['tests/v33-contract-renewals.cjs'],['tests/v33-contract-renewals.cjs']);
equals(['tests/v34-counteroffers.cjs'],['tests/v34-counteroffers.cjs']);
equals(['tests/v35-salary-demand.cjs'],['tests/v35-salary-demand.cjs']);
equals(['ci/select-tests.cjs','.github/workflows/tests.yml'],['tests/ci-selection.cjs']);
assert.ok(selectTests(['dist/match-preparation.js']).includes('tests/v28-collective-preparation.cjs'));
assert.ok(selectTests(['dist/restarts.js']).includes('tests/v28-collective-preparation.cjs'));
assert.ok(['dist/rugby.js','dist/restarts.js'].every(p=>selectTests([p]).includes('tests/derbys-monde.cjs')));
// Fin de période (sirène, pénalité après la sirène, prolongations, tirs au but) : suit le déroulement et la pénalité.
for(const p of ['dist/matchflow.js','dist/rugby.js'])assert.ok(selectTests([p]).includes('tests/fin-de-periode.cjs'),p);
assert.ok(selectTests(['dist/game.js']).includes('tests/v28-collective-preparation.cjs'));
assert.ok(selectTests(['dist/rugby.js']).includes('tests/v28-collective-preparation.cjs'));
assert.ok(selectTests(['dist/development.js']).includes('tests/v29-focused-development.cjs'));
assert.ok(selectTests(['dist/manager-squad.js']).includes('tests/v29-focused-development.cjs'));
assert.ok(selectTests(['dist/game.js']).includes('tests/v29-focused-development.cjs'));
assert.ok(selectTests(['dist/rugby.js']).includes('tests/v29-focused-development.cjs'));
for(const path of ['dist/manager.js','dist/economy.js','dist/rugby.js','dist/development.js','dist/saves.js','dist/game.js','dist/style.css'])assert.ok(selectTests([path]).includes('tests/v30-recruitment-intelligence.cjs'),path);
for(const path of ['dist/game.js','dist/economy.js','dist/style.css'])assert.ok(selectTests([path]).includes('tests/v31-finance-forecasts.cjs'),path);
for(const path of ['dist/manager.js','dist/manager-squad.js','dist/style.css','dist/economy.js','dist/development.js','dist/game.js','dist/rugby.js','dist/saves.js'])assert.ok(selectTests([path]).includes('tests/v32-succession-planning.cjs'),path);
for(const path of ['dist/manager.js','dist/manager-squad.js','dist/style.css','dist/economy.js','dist/development.js','dist/game.js','dist/rugby.js','dist/saves.js'])assert.ok(selectTests([path]).includes('tests/v33-contract-renewals.cjs'),path);
for(const path of ['dist/manager.js','dist/manager-squad.js','dist/style.css','dist/economy.js','dist/development.js','dist/game.js','dist/rugby.js','dist/saves.js'])assert.ok(selectTests([path]).includes('tests/v34-counteroffers.cjs'),path);
for(const path of ['dist/manager.js','dist/manager-squad.js','dist/style.css','dist/economy.js','dist/development.js','dist/game.js','dist/rugby.js','dist/saves.js'])assert.ok(selectTests([path]).includes('tests/v35-salary-demand.cjs'),path);

equals(['dist/style.css','tests/v21-numerical-advice.cjs'],[
 'tests/match2d.cjs','tests/v21-numerical-advice.cjs','tests/v22-tactical-comparison.cjs','tests/v23-local-zones.cjs','tests/v24-four-zones.cjs','tests/v25-whatif.cjs','tests/v26-dual-whatif.cjs','tests/v27-physical-load.cjs','tests/v29-focused-development.cjs','tests/v30-recruitment-intelligence.cjs','tests/v31-finance-forecasts.cjs','tests/v32-succession-planning.cjs','tests/v33-contract-renewals.cjs','tests/v34-counteroffers.cjs','tests/v35-salary-demand.cjs'
]);

// Une modification documentaire seule n'exécute pas les simulations, mais la PR les exécute toutes.
equals(['DEVELOPPEMENT.md','docs/rugby-rules-reference.md'],[]);
equals(['README.md'],[]);
console.log(JSON.stringify({passed:true,allTests:allTests.length,checks:[
 'fallback complet sur modification inconnue','dépendances gameplay',
 'compatibilité sauvegardes','tests dédiés','documentation seule',
 'configuration CI','sélection sans doublons'
]}));

// Suites coupées en parts (#1840) : une modification du moteur des finisseurs sélectionne toutes les parts.
for(const part of ['finisseurs','finisseurs-2','finisseurs-3']){assert.ok(allTests.includes('tests/'+part+'.cjs'),part);assert.ok(dependencies['native/engine/finisseurs.cjs'].includes(part),'native/engine/finisseurs.cjs doit connaître '+part);}
