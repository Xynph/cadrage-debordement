'use strict';
// Début de carrière au 13/07 : la carrière internationale est déjà datée de l'ouverture (17/08), ses matchs d'été sont
// tirés à la création. Rien de daté d'aujourd'hui ou plus tard ne doit apparaître comme joué ou arrivé (résultats,
// classements, prochain match, convocations, courriers) ; chaque élément réapparaît à sa date ; la sauvegarde ne
// change pas et aucune action n'est bloquée.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-avant-saison-'));
let jeu = ouvrir({ testVm: true, dataDir });
const run = source => jeu.bridge.vm.run(source);
const etat = () => JSON.parse(run('JSON.stringify(S.national)'));
const fixtures = model => model.international.editions.flatMap(edition => edition.fixtures);
const avance = (model, jusquau) => {
  for (let n = 0; n < 60 && model.meta.preseason && model.meta.calendarToday < jusquau; n++) {
    model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  }
  return model;
};

// Tout ce que l'écran présente comme joué ou arrivé est antérieur au jour du jeu (courriers : au plus tard ce jour).
function controler(model) {
  const jour = model.meta.calendarToday, international = model.international;
  const enregistres = Object.assign({}, ...Object.values(etat().career.results));
  assert.deepEqual(fixtures(model).filter(f => f.result && f.date >= jour).map(f => f.date + ' ' + f.id), [], jour + ' : résultat futur affiché');
  for (const f of fixtures(model)) {
    if (f.date < jour && enregistres[f.id]) assert.deepEqual(f.result, enregistres[f.id], jour + ' : résultat passé ' + f.id);
  }
  for (const edition of international.editions) {
    for (const table of edition.tables) for (const row of table.rows) {
      const joues = edition.fixtures.filter(f => f.result && f.date < jour && [f.homeId, f.awayId].includes(row.teamId)).length;
      assert.ok(row.played <= joues, `${jour} : classement ${edition.id} ${row.teamId} compte ${row.played} matchs pour ${joues} joués`);
    }
  }
  assert.deepEqual(international.callups.filter(camp => camp.from > jour), [], jour + ' : convocation future');
  assert.equal(international.availability.date, jour, 'absences à la date du jeu');
  assert.deepEqual(international.availability.players.filter(p => p.from > jour), [], jour + ' : absent d’une fenêtre future');
  assert.deepEqual(international.mail.filter(mail => mail.date > jour).map(mail => mail.id), [], jour + ' : courrier futur');
  const appeles = new Set(etat().career.callups.filter(camp => camp.from <= jour && jour <= camp.through).flatMap(camp => camp.playerIds));
  assert.deepEqual(model.squad.filter(p => p.playerFacts?.onInternationalDuty && !appeles.has(p.id)).map(p => p.name), [], jour + ' : « En sélection » avant le rassemblement');
  if (model.meta.preseason) {
    assert.equal(international.currentManagedFixture, null, jour + ' : aucun match à jouer pendant l’avant-saison');
    assert.notEqual(model.meta.nationalMatchToday, true);
  }
}

try {
  let model = creer(jeu, 7);
  assert.equal(model.meta.calendarToday, '2026-07-13');
  assert.ok(model.meta.preseason, 'avant-saison');
  const depart = etat();
  const caches = Object.values(depart.career.results).flatMap(Object.keys).length;
  assert.ok(fixtures(model).some(f => f.date < '2026-07-13' && f.result), 'l’historique d’avant la carrière reste');
  assert.ok(fixtures(model).some(f => f.date === '2026-07-18' && !f.result), 'le match du 18/07 est à venir');
  assert.ok(depart.mail.some(mail => mail.date === '2026-08-17'), 'courriers datés de l’ouverture dans la sauvegarde');
  assert.ok(depart.career.callups.some(camp => camp.from === '2026-07-26'), 'rassemblement du 26/07 dans la sauvegarde');
  controler(model);

  // Candidatures (07/12/2026) : aucune offre au départ. Un poste libre reste consultable ; le harnais de test le prend
  // directement (réglage absent du jeu, l'acceptation d'une offre en avant-saison est couverte par selections-candidature) ;
  // le sélectionneur n'a aucun match à jouer ni de journée bloquée.
  assert.ok(!model.international.jobs.some(job => job.status === 'offre'), 'aucune offre de sélectionneur au départ');
  const offre = model.international.jobs.find(job => ['vacant', 'interim'].includes(job.status));
  assert.ok(offre, 'poste de sélectionneur libre toujours consultable');
  const nation = offre.nation;
  const avantOffre = jeu.bridge.vm.seed();
  model = jeu.call('national_take_job', { nation, role: 'dual', confirmed: true });
  assert.equal(model.international.nation, nation);
  assert.equal(jeu.bridge.vm.seed(), avantOffre);
  controler(model);
  assert.ok(model.international.nextManagedFixture && model.international.nextManagedFixture.date >= model.meta.calendarToday, 'prochain match de la sélection');
  assert.ok(!model.international.nextManagedFixture.result);
  const sauve = etat();

  model = avance(model, '2026-07-18');
  controler(model);
  model = avance(model, '2026-07-20');
  assert.equal(model.meta.calendarToday, '2026-07-20');
  controler(model);
  assert.ok(fixtures(model).filter(f => f.date === '2026-07-18').every(f => f.result), 'le 18/07 passé, les scores apparaissent');
  assert.deepEqual(etat(), sauve, 'la carrière internationale enregistrée ne change pas');

  // Partie rechargée : même affichage, même état.
  jeu.bridge.close();
  jeu = ouvrir({ testVm: true, dataDir });
  model = jeu.call('snapshot');
  assert.equal(model.meta.calendarToday, '2026-07-20');
  assert.deepEqual(etat(), sauve);
  controler(model);

  model = avance(model, '2026-08-02');
  controler(model);
  assert.ok(model.international.callups.some(camp => camp.from === '2026-07-26'), 'le rassemblement apparaît à sa date');
  assert.ok(model.international.availability.absentCount > 0);
  assert.ok(model.squad.some(p => p.playerFacts?.onInternationalDuty));

  model = avance(model, '2026-08-17');
  assert.ok(!model.meta.preseason, 'calendrier ouvert');
  controler(model);
  assert.ok(fixtures(model).filter(f => f.date < '2026-08-17').every(f => f.result), 'tous les matchs d’été ont un score');
  const courriers = new Set(model.international.mail.map(mail => mail.id));
  for (const mail of sauve.mail) assert.ok(courriers.has(mail.id), 'courrier arrivé à sa date : ' + mail.id);
  assert.ok(Object.values(etat().career.results).flatMap(Object.keys).length >= caches, 'aucun résultat effacé');
  console.log('Avant-saison internationale : rien de futur affiché, tout réapparaît à sa date, sauvegarde inchangée.');
} finally {
  jeu.fermer();
  fs.rmSync(dataDir, { recursive: true, force: true });
}
