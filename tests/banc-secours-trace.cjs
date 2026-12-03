'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const run = jeu.run;
  run(`beginMatch(); pauseMatch();
    const lSecours=S.live, sideSecours=lSecours.userSide, shSecours=lSecours.sheets[sideSecours];
    const titulaireSecours=shSecours.on[0], avantSecours=JSON.stringify(lSecours);
    const arriereSecours=shSecours.bench.find(id=>matchPlayer(lSecours,sideSecours,id).fam>=4);
    const pilierSecours=shSecours.bench.find(id=>slotEligible(matchPlayer(lSecours,sideSecours,id),0));
    for (const id of shSecours.nominated) {
      const p=matchPlayer(lSecours,sideSecours,id);
      if(slotEligible(p,0))p.injury=1;
    }`);
  assert.ok(run('pilierSecours && arriereSecours'));
  assert.equal(run('makeSub(lSecours,sideSecours,0,arriereSecours)'), true, 'entrée de secours');
  run('prepareFrontRows(lSecours); validateCareer(S);');
  const premiereScene = run('lSecours.events.length-1');
  run('matchPlayer(lSecours,sideSecours,pilierSecours).injury=0; prepareFrontRows(lSecours)');
  assert.equal(run('shSecours.on[0]===pilierSecours && shSecours.bench.includes(arriereSecours)'), true);
  assert.equal(run('shSecours.front.uncontested'), false, 'mêlée disputée de nouveau');
  assert.equal(run('new Set([...shSecours.on,...shSecours.bench]).size'), 23, 'feuille entière');
  assert.doesNotThrow(() => run('validateCareer(S)'));
  run(`const sceneSecours=lSecours.events.slice(0,${premiereScene}+1).find(e=>e.scene?.on[sideSecours][0]===titulaireSecours).scene;
    sceneSecours.on[sideSecours][0]=arriereSecours;`);
  assert.throws(() => run('validateCareer(S)'), 'refuser une scène hors poste antérieure à la vraie carence, même minute');
  run(`const lMedSecours=S.live=JSON.parse(avantSecours);
    lMedSecours.minute=1; lMedSecours.incidentsVersion=1; lMedSecours.incidents=[];
    matchPlayer(lMedSecours,sideSecours,titulaireSecours).injury=0;
    matchPlayer(lMedSecours,sideSecours,pilierSecours).injury=1;
    const medSecours=matchIncidents(), sangSecours=medSecours.start(lMedSecours,sideSecours,0,'saignement');`);
  assert.ok(run('sangSecours'), 'le dernier pilier part réellement en soins');
  const choix = JSON.parse(run(`JSON.stringify({cle:lMedSecours.incidentChoix.cle,
    id:medSecours.choiceState(lMedSecours).options.find(id=>id!==sangSecours.repl)})`));
  assert.ok(choix.id, 'le manager peut choisir un autre entrant de secours');
  jeu.command('match_incident_choice', choix);
  assert.equal(run('sangSecours.repl'), choix.id);
  assert.doesNotThrow(() => run('validateCareer(S)'), 'les scènes du premier entrant et du choix du manager restent valides');
  const echecs = [];
  for (const [type, fin, nombre] of [['red', 21, 13], ['red20', 21, 14], ['yellow', 11, 15]]) {
    run(`var lCartonSecours=S.live=JSON.parse(avantSecours), shCartonSecours=lCartonSecours.sheets[sideSecours];
      lCartonSecours.minute=1; lCartonSecours.incidentsVersion=1; lCartonSecours.incidents=[];
      matchPlayer(lCartonSecours,sideSecours,pilierSecours).injury=0;
      giveMatchCard(lCartonSecours,sideSecours,titulaireSecours,${JSON.stringify(type)});`);
    assert.equal(run('legalChange(lCartonSecours,sideSecours,0,arriereSecours)'), false, 'la place laissée par le carton reste réservée');
    run('prepareFrontRows(lCartonSecours)');
    assert.equal(run('shCartonSecours.on[0]'), run('pilierSecours'), 'couverture initiale par le pilier du banc');
    if (!run("matchIncidents().start(lCartonSecours,sideSecours,0,'blessure')")) {
      echecs.push(type);
      continue;
    }
    run('prepareFrontRows(lCartonSecours); validateCareer(S)');
    assert.equal(run('activePlayers(lCartonSecours,sideSecours).length'), 13, type + ' et carence en mêlée');
    run(`lCartonSecours.minute=${fin}; shCartonSecours.cards=shCartonSecours.cards.filter(c=>c.until>lCartonSecours.minute);
      prepareFrontRows(lCartonSecours); validateCareer(S);`);
    assert.equal(run('activePlayers(lCartonSecours,sideSecours).length'), nombre, 'effectif autorisé après ' + type);
    assert.equal(run('shCartonSecours.on.includes(titulaireSecours)'), type === 'yellow');
    if (type !== 'yellow') assert.equal(run('shCartonSecours.redCards[0].filled'), type === 'red20');
  }
  assert.deepEqual(echecs, [], 'le pilier de couverture blessé doit sortir sous chaque couleur de carton');
  console.log('Secours de première ligne : retour aux mêlées disputées, 23 joueurs et chronologie validés.');
} finally { jeu.close(); }
