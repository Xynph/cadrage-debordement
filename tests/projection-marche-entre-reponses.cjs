'use strict';
// Marché des libres du modèle rendu à l'interface : les lignes sont reprises d'une réponse à l'autre tant que leurs entrées
// ne changent pas (nativeMarche, worker.cjs ; memoText, state-versions.cjs). Le saison 2 compte ~970 libres au lieu de ~80 :
// recalculer chaque ligne à chaque commande coûtait ~0,4 s par réponse. Le contrôle est double :
//  - borne : trois lectures de suite ne calculent les lignes qu'une fois ; chaque entrée qui change (section de S lue, valeur
//    locale du modèle comme la trésorerie) les fait recalculer ;
//  - identité : mêmes lignes, à chaque réponse, avec et sans la mémoire (option memoMarche:false) sur le même parcours.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const ouvrirMonde = extra => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 7, ...extra });
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  return jeu;
};
const calculs = jeu => Number(jeu.bridge.vm.run("nativeStateVersions.computed()['marche-libres']||0"));

test('marché : lignes reprises sans changement, recalculées dès qu’une entrée change', { timeout: 300000 }, () => {
  const jeu = ouvrirMonde();
  try {
    const run = src => jeu.bridge.vm.run(src);
    const a = jeu.regler(jeu.call('snapshot'));
    assert.ok(a.market.length > 50, 'le marché a des lignes : ' + a.market.length);
    const base = calculs(jeu);
    assert.equal(base, 1, 'première lecture : un calcul des lignes');
    const b = jeu.regler(jeu.call('snapshot')), c = jeu.regler(jeu.call('snapshot'));
    assert.equal(calculs(jeu), base, 'lectures répétées : lignes reprises, aucun nouveau calcul');
    assert.deepEqual(b.market, a.market);
    assert.deepEqual(c.market, a.market);
    // Section de S lue par les lignes (économie : joueurs libres) : changée, les lignes sont recalculées et suivent.
    const avant = a.market[0].fee;
    run('S.economy.freeAgents[0].price+=100000');
    const d = jeu.regler(jeu.call('snapshot'));
    assert.equal(calculs(jeu), base + 1, 'une section lue a changé : les lignes sont recalculées');
    assert.notEqual(d.market.find(x => x.id === a.market[0].id).fee, avant, 'la ligne suit le changement du joueur');
    // Valeur locale du modèle, lue hors du relevé (trésorerie du club) : fait partie de la clé.
    const apres = calculs(jeu);
    run('S.clubs[S.club].cash+=1');
    jeu.regler(jeu.call('snapshot'));
    assert.equal(calculs(jeu), apres + 1, 'la trésorerie a changé : les lignes sont recalculées');
  } finally { jeu.fermer(); }
});

test('marché : mêmes lignes, à chaque réponse, avec et sans la mémoire des lignes', { timeout: 900000 }, () => {
  const avec = ouvrirMonde(), sans = ouvrirMonde({ memoMarche: false });
  try {
    // Même parcours des deux côtés : lecture, séance, puis six journées jouées (match délégué compris).
    const comparer = (x, y, moment) => {
      assert.ok(x.market.length > 0, 'marché non vide : ' + moment);
      assert.equal(JSON.stringify(x.market), JSON.stringify(y.market), 'lignes du marché : ' + moment);
    };
    let x = avec.regler(avec.call('snapshot')), y = sans.regler(sans.call('snapshot'));
    comparer(x, y, 'départ');
    x = avec.regler(avec.call('train')); y = sans.regler(sans.call('train'));
    comparer(x, y, 'après la séance');
    for (let tour = 1; tour <= 6; tour++) {
      x = x.next ? jouerLeMatch(avec, x) : avec.regler(avec.call('finish_round'));
      y = y.next ? jouerLeMatch(sans, y) : sans.regler(sans.call('finish_round'));
      comparer(x, y, 'après la journée ' + tour);
    }
    const n = calculs(avec);
    assert.ok(n > 0 && n <= 40, 'des calculs, mais bien moins que de réponses : ' + n);
  } finally { avec.fermer(); sans.fermer(); }
});
