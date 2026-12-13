'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true });
let reprise;
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const offreIds = JSON.parse(run(`JSON.stringify((()=>{
    const piliers=club().players.filter(p=>p.pos===POS[2]);
    if(piliers.length!==3)throw Error('Trois piliers droits attendus');
    const acheteurs=S.clubs.filter(c=>c.id!==S.club&&c.cash>=2000000&&calIASuivante(c).places>0);
    return piliers.slice(0,2).map((p,i)=>{
      const id='vente-pilier-'+i;
      S.economy.offers.push({id,playerId:p.id,buyer:acheteurs[i].id,fee:10000,expires:S.economy.week+1});
      return id;
    });
  })())`));
  const accepter = offerId => ({ offerId, action: 'accept', confirmed: true });
  const premiere = jeu.call('sale_answer', accepter(offreIds[0])).meta.saleAnswer;
  assert.equal(premiere.deferred, true, 'la première vente est conclue pour la bascule');
  jeu.bridge.close();
  reprise = ouvrir({ dataDir: jeu.dataDir, testVm: true, hebdomadaire: true });
  const m = reprise.call('snapshot');
  assert.ok(m.squad.some(p => p.id === premiere.playerId), 'le premier pilier joue encore au club');
  const seconde = m.sales.offers.find(o => o.id === offreIds[1]);
  assert.ok(seconde, 'la seconde offre figure encore parmi les offres reçues');
  const refus = reprise.brut('sale_answer', accepter(offreIds[1]));
  assert.deepEqual({ disponible: seconde.accept.available, acceptee: refus.ok }, { disponible: false, acceptee: false },
    'une vente déjà conclue doit compter dans la couverture par poste après rechargement');
  assert.match(refus.error, /feuille de 23 complète|deux piliers de chaque côté/);
  const motifVendeur = reprise.bridge.vm.run(`(()=>{
    const vendeur=S.club, offre=venteOffre(${JSON.stringify(offreIds[1])});
    S.club=offre.buyer;
    try { return nativeSystems.domain('interclubMarket').devisVendeur(offre.playerId,vendeur).releaseReason; }
    finally { S.club=vendeur; }
  })()`);
  assert.match(motifVendeur, /Le vendeur (?:doit conserver deux joueurs|conserve au moins)/,
    'le marché entre clubs lit lui aussi les départs déjà actés');
  assert.equal(reprise.bridge.vm.run("venteExecuterAccords('ventes')"), 1);
  assert.equal(reprise.bridge.vm.run('club().players.filter(p=>p.pos===POS[2]).length'), 2);
  console.log('Vente successive : la seconde est bloquée et deux piliers droits restent au club.');
} finally {
  reprise?.fermer();
  jeu.fermer();
}
