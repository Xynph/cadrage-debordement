'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 0)), { delegue: false });
  run(`const debutDesigne = JSON.stringify(S.live);
    function preparerDesigne(kind) {
      const l = S.live = JSON.parse(debutDesigne), side = l.userSide, sh = l.sheets[side];
      const places = [1, 0, 2, 3, 5, 8, 9, 12], banc = sh.bench.slice();
      banc.forEach((id, i) => { if (!makeSub(l, side, places[i], id)) throw Error('entrée ' + (i + 1)); });
      l.minute = 30;
      const exclu = sh.on[0];
      if (!giveMatchCard(l, side, exclu, kind)) throw Error('carton refusé');
      prepareFrontRows(l);
      const h = sh.front.held.find(h => h.mode === 'cover');
      if (!h || sh.front.uncontested) throw Error('couverture de première ligne attendue');
      const other = sh.on.findIndex((id, i) => i >= 3 && id && i !== h.slot && slotEligible(matchPlayer(l, side, h.id), i));
      if (other < 0) throw Error('second poste du joueur désigné absent');
      return { l, side, sh, h, other, exclu, sortant: sh.on[other] };
    }`);
  const echecs = [];
  for (const kind of ['yellow', 'red']) {
    try {
      run(`var casDesigne = preparerDesigne('${kind}'); casDesigne.l.minute = 31;`);
      const avec = expr => run(`(({l, side, sh, h, other, exclu, sortant}) => (${expr}))(casDesigne)`);
      assert.equal(avec('activePlayers(l, side).length'), 14);
      assert.equal(avec('makeSub(l, side, h.slot, h.id)'), false, 'la place libérée reste fermée');
      assert.equal(avec('makeSub(l, side, other, h.id)'), true, 'le joueur désigné peut remplacer un autre joueur');
      assert.equal(avec('sh.on[other] === h.id && sh.bench.includes(sortant)'), true);
      assert.equal(avec('activePlayers(l, side).length'), 14, 'le carton coûte toujours une place');
      run('validateCareer(S)');
      run(`casDesigne.l.minute = 40;
        casDesigne.sh.cards = casDesigne.sh.cards.filter(c => c.until > 40);
        restoreRedReplacements(casDesigne.l, casDesigne.side); prepareFrontRows(casDesigne.l);`);
      assert.equal(avec('sh.on[other] === h.id && sh.bench.includes(sortant)'), true, 'la décision du manager est conservée');
      assert.equal(avec('sh.on.includes(exclu)'), kind === 'yellow');
      assert.equal(avec('activePlayers(l, side).length'), kind === 'yellow' ? 15 : 14);
      run('validateCareer(S)');
    } catch (e) { echecs.push(kind + ' : ' + e.message); }
  }
  assert.deepEqual(echecs, []);
  console.log('Joueur désigné après huit changements : jaune 14 puis 15, rouge 14, les deux directs valides.');
} finally {
  jeu.fermer();
}
