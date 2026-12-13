'use strict';
// « Enfant du club » sur une carrière Monde réellement créée : première promotion, centre, passage
// pro avec son remplaçant, nouvelle génération.
const assert = require('node:assert/strict');
const journeeJeunes = require('../native/engine/journee-jeunes.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const J = journeeJeunes();
const jeu = ouvrir({ seed: 11, hebdomadaire: true, testVm: true });
try {
  let model = creer(jeu, 29);
  const lire = code => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
  const reconnus = (liste, club) => liste.filter(p => J.estEnfantDuClub(p, club)).length;
  const serie = p => Number(p.id.split('-')[3]);

  const centre = lire('S.development.academy');
  const premiere = centre.filter(p => serie(p) <= 14);
  assert.equal(premiere.length, 15, 'première promotion de la carrière');
  assert.equal(reconnus(centre, 29), centre.length, 'tout le centre du club');
  assert.equal(reconnus(lire('S.clubs[29].players'), 29), 0, 'aucun pro de départ');
  for (const c of lire('S.aiRoster.academies')) assert.equal(reconnus(c.players, c.clubId), c.players.length, 'centre du club ' + c.clubId);

  // Passage pro d'un jeune de la première promotion, seul à son poste : le centre crée son remplaçant.
  model = jeu.call('academy_activate', { ...model.clubLife.academyPathways.context, confirmed: true });
  const choisi = premiere.find(p => p.age <= 18);
  jeu.bridge.vm.run(`S.development.academy=S.development.academy.filter(p=>p.id===${JSON.stringify(choisi.id)}||p.pos!==${JSON.stringify(choisi.pos)})`);
  assert.equal(jeu.bridge.vm.run(`CDEspoirsProV77.promote(S,${JSON.stringify(choisi.id)},2,()=>true)`), true, 'passage pro');
  const apres = lire('S.development.academy');
  const remplacant = apres.find(p => serie(p) >= 9000 && serie(p) < 20000);
  assert.ok(remplacant, 'remplaçant créé');
  const enfants = J.enfantsDuClub(29, { effectif: lire('S.clubs[29].players'), centre: apres });
  assert.deepEqual(enfants.effectif.map(p => p.id), [choisi.id]);
  assert.ok(enfants.centre.some(p => p.id === remplacant.id), 'remplaçant reconnu');
  assert.equal(enfants.centre.length, apres.length);

  // Nouvelle génération, par le générateur réel du jeu.
  jeu.bridge.vm.run('S.season+=1;CDNativeAcademyGroups.afterSeason(S,S.club)');
  const generation = lire('S.academyIntake.players');
  assert.ok(generation.length >= 12);
  assert.equal(reconnus(generation, 29), generation.length, 'nouvelle génération');
  assert.ok(generation.every(p => J.formation(p.id).saison === 2));
  console.log('journee-jeunes-carriere : ' + centre.length + ' au centre, ' + generation.length + ' nouveaux, reconnus');
} finally {
  jeu.fermer();
}
