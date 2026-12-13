'use strict';
// Directeur (03/12) : un direct commencé avant le lot (sans `bancVersion`) se finit avec les anciennes règles
// de remplacement (8 entrées, 4 retours tactiques), à travers export et import ; un `bancVersion` hostile est refusé.
// Complète banc-reprise-ancien-direct, dont l'archive est produite par le lot et porte donc bancVersion=1.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const options = { hebdomadaire: true, rapide: true, testVm: true, matchResume: false };

let texte;
{
  const jeu = ouvrir(options);
  const run = code => jeu.bridge.vm.run(code);
  try {
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false });
    assert.equal(run('S.live.bancVersion'), 1, 'un direct créé hors rejeu prend les nouvelles règles');
    for (const valeur of ['null', '2', '"1"', '{}']) {
      const message = run(`(() => { const avant = S.live.bancVersion; S.live.bancVersion = ${valeur};
        try { validateCareer(S); return 'accepté'; } catch (e) { return e.message; } finally { S.live.bancVersion = avant; } })()`);
      assert.equal(message, 'Cette version des remplacements n’est pas prise en charge.', `bancVersion ${valeur} refusé`);
    }
    // Sauvegarde d'avant le lot : pas de champ, aucun mouvement encore.
    run('delete S.live.bancVersion');
    assert.equal(run('S.live.subs.length'), 0);
    texte = jeu.call('export').meta.exportText;
  } finally { jeu.fermer(); }
}

const jeu = ouvrir(options);
const run = code => jeu.bridge.vm.run(code);
try {
  jeu.call('import', { text: texte });
  assert.equal(run('S.live.bancVersion'), undefined, 'le direct importé garde le régime de sa création');
  const r = JSON.parse(run(`(() => { const l = S.live, side = l.userSide, sh = l.sheets[side]; l.paused = true;
    const slot = [...sh.on.keys()].find(i => i >= 3 && sh.bench.some(id => slotEligible(matchPlayer(l, side, id), i)));
    const entrant = sh.bench.find(id => slotEligible(matchPlayer(l, side, id), slot)), sortant = sh.on[slot];
    const entree = revisedSub(l, side, slot, entrant);
    const retourPermis = legalChange(l, side, slot, sortant);
    const retour = retourPermis && revisedSub(l, side, slot, sortant);
    return JSON.stringify({ entree, retourPermis, retour, retours: sh.tacticalReturns, motifs: l.subs.map(s => s.reason) }); })()`));
  assert.equal(r.entree, true);
  assert.equal(r.retourPermis, true, 'ancien direct : le titulaire sorti peut revenir (retour tactique)');
  assert.equal(r.retour, true);
  assert.equal(r.retours, 1);
  assert.ok(!r.motifs.includes('replacement'), 'pas de motif propre aux nouvelles règles');
  assert.doesNotThrow(() => run('validateCareer(S)'));
  const fin = skipMatchTalk(jeu.call('delegate'), jeu.call);
  assert.equal(fin.live.finished, true);
  assert.equal(run('String(S.live.bancVersion)'), 'undefined', 'régime inchangé jusqu’au coup de sifflet');
  assert.doesNotThrow(() => run('validateCareer(S)'));
  assert.equal(jeu.call('finish_round').live, null, 'résultat validé et journée close');
  console.log('Ancien direct sans marque : anciennes règles jusqu’au bout, champ hostile refusé.');
} finally { jeu.fermer(); }
