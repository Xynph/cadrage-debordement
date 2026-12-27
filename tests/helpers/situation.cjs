'use strict';
// Situations POSÉES par un test de carrière (docs/tests-robustes-20261114.md, § 6), au lieu d'attendre qu'une vraie saison les
// produise ou de choisir la graine qui les donne. Le moteur garde ses réglages d'aujourd'hui ; les matchs restent vraiment joués.
// `jeu` : tests/helpers/carriere-monde.cjs, ouvert avec testVm: true.
const vm = (jeu, code) => jeu.bridge.vm.run(code);

// Écart de niveau d'un club (joueurs et potentiel), posé avant les matchs : assez grand, il décide du sort d'une série ou d'une
// saison quels que soient la graine et les réglages du match. Bornes du jeu : 40 à 95.
function decalerNiveau(jeu, ecart, club = 'S.club') {
  vm(jeu, `for(const p of S.clubs[${club}].players){p.rating=Math.max(40,Math.min(95,p.rating+(${ecart})));if(p.dev&&p.dev.potential<p.rating)p.dev.potential=p.rating;}0`);
}

// Groupe du manager au complet le jour du match : personne de blessé, suspendu ni fatigué.
function groupeAuComplet(jeu) {
  vm(jeu, 'for(const p of S.clubs[S.club].players){p.injury=0;p.suspension=0;p.condition=95;}0');
}

// Jour du match prêt : la séance de la semaine (que le coup d'envoi lancerait) est faite, puis le groupe est remis au complet et la
// feuille refaite. Plus aucun blessé ne peut naître entre ce point et le coup d'envoi.
function jourDeMatchPret(jeu, model) {
  model = jeu.regler(model);
  if (!vm(jeu, 'S.trained')) model = jeu.regler(jeu.call('train'));
  groupeAuComplet(jeu);
  model = jeu.regler(jeu.call('auto_lineup'));
  return model;
}

module.exports = { decalerNiveau, groupeAuComplet, jourDeMatchPret };
