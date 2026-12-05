'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  run(`const troisiemePilier = club().players.find(p => !p.injury &&
    ![...S.lineup, ...S.reserves].includes(p.id) && slotEligible(p, 0));
    chooseSheet(3, troisiemePilier.id);`);
  jouerLeMatch(jeu, model, { delegue: false });
  run(`const initialMedical = JSON.stringify(S.live);
    const sideMed = S.live.userSide, med = matchIncidents(), hia = commotionProtocol();
    function debutMedical(minute = 1) {
      const l = S.live = JSON.parse(initialMedical);
      l.minute = minute;
      l.incidentsVersion = l.hiaVersion = 1;
      l.incidents = []; l.hia = [];
      return l;
    }
    function septEntrees() {
      const l = debutMedical(21), sh = l.sheets[sideMed], banc = sh.bench.slice();
      // Garder le pilier gauche (n°17). Le troisième pilier, aligné au n°4, est sorti tactiquement.
      for (const [i, slot] of [[0, 1], [2, 2], [3, 3], [4, 5], [5, 8], [6, 9], [7, 10]]) {
        if (!makeSub(l, sideMed, slot, banc[i])) throw Error('entrée ' + (16+i) + ' refusée');
      }
      return l;
    }
    function huitEntrees() {
      const l = septEntrees();
      if (!makeSub(l, sideMed, 0, l.sheets[sideMed].nominated[16])) throw Error('huitième entrée refusée');
      return l;
    }`);
  const restants = () => run('nativeBaseModel().live.remplacementsRestants');
  for (const kind of ['saignement', 'hia']) {
    const vus = new Set();
    for (let minute = 1; minute <= 45 && vus.size < 2; minute++) {
      run(`var lMed = debutMedical(${minute}), xMed = ${kind === 'hia'
        ? 'hia.startHia(lMed, sideMed, 10, false)' : "med.start(lMed, sideMed, 10, 'saignement')"}`);
      assert.equal(run('xMed.etat'), 'en_cours');
      const delai = run('xMed.until - xMed.minute');
      assert.ok(kind === 'hia' ? delai === 12 : delai >= 4 && delai <= 15);
      assert.equal(restants(), 8, kind + ' : entrée temporaire hors quota');
      const finSoins = `lMed.minute = xMed.until; ${kind === 'hia' ? 'hia.minute(lMed)' : 'med.resolveBlood(lMed, xMed)'};`;
      run('var avantSoins = JSON.stringify(lMed)');
      run(finSoins);
      if (run('lMed.hia.length + lMed.incidents.length') !== 1) continue; // autre incident naturel à cette minute
      const etat = run('xMed.etat');
      assert.ok(['retour', 'definitif'].includes(etat));
      assert.equal(restants(), etat === 'retour' ? 8 : 7, kind + ' : quota après ' + etat);
      if (etat === 'retour') {
        assert.ok(run('makeSub(lMed, sideMed, 10, xMed.repl)'), 'le suppléant temporaire reste disponible après les soins');
        assert.equal(restants(), 7, 'son entrée définitive compte une seule fois');
        run('validateMatchRules(lMed, S)');

        // Même soin réussi. Un jaune au suppléant juste avant la fin empêche le retour au poste.
        run(`lMed = S.live = JSON.parse(avantSoins); xMed = lMed.${kind === 'hia' ? 'hia' : 'incidents'}[0];
          lMed.minute = xMed.until - 1; giveMatchCard(lMed, sideMed, xMed.repl, 'yellow');`);
        run(finSoins);
        assert.equal(run('xMed.etat'), 'apte');
        assert.equal(restants(), 7, 'le remplacement devenu définitif compte une fois');
        assert.equal(run('legalChange(lMed, sideMed, 9, xMed.id)'), false, 'la fin des soins ne rouvre pas un retour tactique');
      }
      vus.add(etat);
    }
    assert.equal(vus.size, 2, kind + ' : les deux issues médicales ont été jouées');
  }

  run("lMed = septEntrees(); xMed = med.start(lMed, sideMed, 0, 'blessure')");
  assert.ok(run('!!xMed'));
  assert.equal(restants(), 0, 'blessure ayant nécessité le huitième remplacement définitif');
  const choix = jeu.call('snapshot').live.incidentChoix;
  const autre = choix.options.find(p => !p.actuel);
  assert.ok(autre, 'le manager peut encore choisir entre les deux spécialistes pour ce même incident');
  jeu.call('match_incident_choice', { cle: choix.cle, id: autre.id });
  assert.equal(run('lMed.sheets[sideMed].on[0]'), autre.id);
  assert.equal(run('lMed.sheets[sideMed].subs'), 8);
  assert.equal(restants(), 0);

  for (const [kind, slot, permis] of [
    ['blessure', 0, true], ['commotion', 0, true],
    ['saignement', 10, true], ['hia', 10, true], ['blessure', 10, false], ['commotion', 10, false],
  ]) {
    run(`lMed = huitEntrees(); xMed = ${['blessure', 'saignement'].includes(kind)
      ? `med.start(lMed, sideMed, ${slot}, '${kind}')`
      : `hia.startHia(lMed, sideMed, ${slot}, ${kind === 'commotion'})`}`);
    assert.equal(run('!!xMed'), permis, kind + ' au n°' + (slot + 1) + ' après huit changements');
    if (permis) {
      assert.equal(run('lMed.subs.at(-1).returning'), true);
      assert.ok(run('!legalChange(lMed, sideMed, xMed.slot, xMed.id)'), 'le joueur en soins reste indisponible');
    }
    run('validateMatchRules(lMed, S)');
  }
  console.log('Saignement et HIA : retour ou conversion définitive. Choix du huitième entrant et exceptions médicales après huit validés.');
} finally {
  jeu.fermer();
}
