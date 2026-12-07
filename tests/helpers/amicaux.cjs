'use strict';
// Outils communs aux preuves des amicaux confiés au staff (lot 1, 07/12/2026) : carrière avec journal, empreinte de ce
// qu'un amical peut toucher. Utilisés tels quels par le générateur de la base figée sur main
// (scripts/generer-amicaux-main.cjs) et par tests/amicaux-staff-rejeu-main.cjs.
const crypto = require('node:crypto');
const E = require('./effets-simules.cjs');

const lire = (jeu, expression) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expression})`));
// Sauvegarde complète mensuelle : le journal garde les jours d'amical jusqu'à la coupure.
const ouvrir = dataDir => E.ouvrir(dataDir, { savePolicy: 'mois' });
function empreinte(jeu) {
  const texte = jeu.bridge.vm.run(`JSON.stringify({date:CDReprise.today(S),season:S.season,round:S.round,preseason:S.preseason??null,
   reprise:S.reprise,news:S.news,morale:S.morale,historique:S.history.length,jeunes:S.development.academy,
   clubs:S.clubs.map(c=>c.players.map(p=>[p.id,p.rating,p.condition,p.injury||0,p.physicalLoad??null,p.dev?.minutes??null,
    p.dev?.careerMinutes??null,p.dev?.appearances??null,p.commotion??null,p.injuryOrigin??null]))})`);
  return { graine: jeu.bridge.vm.seed(), sha: crypto.createHash('sha256').update(texte).digest('hex') };
}
// Un jour de calendrier comme le manager (rendez-vous réglés), « Continuer » une fois sur deux.
function jour(jeu, model, continuer = false) { return E.avancer(jeu, model, continuer); }
function jusqua(jeu, model, date, continuer = false) {
  for (let i = 0; i < 120 && model.meta.calendarToday < date; i++) model = jour(jeu, model, continuer && i % 2 === 1);
  return model;
}

module.exports = { ...E, ouvrir, lire, empreinte, jour, jusqua };
