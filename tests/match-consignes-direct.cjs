'use strict';
// Consignes données en direct (lot K1 « poids des décisions du manager », docs/consignes-direct-20261126.md).
// Léo : « changer joueurs/tactique DOIT changer le match ». Mesure de départ (main 903d723e2) : posées à la 50e,
// « Jeu au pied », « Relance », « Touche », « Ballon porté », « Mêlée » laissaient la suite du match identique dans 60 à
// 95 % des cas, et « Fin de match » ne bougeait ni le temps de jeu ni le score.
// Méthode : carrière Monde, club du joueur faible (102), affiches et graines fixes. Pour chaque consigne, le même match
// est joué deux fois avec la même graine : sans consigne, puis avec la consigne posée à la 50e (match en pause, comme
// dans la fenêtre Équipe). Jusqu'à la 50e, les deux journaux sont identiques ; ensuite on compte les matchs dont la suite
// change, et l'effet sur la phase visée, dans le bon sens et borné (sous l'effet d'un passage au plan « occupation »).
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { mesurer, USER, MINUTE } = require('./helpers/consignes-direct.cjs');

// 192 matchs (24 affiches × 8 graines, mêmes graines de départ ; accord de Léo du 27/11/2026 : « OK pour élargir
// match-consignes-direct (plus de matchs, même seuil, mêmes graines) ») : sur 24 matchs, chaque réglage du moteur faisait
// tomber une consigne au hasard (une touche de plus ou de moins change la suite) ; seuils et assertions inchangés.
const GRAINES = 8;
const CONSIGNES = {
  piedJeu: ['moins', 'plus'], rythme: ['lent', 'rapide'], relance: ['degager', 'relancer'], finDeMatch: ['montre', 'tout'],
  rucks: ['prudente', 'agressive'], discipline: ['stricte', 'limite'], touche: ['sure', 'risquee'], maul: ['jamais', 'souvent'],
  melee: ['vite', 'pousser'], coupsEnvoi: ['longs', 'courts'], cible: ['aile', 'ouvreur']
};
// Part minimale de matchs dont la suite change (mesure de départ entre parenthèses, 200 matchs). Le plan d'attaque change
// la suite de tous les matchs ; une consigne reste un peu en dessous, et celles qui ne jouent que sur une phase rare
// (touche, ballon porté, mêlée) moins encore.
const SUITE_MIN = {
  'piedJeu=moins': .4, 'piedJeu=plus': .4, 'relance=degager': .3, 'relance=relancer': .4, 'finDeMatch=montre': .8, 'finDeMatch=tout': .8,
  'touche=sure': .20, 'touche=risquee': .4, 'maul=jamais': .2, 'maul=souvent': .25, 'melee=vite': .25, 'melee=pousser': .3
};
const SUITE_DEFAUT = .4;

