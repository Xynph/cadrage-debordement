'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const options = { hebdomadaire: true, rapide: true, testVm: true, matchResume: false };
const empreinte = `JSON.stringify([S.live.minute, S.live.score, S.live.events, S.live.sheets, S.live.subs])`;

function sauvegardeAncienne() {
  const jeu = ouvrir(options);
  const run = code => jeu.bridge.vm.run(code);
  try {
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false });
    run(`const l = S.live, side = l.userSide, sh = l.sheets[side];
      // État de la feuille et format du journal produits par le profil français 2025/26.
      // Construire le document indépendamment des autorisations actuelles du banc.
      function changementArchive(slot, id) {
        const out = sh.on[slot], returning = sh.used.includes(id);
        sh.bench = sh.bench.filter(p => p !== id);
        sh.bench.push(out);
        sh.on[slot] = id;
        if (returning) sh.tacticalReturns++;
        else sh.used.push(id);
        sh.subs++;
        l.subs.push({minute: l.minute, side, out, in: id, reason: 'tactical', returning});
        addEvent(l, matchPlayer(l, side, id).name + ' remplace ' + matchPlayer(l, side, out).name,
          'sub', {team: side, actor: id});
      }
      const bancInitial = [...sh.bench];
      for (const id of bancInitial) {
        const slot = sh.on.findIndex((out, i) => naturalSlot(matchPlayer(l, side, id), i) &&
          slotEligible(matchPlayer(l, side, id), i));
        if (slot < 0) throw Error('Poste historique absent pour ' + id);
        changementArchive(slot, id);
      }
      const poste = 7, revenant = sh.bench.find(id => slotEligible(matchPlayer(l, side, id), poste));
      changementArchive(poste, revenant);`);
    assert.equal(run('sh.subs'), 9);
    assert.equal(run('sh.tacticalReturns'), 1);
    return { text: jeu.call('export').meta.exportText, preuve: run(empreinte) };
  } finally { jeu.fermer(); }
}

const archive = sauvegardeAncienne();
const jeu = ouvrir(options);
const run = code => jeu.bridge.vm.run(code);
try {
  const model = jeu.call('import', { text: archive.text });
  assert.equal(run(empreinte), archive.preuve, 'minute, score, événements, XV, compteurs et historique à la reprise');
  assert.equal(model.live.remplacementsRestants, 0, 'les huit changements définitifs ont déjà été utilisés');
  const autre = run(`(() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side], slot = 7;
    return sh.bench.find(id => sh.used.includes(id) && slotEligible(matchPlayer(l, side, id), slot));
  })()`);
  assert.ok(autre, 'un ancien titulaire apte est sur le banc');
  const autorise = run(`legalChange(S.live, S.live.userSide, 7, ${JSON.stringify(autre)})`);
  const fin = skipMatchTalk(jeu.call('delegate'), jeu.call);
  assert.equal(fin.live.finished, true);
  assert.ok(fin.live.minute >= 80);
  assert.doesNotThrow(() => run('validateCareer(S)'));
  const preuve = JSON.parse(archive.preuve);
  assert.deepEqual(JSON.parse(run('JSON.stringify(S.live.subs.slice(0, 9))')), preuve[4], 'journal conservé jusqu’au coup de sifflet');
  const suite = jeu.call('finish_round');
  assert.equal(suite.live, null, 'résultat validé et journée close');
  assert.equal(autorise, false, 'la reprise conserve le neuvième mouvement historique sans rouvrir les retours tactiques');
  console.log('Ancien direct Monde : neuf mouvements conservés, quota épuisé, résultat validé.');
} finally { jeu.fermer(); }
