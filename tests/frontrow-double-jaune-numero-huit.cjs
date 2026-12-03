'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

function verifierNumeroHuit() {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
  const run = source => jeu.bridge.vm.run(source);
  try {
    const model = jusquAuMatch(jeu, creer(jeu));
    const pilier = run(`(() => {
      const nommes = [...S.lineup, ...S.reserves];
      const p = club().players.find(p => !p.injury && !nommes.includes(p.id) && slotEligible(p, 0) && slotEligible(p, 7));
      if (!p) throw Error('Aucun troisième pilier disponible au n°8');
      chooseSheet(7, p.id);
      return p.id;
    })()`);
    assert.equal(run('S.lineup[7]'), pilier);
    jouerLeMatch(jeu, model, { delegue: false });
    run(`const l = S.live, side = l.userSide, sh = l.sheets[side];
      const numeroHuit = sh.on[7], titulaire = sh.on[0], bancInitial = [...sh.bench];
      for (const id of sh.on) matchPlayer(l, side, id).condition = id === numeroHuit ? 20 : 100;
      l.minute = 10;`);
    assert.equal(run('numeroHuit'), pilier);
    assert.ok(run('giveMatchCard(l, side, titulaire, "yellow")'));
    run('prepareFrontRows(l)');
    assert.ok(run('sh.front.held.some(h => h.id === numeroHuit && h.slot === 7) && sh.bench.includes(numeroHuit)'));
    assert.ok(run('bancInitial.includes(sh.on[0])'));
    run('l.minute = 12');
    assert.ok(run('giveMatchCard(l, side, sh.on[0], "yellow")'));
    for (const [minute, joueurs] of [[12, 13], [13, 13], [20, 14], [22, 15]]) {
      run(`l.minute = ${minute}; sh.cards = sh.cards.filter(c => c.until > l.minute); prepareFrontRows(l)`);
      assert.doesNotThrow(() => run('createSaveDocument()'), 'export du direct à la ' + minute + 'e minute');
      assert.ok(run('sh.front.held.every(h => sh.bench.includes(h.id) && !sh.on.includes(h.id))'),
        'aucun joueur retenu sur le terrain à la ' + minute + 'e minute');
      assert.equal(run('activePlayers(l, side).length'), joueurs - Number(run('sh.front.uncontested')));
    }
    assert.equal(run('sh.on[7]'), pilier, 'le n°8 retrouve sa place après les deux jaunes');
    assert.equal(run('sh.front.held.length'), 0);
    console.log('N°8 pilier, deux jaunes : exports, retenues et effectifs validés jusqu’au retour à quinze.');
  } finally {
    jeu.fermer();
  }
}

verifierNumeroHuit();
if (process.argv.includes('--matrice')) require('./frontrow-matrice-effectif.cjs');
