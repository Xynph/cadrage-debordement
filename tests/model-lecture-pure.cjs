'use strict';
// La partie ne dépend pas de ce que le jeu affiche (30/11/2026) : construire le modèle de l'interface (snapshot) est une
// lecture pure. Même carrière Monde jouée deux fois, la simulation avançant seule (semaines jouées sans affichage) :
// une fois sans aucun snapshot, une fois avec des snapshots à plusieurs dates ; graine et chaque section de l'état S
// doivent être identiques. Avant le correctif, le programme d'entraînement de la semaine (séances, risque de blessure,
// moral) n'était posé dans la simulation que par la projection du calendrier : une semaine affichée s'entraînait avec
// lui, une semaine non affichée sans lui (club 13, graine 4242 : 36 sections différentes en fin de saison).
// Contrôle complémentaire : le programme calculé d'après la carrière est celui que présente l'écran Entraînement.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const GRAINES = [4242, 77, 2026];
const CLUB = 13;
const SNAPSHOTS = [3, 7, 11]; // journées (S.round) où l'interface lit le modèle
const FIN = 14; // comparaison quelques semaines après le dernier snapshot

function empreinte(jeu) {
  const sections = JSON.parse(jeu.bridge.vm.run('JSON.stringify(Object.fromEntries(Object.keys(S).map(k=>[k,JSON.stringify(S[k])??"undefined"])))', 900000));
  const out = { graine: String(jeu.bridge.vm.seed()) };
  for (const [k, v] of Object.entries(sections)) out['S.' + k] = crypto.createHash('sha1').update(v).digest('hex');
  return out;
}

function partie(graine, snapshots) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, simulation: true, seed: graine });
  try {
    M.creer(jeu, CLUB);
    for (const cible of [...snapshots, FIN]) {
      jeu.bridge.vm.run(`while(S.round<${cible}&&S.phase!=="ended")finishRound();""`, 900000);
      if (cible !== FIN) assert.equal(jeu.bridge.vm.run('S.round'), cible, 'journée ' + cible + ' atteinte');
      if (snapshots.includes(cible)) jeu.call('snapshot');
    }
    return empreinte(jeu);
  } finally { jeu.fermer(); }
}

for (const graine of GRAINES) {
  test(`graine ${graine} : des snapshots aux journées ${SNAPSHOTS.join(', ')} ne changent pas la suite de la carrière`, () => {
    const sans = partie(graine, []), avec = partie(graine, SNAPSHOTS);
    const ecarts = Object.keys({ ...sans, ...avec }).filter(k => sans[k] !== avec[k]);
    assert.deepEqual(ecarts, [], 'sections différentes avec et sans snapshot');
  });
}

test('le programme de la semaine calculé d’après la carrière est celui de l’écran Entraînement', () => {
  const jeu = M.ouvrir({ testVm: true, seed: 4242 });
  try {
    let model = M.creer(jeu, CLUB), vus = 0, actifs = 0;
    const controle = m => {
      const semaine = m.calendarPlanning?.week ?? null;
      const attendu = semaine && !m.calendarPlanning.simulatedDates ? { ...semaine, season: m.meta.season, round: m.meta.week } : null;
      assert.deepEqual(jeu.bridge.programme(), JSON.parse(JSON.stringify(attendu)), 'programme du ' + m.meta.calendarToday);
      vus++; if (attendu && Object.values(attendu.counts).some(Boolean)) actifs++;
    };
    controle(model);
    for (let k = 0; k < 3; k++) {
      model = M.jusquAuMatch(jeu, model);
      controle(model);
      model = M.jouerLeMatch(jeu, model);
      controle(model);
      model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
      controle(model);
    }
    assert.ok(vus >= 10 && actifs >= 3, `programme comparé ${vus} fois, dont ${actifs} semaines de séances`);
  } finally { jeu.fermer(); }
});
