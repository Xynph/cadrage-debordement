'use strict';
// Carrière Monde réelle menée jusqu'à un imprévu en attente (imprevus-carriere.cjs). Les fréquences sont forcées dans la
// VM de test seulement : l'état obtenu est celui qu'écrit le jeu. Polémique : un club modeste, jusqu'à une courte
// défaite avec un fait tardif. `options.dataDir` : la carrière est gardée sur disque (reprise par le jeu Godot).
const M = require('./carriere-monde.cjs');
const registre = require('../../native/engine/world-registry.json');

const FORCER = {
  car: 'CDImprevus.REGLES.frequences.car.parSaison=1000',
  gel: 'CDImprevus.REGLES.frequences.gel.parSaison=1000;CDImprevus.REGLES.frequences.gel.mois=[7,8,9,10,11,12,1,2]',
  polemique: 'CDImprevus.REGLES.frequences.polemique.parSaison=1000;Object.assign(CDImprevus.REGLES.frequences.polemique,{ecartMax:200,minuteTardive:1})',
};

function preparer(type, options = {}) {
  const club = registre.clubs.find(c => (type === 'polemique' ? /Perpignan|Montauban|Bayonne|Vannes/ : /Toulouse/).test(c.name)).id;
  const jeu = M.ouvrir({ testVm: true, imprevus: true, mandatoryPress: false, ...(options.dataDir ? { dataDir: options.dataDir } : { simulation: true }) });
  let m = M.creer(jeu, club);
  const vm = code => jeu.bridge.vm.run(code);
  vm(FORCER[type]);
  let matchs = 0;
  for (let n = 0; n < 150 && matchs <= 10 && !m.clubLife.imprevus?.attente; n++) {
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); matchs++; continue; }
    const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday });
    if (!r.ok) throw new Error(`Avance refusée le ${m.meta.calendarToday} : ${r.error}`);
    m = r.model;
    if (!m.clubLife.imprevus?.attente) m = jeu.regler(m);
  }
  // Rendez-vous du même jour (point médical d'un blessé du match, conférence) : ils passent avant l'imprévu, dont la fenêtre ne
  // s'ouvre qu'une fois qu'il est la première action à faire.
  if (m.clubLife.imprevus?.attente) m = jeu.regler(m);
  if (!m.clubLife.imprevus?.attente) throw new Error(`Aucun imprévu « ${type} » après ${matchs} matchs.`);
  return { jeu, modele: m, vm, club };
}

module.exports = { preparer, FORCER };
