'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true });
const run = source => jeu.bridge.vm.run(source);
try {
  jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu)), { delegue: false });
  jeu.call('tick', { minute: true });
  const { cle, id, fraicheurStaff } = JSON.parse(run(`JSON.stringify((() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    const qualite = (id, slot) => noteAuPoste(matchPlayer(l, side, id), slot);
    const slot = sh.on.findIndex((out, i) => out && eligibleChanges(l, side, i).length >= 2 &&
      eligibleChanges(l, side, i).some(p => qualite(out, i) - qualite(p.id, i) > FRAICHEUR.niveau.tolere));
    const x = nativeSystems.domain('matchIncidents').start(l, side, slot, 'blessure');
    const c = l.incidentChoix;
    if (!x || !c) throw Error('aucun choix sur blessure');
    const ecart = id => Math.max(0, qualite(x.id, slot) - qualite(id, slot) - FRAICHEUR.niveau.tolere);
    const id = c.options.find(id => ecart(id) !== ecart(c.entrant));
    if (!id || sh.used.includes(id)) throw Error('pas d’entrant frais d’un autre niveau');
    return { cle: c.cle, id, fraicheurStaff: fraicheurCamp(l, side, 'jeu') };
  })())`));
  jeu.call('match_incident_choice', { cle, id });
  const { enDirect, recalculee } = JSON.parse(run(`JSON.stringify((() => {
    const l = S.live, side = l.userSide;
    return { enDirect: fraicheurCamp(l, side, 'jeu'), recalculee: fraicheurCamp(JSON.parse(JSON.stringify(l)), side, 'jeu') };
  })())`));
  assert.notEqual(recalculee, fraicheurStaff, 'les deux joueurs ont des apports distincts');
  assert.equal(enDirect, recalculee, 'le direct utilise la fraîcheur calculée pour l’entrant choisi');
  console.log('Choix sur blessure : la fraîcheur affichée par le calcul du direct correspond au nouvel entrant');
} finally {
  jeu.fermer();
}
