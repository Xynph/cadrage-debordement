'use strict';
// Carrière Monde réelle menée jusqu'à un dilemme ouvert (dilemmes-carriere.cjs), gardée sur disque pour le jeu Godot.
// La probabilité du jour est forcée dans la VM de test seulement : l'état obtenu est celui qu'écrit le jeu.
const M = require('./carriere-monde.cjs');

function preparer(options = {}) {
  const jeu = M.ouvrir({ testVm: true, dilemmes: true, mandatoryPress: false, ...(options.dataDir ? { dataDir: options.dataDir } : { simulation: true }) });
  let m = M.creer(jeu, options.club);
  const vm = code => jeu.bridge.vm.run(code);
  vm('CDDilemmes.REGLES.plafonds.probaParJour=1');
  for (let n = 0; n < 90 && !m.clubLife.dilemmes?.ouvert; n++) {
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    m = jeu.regler(m);
    if (m.clubLife.dilemmes?.ouvert) break;
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  if (!m.clubLife.dilemmes?.ouvert) throw new Error('Aucun dilemme ouvert.');
  return { jeu, modele: m, vm };
}

module.exports = { preparer };
