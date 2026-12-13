'use strict';
// Aides communes des suites tests/feuille-fm*.cjs (composition « comme FM », 03/12/2026), découpées pour le délai CI.
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const M = require('./carriere-monde.cjs');
const { skipMatchTalk } = require('./scene-match-talks.cjs');
const ventes = require('../../native/engine/vente-joueurs.json');
const mutations = require('../../native/engine/calendrier-mutations.json');
const VIDE = Array(23).fill(null);
const run = (jeu, code) => jeu.bridge.vm.run(code);
const lire = (jeu, code) => JSON.parse(run(jeu, 'JSON.stringify(' + code + ')'));
const feuille = jeu => lire(jeu, '[...S.lineup,...S.reserves]');
const jeunes = jeu => lire(jeu, 'club().players.filter(p=>p.espoirLoan||p.id.startsWith("academy-")).map(p=>p.id)');
const creer = (jeu, mode, club = 102) => jeu.regler(jeu.call('new_career', {
  mode: 'world-champ', club, ...(mode === undefined ? {} : { feuille: mode }),
}));
function monde(options, scenario) {
  const jeu = M.ouvrir({ testVm: true, leanModel: true, ...options });
  try { scenario(jeu); } finally { jeu.fermer(); }
}
const JOUR_DU_MATCH = `S.worldMode.day=0;
    S.worldMode.day=(Date.parse(CDWorldCareer.userFixture(S).date)-Date.parse(CDWorldCareer.calendarToday(S)))/86400000;`;
const SANS_PILIER_GAUCHE = `for(const p of club().players)if(p.pos==='Pilier gauche')p.injury=4;`;
// Témoin hors de S (il survit à la copie d'annulation d'un refus) : messages de l'adjoint et jeunes en feuille à cet instant.
const TEMOIN_MESSAGES = `globalThis.rl27Temoin=[];{const m=managerMessage;managerMessage=function(titre,...reste){
    globalThis.rl27Temoin.push({titre,jeunes:club().players.filter(p=>p.espoirLoan).length});return m.call(this,titre,...reste);};}`;

module.exports = { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES };
