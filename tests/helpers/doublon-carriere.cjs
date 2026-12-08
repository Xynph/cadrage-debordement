'use strict';
// Carrière Monde (club 0, Top 14) menée jusqu'à une semaine de doublon puis jusqu'au retour des internationaux, pour les
// tests et les captures de l'écran « Semaine de doublon ». Renvoie les deux exports écrits dans `dossier`.
const fs = require('node:fs');
const path = require('node:path');
const M = require('./carriere-monde.cjs');

function avancer(jeu, model, jusque, garde = 400) {
  for (let i = 0; i < garde; i++) {
    model = jeu.regler(model);
    if (jusque(model)) return model;
    if (process.env.CD_DOUBLON_TRACE && i % 5 === 0) console.error(model.meta.calendarToday, JSON.stringify(model.clubLife.semaineDoublon.arret), model.clubLife.semaineDoublon.absents.length, model.clubLife.semaineDoublon.retours.length);
    const cadence = model.meta.calendarCadence;
    if (cadence?.matchReady && model.next) model = M.jouerLeMatch(jeu, model);
    else model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
  throw Error('doublon : date introuvable (' + model.meta.calendarToday + ')');
}

function preparer(dossier, club = 0) {
  const depart = path.join(dossier, 'depart.json'), retour = path.join(dossier, 'retour.json');
  const jeu = M.ouvrir({ testVm: true, semaineDoublon: true, partieJoueur: true, rapide: true });
  try {
    let model = M.creer(jeu, club);
    const sd = m => m.clubLife.semaineDoublon;
    model = avancer(jeu, model, m => sd(m).arret?.raison === 'absents' && sd(m).titulaires >= 4);
    fs.writeFileSync(depart, jeu.call('export').meta.exportText);
    const info = { depart: model.meta.calendarToday, absents: sd(model).absents.length, titulaires: sd(model).titulaires };
    model = jeu.call('doublon_staff', { fixtureId: sd(model).fixtureId, mode: 'staff' });
    model = avancer(jeu, model, m => sd(m).retours.length > 0);
    fs.writeFileSync(retour, jeu.call('export').meta.exportText);
    return { ...info, retourLe: model.meta.calendarToday, retours: sd(model).retours.length, relais: sd(model).relaisRetour.joueurs.length };
  } finally { jeu.fermer(); }
}

module.exports = { preparer };

if (require.main === module) console.log(JSON.stringify(preparer(process.argv[2], Number(process.argv[3] || 0))));
