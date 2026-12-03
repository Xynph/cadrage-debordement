'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true, matchResume: false, rapide: true });
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  assert.equal(run(`(() => {
    const nommes = [...S.lineup, ...S.reserves];
    const pilier = club().players.find(p => !p.injury && !nommes.includes(p.id) && slotEligible(p, 0));
    if (!pilier) return false;
    chooseSheet(3, pilier.id);
    return S.lineup[3] === pilier.id;
  })()`), true);
  jouerLeMatch(jeu, model, { delegue: false });
  run(`const debutMigration = JSON.stringify(S.live);
    function ancienneRetenue(premier, suivant) {
      const l = S.live = JSON.parse(debutMigration), side = l.userSide, sh = l.sheets[side];
      const pilier = sh.on[3];
      for (const id of sh.on) matchPlayer(l, side, id).condition = id === pilier ? 20 : 100;
      l.minute = 10;
      if (!giveMatchCard(l, side, sh.on[0], premier)) throw Error('premier carton');
      prepareFrontRows(l);
      const ancien = { ...sh.front.held[0] };
      if (ancien.id !== pilier) throw Error('le n°4 devait être le premier sortant');
      l.minute = 12;
      if (!giveMatchCard(l, side, sh.on[0], suivant)) throw Error('deuxième carton');
      prepareFrontRows(l);
      if (sh.on[0] !== pilier) throw Error('le n°4 devait être rappelé');
      // L’ancien moteur gardait la première retenue en tête, même après le rappel du n°4.
      sh.front.held = [ancien, ...sh.front.held.filter(h => h.id !== ancien.id)];
    }
    function migrerEtVerifier() {
      const doc = { format: SAVE_FORMAT, exportVersion: 1, exportedAt: '2026-12-03T08:00:00Z',
        checksum: saveChecksum(S), state: S };
      const state = parseSaveObject(doc, null).state;
      validateCareer(state);
      const apres = JSON.stringify(state.live);
      migrateRecalledFrontDonor(state.live);
      if (JSON.stringify(state.live) !== apres) throw Error('migration non idempotente');
      return state.live.sheets[state.live.userSide].front.held.length;
    }`);

  const echecs = [];
  for (const premier of ['yellow', 'red20', 'red']) {
    for (const suivant of ['yellow', 'red20', 'red']) {
      const nom = premier + '/' + suivant;
      run(`ancienneRetenue(${JSON.stringify(premier)}, ${JSON.stringify(suivant)})`);
      assert.throws(() => run('validateCareer(S)'), /incohérentes/, 'ancienne partie effectivement refusée ' + nom);
      try {
        assert.equal(run('migrerEtVerifier()'), 1, nom);
      } catch (e) {
        echecs.push(nom + ' — ' + e.message);
      }
    }
  }
  assert.deepEqual(echecs, [], 'import des anciennes parties bloquées');
  console.log('Migration des neuf paires de cartons : import, validation et idempotence OK');
} finally {
  jeu.fermer();
}
