'use strict';
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const sha = texte => createHash('sha256').update(texte, 'utf8').digest('hex');
const options = { testVm: true, hebdomadaire: true, rapide: true };
const etat = jeu => sha(jeu.bridge.vm.run('JSON.stringify(S)'));

test('Monde : export joué sous 15 Mio, état et suite de la partie identiques après import', () => {
  const traite = M.ouvrir({ ...options, seed: 7 });
  let reprise;
  try {
    let model = traite.regler(traite.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
    model = M.jouer(traite, model, 1);
    const avant = etat(traite);
    const seed = traite.bridge.vm.seed();
    const now = traite.bridge.vm.run('Date.now()');
    const texte = traite.call('export').meta.exportText;
    const taille = Buffer.byteLength(texte, 'utf8');
    const doc = JSON.parse(texte);
    assert.equal(doc.exportVersion, 3, 'le format réduit est réellement exercé');
    assert.ok(taille < 15 * 1024 * 1024, `export réduit trop volumineux (${taille} octets)`);
    console.log(`Export Monde après un match : ${taille} octets`);

    const club = doc.state.clubs[doc.state.club];
    const joueur = club.players.find(p => Array.isArray(p.attributesV2));
    assert.ok(joueur && Array.isArray(joueur.skills), 'qualités et compétences encodées chez les pros');
    assert.ok(Array.isArray(doc.state.aiRoster.academies[0].players[0].skills), 'compétences encodées au centre de formation');
    const indice = club.players.indexOf(joueur);
    const originaux = JSON.parse(traite.bridge.vm.run(
      `JSON.stringify([S.clubs[S.club].players[${indice}].attributesV2, S.clubs[S.club].players[${indice}].skills])`
    ));
    // Un export v3 peut encore contenir d'anciens objets, à côté des nouvelles listes.
    const qualites = joueur.attributesV2;
    joueur.attributesV2 = originaux[0];
    joueur.skills = originaux[1];
    const mixte = JSON.stringify(doc);
    joueur.attributesV2 = qualites.slice(1);
    const tronque = JSON.stringify(doc);

    M.jouer(traite, model, 1);
    const suite = etat(traite);
    const graineFinale = traite.bridge.vm.seed();
    traite.fermer();

    reprise = M.ouvrir({ ...options, seed, now });
    const refus = reprise.brut('import', { text: tronque });
    assert.equal(refus.ok, false, 'liste tronquée refusée');
    assert.match(refus.error, /profil compact de joueur invalide/i);
    reprise.call('import', { text: mixte });
    assert.equal(etat(reprise), avant, 'objets anciens et listes compactes restitués à l’identique');
    model = reprise.call('import', { text: texte });
    assert.equal(etat(reprise), avant, 'état intégral importé identique au texte d’origine');
    assert.equal(reprise.bridge.vm.seed(), seed, 'graine identique avant la reprise');
    M.jouer(reprise, model, 1);
    assert.equal(reprise.bridge.vm.seed(), graineFinale, 'mêmes tirages après reprise');
    assert.equal(etat(reprise), suite, 'la carrière importée continue comme la partie d’une traite');
  } finally {
    traite.fermer();
    if (reprise) reprise.fermer();
  }
});
