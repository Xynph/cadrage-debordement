'use strict';
// Niveau au poste (docs/niveau-au-poste-20261126.md) : un titulaire nettement plus faible que la norme de son poste se
// sent dans la phase de son poste (pilier → mêlée et pénalités de mêlée, talonneur → touche, ailier → essais,
// buteur → réussite au but), sans écraser le hasard, et une équipe ordinaire n'a aucun effet. Préparation commune :
// helpers/niveau-poste.cjs. Les matchs du pilier sont dans match-niveau-poste-melee.cjs (durée).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { phases, VARIANTES, bilanDe, borner } = require('./helpers/niveau-poste.cjs');

// L'ailier pèse peu par match et les remplacements au poste (K3) le font parfois sortir. Mesure du 27/12/2026 sur
// 8 000 matchs : −0,164 essai, bruit ± 0,029 sur 1 500 (± 0,035 sur 1 000), seuil −0,05 gardé. Pas plus : durée de la suite.
// Buteur : marge à ± 0,65 point sur 400 matchs (+0,51 le 25/12/2026, +0,52 avec le réglage d'avant, pour une borne à 0,5) ; +0,13 ± 0,43 sur 1 000. Même borne,
// mêmes graines.
const MATCHS = { talonneur: 400, ailier: 1500, buteur: 1000 };

test('Phases du poste : une équipe ordinaire sans effet, un titulaire faible pèse dans sa phase', () => {
  const ref = phases(null);
  console.log('référence', JSON.stringify(ref));
  assert.ok(Math.abs(ref.finition) <= .04 && Math.abs(ref.percee) <= .04, `équipe ordinaire : finition ${ref.finition.toFixed(3)}, percée ${ref.percee.toFixed(3)}`);
  const ail = phases(VARIANTES.ailier);
  assert.ok(ref.finition - ail.finition >= .015 && ref.finition - ail.finition <= .12, `ailier faible : finition ${ref.finition.toFixed(3)} → ${ail.finition.toFixed(3)}`);
  assert.ok(ref.finition - ail.finition > ref.percee - ail.percee, 'les ailiers pèsent plus en finition qu’en percée');
  const pil = phases(VARIANTES.pilier);
  const dMelee = ref.melee - pil.melee, dMoy = ref.meleeMoy - pil.meleeMoy;
  assert.ok(dMelee >= 1.5 * dMoy, `piliers faibles : mêlée −${dMelee.toFixed(1)} contre −${dMoy.toFixed(1)} en moyenne simple`);
  const tal = phases(VARIANTES.talonneur);
  assert.ok(ref.touche - tal.touche > 1.2 * (ref.toucheMoy - tal.toucheMoy), `talonneur faible : touche −${(ref.touche - tal.touche).toFixed(1)} contre −${(ref.toucheMoy - tal.toucheMoy).toFixed(1)}`);
  const but = phases(VARIANTES.buteur);
  assert.ok(ref.but - but.but >= .05, `buteur faible : réussite ${ref.but.toFixed(3)} → ${but.but.toFixed(3)}`);
});

test('Matchs joués : effet visible au poste, borné, le hasard garde sa place', () => {
  const bilan = bilanDe(MATCHS);
  console.log('écarts appariés (%s) : %s', JSON.stringify(MATCHS), JSON.stringify(bilan));
  assert.ok(bilan.talonneur.touche <= -3, `talonneur faible : touches gardées ${bilan.talonneur.touche} points`);
  assert.ok(bilan.ailier.essais <= -.05, `ailier faible : essais ${bilan.ailier.essais}`);
  assert.ok(bilan.buteur.buts <= -1, `buteur faible : réussite ${bilan.buteur.buts} points`);
  borner(assert, bilan);
});
