'use strict';
// Saison 2 : « Continuer » ne s'arrête pas sur l'infirmerie pour des joueurs dont le dossier médical a déjà été vu la saison d'avant
// (verif-saison.md, défaut 4 : « 15 Continuer à la suite à l'infirmerie, 13 joueurs non blessés »).
// Cause : le moteur oubliait, au changement de saison, quels joueurs étaient déjà blessés ou en reprise ; chacun rouvrait donc un rendez-vous
// médical (un clic par joueur) avant la direction. Seul un vrai changement d'état doit en ouvrir un : nouvelle blessure, nouvelle guérison.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const rendezVous = model => {
  const cm = model.clubLife.clubMeetings;
  return [cm.scene, ...cm.queue].filter(Boolean);
};
const medicaux = model => rendezVous(model).filter(e => e.kind === 'medical').map(e => ({ id: e.playerId, motif: e.sourceKey.split(':').slice(-2, -1)[0] }));

test('Nouvelle saison : pas de rendez-vous médical pour un joueur déjà en reprise ou déjà blessé, mais une blessure ou une guérison neuve en ouvre un', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, simulation: true });
  let rechargee = null;
  try {
    let model = M.creer(jeu);
    // Début de saison 1 : un joueur guéri en attente de reprise (A), un joueur blessé au protocole choisi (B). Le manager lit
    // les rendez-vous qu'ils ouvrent, sans décider la reprise de A (le joueur reste « en reprise »).
    const [a, b] = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const [a, b] = S.clubs[S.club].players.filter(p => !p.injury && !p.medicalV68);
      a.medicalV68 = { version: 1, protocol: 'standard', stage: 'reprise' };
      b.injury = 40; b.medicalV68 = { version: 1, protocol: 'standard', stage: 'blesse' };
      return [a.id, b.id];
    })())`));
    model = jeu.call('auto_lineup');
    // Comme le manager : protocole choisi pour le blessé, simple lecture pour la reprise ; puis « Continuer » ferme chaque rendez-vous.
    for (let n = 0; n < 12 && medicaux(model).length; n++) {
      const scene = model.clubLife.clubMeetings.scene;
      if (!scene.completed) model = scene.ackAllowed ? jeu.call('club_meeting_ack', { meetingId: scene.id }) : jeu.call('medical_protocol', { context: scene.context, id: scene.playerId, protocol: 'standard' });
      model = jeu.call('club_meeting_continue', { meetingId: scene.id });
    }
    model = jeu.regler(model);
    assert.deepEqual(medicaux(model), [], 'tous les rendez-vous de départ sont réglés');
    const recus = model.clubLife.clubMeetings.receipts.filter(r => r.kind === 'medical').map(r => r.playerId).sort();
    assert.deepEqual(recus, [a, b].sort(), 'saison 1 : A (reprise) et B (blessé) ont chacun eu leur rendez-vous');

    // Fin de la saison 1 (journées validées par le moteur) ; A et B sont toujours dans le même état.
    jeu.bridge.vm.run(`while (S.phase !== 'ended') finishRound(); (() => {
      const [a, b] = [${JSON.stringify(a)}, ${JSON.stringify(b)}].map(id => S.clubs[S.club].players.find(p => p.id === id));
      a.injury = 0; a.medicalV68 = { version: 1, protocol: 'standard', stage: 'reprise' };
      b.injury = 30; b.medicalV68 = { version: 1, protocol: 'standard', stage: 'blesse' };
    })(); ''`, 900000);
    // Un blessé de la dernière heure (F) : blessé après la fin de la saison 1, où le protocole n'est pas exigé, donc sans protocole choisi.
    const f = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const p = S.clubs[S.club].players.find(p => !p.injury && !p.medicalV68 && p.id !== ${JSON.stringify(a)} && p.id !== ${JSON.stringify(b)});
      p.injury = 30; delete p.medicalV68;
      S.clubMeetings.observed.players = S.clubMeetings.observed.players.filter(x => x.id !== p.id).concat([{ id: p.id, injured: true, stage: null, episode: 1 }]);
      return p.id;
    })())`));
    model = jeu.call('snapshot');
    assert.equal(model.meta.season, 1);
    assert.equal(model.meta.phase, 'ended');

    model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    const ouverts = medicaux(model);
    assert.ok(!ouverts.some(e => e.id === a), 'saison 2 : A, déjà en reprise, n\'ouvre pas de rendez-vous : ' + JSON.stringify(ouverts));
    assert.ok(!ouverts.some(e => e.id === b), 'saison 2 : B, déjà blessé au protocole choisi, n\'ouvre pas de rendez-vous : ' + JSON.stringify(ouverts));
    assert.deepEqual(ouverts.filter(e => e.id === f), [{ id: f, motif: 'injury' }], 'saison 2 : F, blessé sans protocole choisi, garde son alerte');
    assert.equal(rendezVous(model).find(e => e.playerId === f).ackAllowed, false, 'le protocole de F est exigé');

    // Les vrais besoins restent : une blessure neuve (C) demande son protocole, une guérison neuve (D) son point de reprise.
    model = jeu.regler(model);
    const [c, d] = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
      const [c, d] = S.clubs[S.club].players.filter(p => !p.injury && !p.medicalV68);
      c.injury = 3; d.medicalV68 = { version: 1, protocol: 'standard', stage: 'reprise' };
      return [c.id, d.id];
    })())`));
    model = jeu.call('auto_lineup');
    const neufs = medicaux(model);
    assert.deepEqual(neufs.filter(e => e.id === c), [{ id: c, motif: 'injury' }], 'blessure neuve : un rendez-vous obligatoire');
    assert.deepEqual(neufs.filter(e => e.id === d), [{ id: d, motif: 'reprise' }], 'guérison neuve : un rendez-vous de reprise');
    assert.ok(!neufs.some(e => e.id === a || e.id === b), 'A et B restent sans rendez-vous');
    const blessure = rendezVous(model).find(e => e.playerId === c);
    assert.equal(blessure.ackAllowed, false, 'le blessé garde son alerte : le protocole est exigé');

    // Rechargement : même carrière, mêmes rendez-vous (export puis import dans un moteur neuf).
    const texte = jeu.call('export').meta.exportText;
    rechargee = M.ouvrir({ testVm: true, hebdomadaire: true });
    const apres = rechargee.call('import', { text: texte });
    assert.deepEqual(apres.clubLife.clubMeetings, model.clubLife.clubMeetings, 'rendez-vous identiques après rechargement');
  } finally {
    jeu.fermer();
    if (rechargee) rechargee.fermer();
  }
});
