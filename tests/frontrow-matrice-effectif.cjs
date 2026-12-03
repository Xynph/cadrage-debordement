'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  assert.equal(run(`(() => {
    const nommes = [...S.lineup, ...S.reserves];
    const prop = club().players.find(p => !p.injury && !nommes.includes(p.id) && slotEligible(p, 0));
    chooseSheet(3, prop.id);
    return S.lineup[3] === prop.id;
  })()`), true, 'troisième pilier gauche titulaire au n°4');
  jouerLeMatch(jeu, model, { delegue: false });
  run(`var depart = JSON.stringify(S.live);
    var notreCote = S.live.userSide;
    var reserveGauche = S.live.sheets[notreCote].bench.map(id => matchPlayer(S.live, notreCote, id)).find(p => slotEligible(p, 0));
    var blessureInitiale = reserveGauche.injury;
    function matrice(first, second, slot, delay, adverse, carence, firstSlot, exportComplet) {
      const l = S.live = JSON.parse(depart), side = l.userSide, sh = l.sheets[side];
      reserveGauche.injury = carence === true ? 1 : blessureInitiale;
      sh.on.forEach((id, i) => { matchPlayer(l, side, id).condition = i === (carence === 'deux-jaunes' ? 4 : 3) ? 20 : 100; });
      function carton(team, post, kind) {
        if (!giveMatchCard(l, team, l.sheets[team].on[post], kind)) throw Error('carton refusé');
        prepareFrontRows(l);
      }
      for (let minute = 10; minute <= 35; minute++) {
        l.minute = minute;
        if (minute === 10) {
          carton(side, firstSlot, first);
          if (carence === 'deux-jaunes') {
            if (sh.front.held[0]?.slot !== 4) throw Error('le n°5 doit couvrir le premier jaune');
            matchPlayer(l, side, sh.on[3]).condition = 20;
          } else if (carence) {
            if (!sh.front.uncontested || sh.on[3] !== null) throw Error('carence et sortie du n°4 attendues');
            createSaveDocument();
          }
        }
        if (second && minute === 10 + delay) {
          carton(adverse ? 1 - side : side, slot, second);
          if (carence === 'deux-jaunes' && (!sh.front.uncontested || sh.on[3] !== null)) throw Error('le n°4 doit sortir pour carence');
        }
        for (let team = 0; team < 2; team++) {
          const sheet = l.sheets[team];
          sheet.cards = sheet.cards.filter(c => c.until > minute);
          restoreRedReplacements(l, team);
        }
        prepareFrontRows(l);
        validateMatchRules(l, S);
        if (exportComplet || carence && [10, 19, 20, 30].includes(minute)) createSaveDocument();
        for (let team = 0; team < 2; team++) {
          const sheet = l.sheets[team];
          const expected = 15 - sheet.cards.length - sheet.redCards.filter(c => c.until === null || c.until > minute).length
            - Number(sheet.front.uncontested);
          const active = activePlayers(l, team).length;
          if (active !== expected) throw Error(minute + 'e, équipe ' + team + ' : ' + active + '/' + expected);
        }
      }
      const expectedFinal = 15 - Number(first === 'red') - Number(!adverse && second === 'red');
      const sansSpecialiste = sh.front.uncontested && sh.front.exclusions.some(e =>
        !sh.nominated.some(id => frontAvailable(l, side, id) && slotEligible(matchPlayer(l, side, id), e.slot)));
      if (activePlayers(l, side).length !== expectedFinal - Number(sansSpecialiste)) throw Error('effectif final incorrect');
      if (carence && first === 'yellow' && sh.on[3] !== sh.initial[3]) throw Error('le n°4 manque après le retour du pilier');
    }`);

  const failures = [];
  let cases = 0;
  function verify(...params) {
    cases++;
    params.push(process.argv.includes('--exports-complets'));
    try { run('matrice(' + params.map(p => JSON.stringify(p)).join(',') + ')'); }
    catch (e) { failures.push(params.join('/') + ' — ' + e.message); }
  }
  verify('yellow', 'yellow', 0, 2, false, 'deux-jaunes', 0);
  for (const kind of ['yellow', 'red20', 'red']) verify(kind, null, 0, 0, false, true, 0);
  for (const first of ['yellow', 'red20', 'red']) {
    for (const second of ['yellow', 'red20', 'red']) {
      for (const slot of [0, 1, 2]) {
        for (const delay of [0, 2]) {
          for (const firstSlot of [0, 1, 2]) {
            for (const adverse of [false, true]) verify(first, second, slot, delay, adverse, false, firstSlot);
          }
        }
      }
    }
  }
  assert.equal(failures.length, 0, failures.join('\n'));
  run('validateCareer(S)');
  console.log(cases + ' séquences, effectif et validation des règles de sauvegarde minute par minute');
} finally {
  jeu.fermer();
}