test('Chaque consigne donnée à la 50e change la suite du match, dans le bon sens et sans écraser le hasard', { timeout: 1200000 }, () => {
  const R = mesurer(CONSIGNES, GRAINES), base = R.base, n = base.length;
  const moy = (k, f) => R[k].reduce((a, x, i) => a + f(x.d, base[i].d), 0) / n;
  const ecart = (k, cle) => moy(k, (v, b) => v[cle] - b[cle]);
  const taux = (k, a, b) => R[k].reduce((s, x) => s + x.d[a], 0) / Math.max(1, R[k].reduce((s, x) => s + x.d[b], 0));
  const lignes = [];
  for (const k of Object.keys(R)) {
    if (k === 'base') continue;
    assert.ok(R[k].every(x => x.ok), k + ' : consigne posée à la 50e');
    assert.ok(R[k].every((x, i) => x.avant === base[i].avant), k + ' : rien ne change avant la 50e');
    const suite = R[k].filter((x, i) => x.suite !== base[i].suite).length / n;
    lignes.push(`${k.padEnd(18)} suite changée ${(100 * suite).toFixed(0).padStart(3)} %  coups de pied ${ecart(k, 'coups').toFixed(2)}  actions ${ecart(k, 'actions').toFixed(2)}  ` +
      `touches gagnées ${(100 * taux(k, 'touchesG', 'touches')).toFixed(0)} %  pénalités ${ecart(k, 'penalites').toFixed(2)}  tirs ${ecart(k, 'tirs').toFixed(2)}  portés ${ecart(k, 'porte').toFixed(2)}  marge ${moy(k, (v, b) => (v.points - v.encaisses) - (b.points - b.encaisses)).toFixed(2)}`);
    if (k === 'plan=occupation') continue;
    assert.ok(suite >= (SUITE_MIN[k] ?? SUITE_DEFAUT), `${k} : suite du match changée dans ${(100 * suite).toFixed(0)} % des matchs seulement`);
    // Le hasard garde sa place : jamais tous les matchs gagnés ou perdus d'un coup, marge bornée.
    const marge = moy(k, (v, b) => (v.points - v.encaisses) - (b.points - b.encaisses));
    assert.ok(Math.abs(marge) <= 6, `${k} : effet sur la marge trop fort (${marge.toFixed(2)})`);
  }
  console.log(`${n} matchs par consigne, même graine, consigne posée à la ${MINUTE}e (club ${USER}, après la ${MINUTE}e) :\n` + lignes.join('\n'));
  console.log(`base : ${(base.reduce((a, x) => a + x.d.coups, 0) / n).toFixed(2)} coups de pied, ${(base.reduce((a, x) => a + x.d.actions, 0) / n).toFixed(1)} actions, touches ${(100 * taux('base', 'touchesG', 'touches')).toFixed(0)} %`);
  const plan = ecart('plan=occupation', 'coups');
  // Jeu au pied : « Occuper » tape nettement plus, sans atteindre le passage au plan « occupation » ; « Garder » moins.
  assert.ok(ecart('piedJeu=plus', 'coups') >= .5, 'Occuper : plus de coups de pied ' + ecart('piedJeu=plus', 'coups').toFixed(2));
  assert.ok(ecart('piedJeu=plus', 'coups') < plan, 'Occuper reste sous le plan occupation');
  assert.ok(ecart('piedJeu=moins', 'coups') <= -.4, 'Garder : moins de coups de pied ' + ecart('piedJeu=moins', 'coups').toFixed(2));
  // Relance (depuis notre camp) : dégager tape plus, relancer moins.
  assert.ok(ecart('relance=degager', 'coups') >= .25 && ecart('relance=relancer', 'coups') <= -.25, 'relance suivie');
  // Fin de match : jouer la montre mange le temps (moins d'actions, moins de points encaissés), tout tenter accélère.
  assert.ok(ecart('finDeMatch=montre', 'actions') <= -.8, 'montre : moins d’actions ' + ecart('finDeMatch=montre', 'actions').toFixed(2));
  // Points encaissés en jouant la montre : même exigence, sur 960 matchs, dans match-consigne-montre.cjs (accord de Léo, 31/12/2026).
  assert.ok(ecart('finDeMatch=tout', 'actions') >= .4, 'tout tenter : plus d’actions ' + ecart('finDeMatch=tout', 'actions').toFixed(2));
  // Touche : le lancer sûr est plus souvent gagné que sans consigne, et que le lancer au fond (−0,06 par lancer ; sur
  // 24 matchs, ~80 touches, l'écart risquée/base seul reste dans le bruit, celui entre sûre et risquée non).
  assert.ok(taux('touche=sure', 'touchesG', 'touches') > taux('base', 'touchesG', 'touches'), 'touche sûre');
  assert.ok(taux('touche=risquee', 'touchesG', 'touches') < taux('touche=sure', 'touchesG', 'touches'), 'touche risquée');
  // Ballon porté : « Souvent » envoie des pénalités en touche plutôt qu'aux poteaux, « Jamais » l'inverse.
  // Comparées l'une à l'autre : sur 24 matchs, la base partagée par toutes les variantes porte son propre bruit.
  assert.ok(ecart('maul=souvent', 'tirs') < ecart('maul=jamais', 'tirs'), 'ballon porté : choix de la pénalité');
  assert.ok(ecart('maul=souvent', 'porte') > ecart('maul=jamais', 'porte'), 'ballon porté : essais sur ballon porté');
  // Mêlée : pousser fait siffler plus de pénalités de mêlée, sortir vite moins.
  assert.ok(ecart('melee=pousser', 'penMelee') > 0 && ecart('melee=vite', 'penMelee') < 0, 'mêlée suivie');
  // Discipline et rucks (déjà mesurés dans tests/match-pilotage.cjs) : le sens reste le bon en cours de match.
  assert.ok(ecart('discipline=stricte', 'penalites') < 0 && ecart('discipline=limite', 'penalites') > 0, 'discipline suivie');
  assert.ok(ecart('rucks=prudente', 'penalites') < 0 && ecart('rucks=agressive', 'penalites') > 0, 'rucks suivis');
});
