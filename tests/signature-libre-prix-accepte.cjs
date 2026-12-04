'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, leanModel: true });
const id = 'small-1-0-0';
const { run } = jeu.bridge.vm;
try {
  creer(jeu);
  const [salaire, prime, effet] = JSON.parse(run(`JSON.stringify((()=>{
    club().cash = 30e6;
    budgetTransfertsEtat(true).enveloppe = 8e6;
    const joueur = talkPlayer('${id}', 'recruit');
    S.tonAgent = { version: 2, tons: {}, relations: { [agentJoueurId(joueur.id)]: -9 } };
    return [reservationWage(joueur, 'recruit', 3), contractFee(joueur, 'recruit'),
      nativeSystems.domain('tonAgent').ecartSeuil(joueur.id)];
  })())`));
  assert.ok(effet > 0, 'la relation avec l’agent augmente son seuil');
  const offre = { playerId: id, salaire, saisons: 3, prime };
  const { affaire } = jeu.call('affaire_contrat', offre).meta;
  assert.equal(affaire.etape, 4, 'l’agent a accepté l’offre');
  assert.equal(affaire.accord.salaire, salaire);
  const caisse = run('club().cash');
  const { affaire: signee } = jeu.call('affaire_signer', { id: affaire.id }).meta;
  assert.equal(signee.statut, 'conclu');
  assert.deepEqual([signee.accord.salaire, signee.accord.saisons, signee.accord.indemnite], [salaire, 3, prime]);
  assert.equal(run(`player('${id}').salary`), salaire);
  assert.equal(run(`player('${id}').contractEnd`), 3);
  assert.equal(run('club().cash'), caisse - prime);
} finally {
  jeu.fermer();
}
