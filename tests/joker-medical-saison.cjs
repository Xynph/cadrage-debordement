'use strict';
// Joker médical en fin de saison : le joueur prêté repart dans son club avant les échéances de contrat, le compteur repart.
const assert = require('node:assert/strict');
const { monter } = require('./helpers/joker-medical.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

const j = monter();
const { jeu, lire, vue, joueur, etape } = j;
try {
  j.blesserLongtemps();
  const { preteur } = j.sousContrat(j.choisis[1]);
  etape('joker signé');
  preparerFin(jeu);
  etape('saison close');
  const modele = jeu.regler(jeu.call('next_season', { confirmed: true }));
  etape('saison suivante');
  assert.equal(joueur(preteur.playerId), null);
  assert.equal(lire('S.jokerMedical.contrats.every(x=>x.termine!==null&&x.motif==="saison")'), true);
  assert.equal(lire(`S.clubs.filter(c=>c.id!==S.club).some(c=>c.players.some(p=>p.id===${JSON.stringify(preteur.playerId)}))||S.economy.freeAgents.some(p=>p.id===${JSON.stringify(preteur.playerId)})`), true);
  assert.equal(modele.clubLife.jokerMedical.compteur.restants, 2);
  assert.ok(vue());
  console.log('PASS joker médical, fin de saison');
} finally { jeu.fermer(); }
