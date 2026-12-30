'use strict';
// Récit d'après-match (native/engine/match-recit.cjs) : une phrase-titre par scénario, priorité claire quand plusieurs
// s'appliquent, un souvenir seulement quand il existe, tournures qui défilent sans se répéter. Fonctions pures, sans carrière.
// Les mêmes phrases sont contrôlées sur de vrais matchs par tests/recit-apres-match-monde.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/match-recit.cjs');
const { variete } = require('./helpers/recit-verite.cjs');

// Cas qui reviennent plusieurs fois par saison (relevé sur de vraies saisons).
const FREQUENTS = ['victoire/retournement', 'victoire/exploit', 'victoire/large', 'victoire/bout', 'defaite/retournement', 'defaite/large', 'defaite/bonusArrache', 'defaite/bonusPerdu', 'defaite/favori'];
// Fil : [minute, nous, eux, essais nous, essais eux] ; camp 0 par défaut.
const fil = (pas, camp = 0) => pas.map(([minute, n, e, tn = 0, te = 0]) => ({ minute, periode: minute > 40 ? 2 : 1, score: camp ? [e, n] : [n, e], essais: camp ? [te, tn] : [tn, te] }));
// Barème du Top français : trois essais d'écart ; défaite de 5 points ou moins.
const acquis = camp => (s, t, type) => type === 'offensif' ? t[camp] - t[1 - camp] >= 3 && s[camp] > s[1 - camp] : s[1 - camp] - s[camp] <= 5;
const avant = (x = {}) => ({ officiel: true, club: 29, derby: false, neutre: false, ecarts: [], rangs: null, precedents: { victoire: 0, nul: 0, defaite: 0 }, matchs: 0, ...x });
const dire = (pas, x = {}) => {
  const camp = x.camp ?? 0, f = fil(pas, camp);
  return R.titre({ rencontre: 'r', camp, score: f.at(-1).score, fil: f, gagnant: null, force: null, acquis: x.bonus === false ? null : acquis(camp), ...x, avant: avant(x.avant) });
};
const cle = (...a) => dire(...a)?.cle;

test('Victoires : chaque scénario a son cas', () => {
  assert.equal(cle([[10, 0, 7], [50, 3, 7], [78, 10, 7]]), 'retournement');
  assert.match(dire([[10, 0, 7], [50, 3, 7], [82, 10, 7]]).texte + dire([[10, 0, 7], [82, 10, 7]], { avant: { precedents: { victoire: 1 } } }).texte, /sirène|eux/);
  assert.equal(cle([[10, 0, 7], [30, 0, 14], [45, 7, 14], [55, 14, 14], [60, 21, 14]]), 'remontee');
  assert.equal(cle([[10, 7, 0], [60, 17, 0]], { force: 'outsider' }), 'exploit');
  assert.equal(cle([[10, 7, 0], [60, 17, 0]], { avant: { derby: true } }), 'derby');
  assert.equal(cle([[10, 3, 0], [20, 3, 3], [77, 6, 3]]), 'arrache');
  assert.equal(cle([[10, 7, 0, 1], [30, 14, 0, 2], [76, 21, 0, 3]]), 'bonusArrache');
  assert.equal(cle([[10, 7, 0, 1], [30, 14, 0, 2], [40, 21, 0, 3], [76, 21, 7, 3, 1]]), 'bonusPerdu');
  assert.equal(cle([[10, 0, 3], [30, 28, 3, 4]]), 'large');
  assert.equal(cle([[10, 0, 3], [30, 7, 3]], { avant: { ecarts: [-3, -10, 0] } }), 'premiere');
  assert.equal(cle([[10, 0, 3], [30, 7, 3]], { avant: { ecarts: [3, -3, -10, -1] } }), 'finSerie');
  assert.equal(cle([[10, 0, 3], [30, 7, 3]], { avant: { ecarts: [3, 5] } }), 'parfait');
  assert.equal(cle([[10, 0, 3], [30, 7, 3]], { avant: { ecarts: [-4, 3, 5] } }), 'serie');
  assert.equal(cle([[10, 3, 0], [30, 10, 0], [50, 10, 7]]), 'bout');
  assert.equal(cle([[10, 0, 3], [30, 7, 3]]), 'court');
  assert.equal(cle([[10, 0, 3], [30, 17, 3]]), 'net');
});

test('Défaites et nuls', () => {
  assert.equal(cle([[10, 7, 0], [78, 7, 10]]), 'retournement');
  assert.equal(cle([[10, 0, 7], [50, 0, 35]]), 'large');
  assert.equal(cle([[10, 7, 0], [30, 14, 0], [45, 14, 7], [50, 14, 14], [60, 14, 17]]), 'remontee');
  assert.equal(cle([[10, 0, 7]], { avant: { derby: true } }), 'derby');
  assert.equal(cle([[10, 3, 3], [77, 3, 10]]), 'arrache');
  assert.equal(cle([[10, 0, 10], [76, 7, 10]]), 'bonusArrache');
  assert.equal(cle([[10, 0, 3], [76, 0, 10]]), 'bonusPerdu');
  assert.equal(cle([[10, 0, 10]], { avant: { ecarts: [3, 3, 3] } }), 'finSerie');
  assert.equal(cle([[10, 0, 10]], { force: 'favori' }), 'favori');
  assert.equal(cle([[10, 0, 10]], { avant: { ecarts: [5, -3, -3] } }), 'serie');
  assert.equal(cle([[10, 0, 3]]), 'court');
  assert.equal(cle([[10, 0, 10]]), 'net');
  assert.equal(cle([[10, 0, 3], [77, 3, 3]]), 'nulArrache');
  assert.equal(cle([[10, 3, 0], [77, 3, 3]]), 'nulPerdu');
  assert.equal(cle([[10, 3, 0], [50, 3, 3]], { avant: { derby: true } }), 'derby');
  assert.equal(cle([[10, 3, 0], [50, 3, 3]], { force: 'outsider' }), 'exploit');
  assert.equal(R.titre({ camp: 0, score: [0, 0], fil: [], avant: null }).cle, 'nul');
});

test('Priorités, départage, prolongation, aller-retour et fil incomplet', () => {
  const tout = { force: 'outsider', avant: { derby: true, ecarts: [-3, -3, -3] } };
  assert.equal(cle([[10, 0, 7], [78, 10, 7]], tout), 'retournement', 'le renversement passe devant l’exploit et le derby');
  assert.equal(cle([[10, 10, 7]], tout), 'exploit', 'l’exploit passe devant le derby');
  assert.equal(cle([[10, 0, 40]], { avant: { derby: true } }), 'large', 'la déroute passe devant le derby');
  assert.equal(cle([[10, 7, 7]], { gagnant: 0 }), 'departage');
  assert.equal(dire([[10, 7, 7]], { gagnant: 1 }).issue, 'defaite');
  assert.equal(cle([[10, 7, 7], [95, 10, 7]], { prolongation: true }), 'prolongation');
  assert.equal(dire([[10, 7, 3]], { gagnant: 1 }), null, 'aller-retour : le vainqueur n’est pas celui du score, rien n’est dit');
  assert.equal(R.titre({ camp: 0, score: [20, 3], fil: fil([[10, 7, 3]]), avant: avant() }), null, 'fil incomplet : rien n’est dit');
  assert.equal(R.titre({ camp: -1, score: [1, 0] }), null);
  // Le classement contredit le rapport de force : ni exploit ni faux pas.
  assert.notEqual(cle([[10, 0, 3], [30, 17, 3]], { force: 'outsider', avant: { rangs: [2, 9] } }), 'exploit');
  // Camp extérieur : mêmes cas.
  assert.equal(cle([[10, 0, 7], [78, 10, 7]], { camp: 1 }), 'retournement');
});

test('Tournures : dites seulement si leur fait est vrai, aucun gabarit visible', () => {
  const x = { m: 5, score: [20, 15], essais: [2, 2], pause: 1, h60: [10, 10], bascules: 0, lieu: null };
  for (const [issue, cases] of Object.entries(R.TEXTES)) for (const [cle, liste] of Object.entries(cases)) {
    assert.ok(liste.length >= (['court', 'net'].includes(cle) ? 12 : FREQUENTS.includes(issue + '/' + cle) ? 9 : 4), issue + '/' + cle + ' : ' + liste.length + ' tournures');
    const vues = new Set();
    for (const place of liste) for (const y of typeof place === 'string' ? [place] : place) {
      const t = typeof y === 'string' ? y : y[1];
      if (typeof y !== 'string') assert.equal(typeof R.CONDITIONS[y[0]], 'function', y[0]);
      assert.ok(!vues.has(t), 'deux fois : ' + t); vues.add(t);
      assert.ok(t.length <= 62, 'trop long pour le bandeau : ' + t);
      assert.doesNotMatch(t.replace(/\{[aneEtm]\}/g, ''), /[{}]/);
    }
    for (const place of liste) if (typeof place !== 'string') assert.equal(typeof place.at(-1), 'string', cle + ' : place sans repli');
    for (let r = 0; r < liste.length; r++) assert.ok(R.tournure(liste, r, 'g', x));
  }
});

test('Variété : trente victoires ordinaires de suite dans une saison, aucune tournure deux fois avant la fin du défilé', () => {
  const ecarts = [], textes = [];
  for (let i = 0; i < 24; i++) {
    const t = dire([[10, 0, 3], [30, 7, 3]], { avant: { ecarts: [...ecarts, ...(ecarts.length ? [-9] : [])] } });
    assert.equal(t.cle, 'court'); textes.push(t.texte); ecarts.push(4);
  }
  const v = variete(textes);
  assert.equal(v.differents, 12); assert.equal(v.max, 2); assert.equal(v.ecartMin, 12);
  // Même carrière rechargée : même texte.
  assert.deepEqual(dire([[10, 0, 3], [30, 7, 3]]), dire([[10, 0, 3], [30, 7, 3]]));
});

test('Souvenir : le plus rare d’abord, rien quand il n’y a rien', () => {
  const j = (id, x = {}) => ({ id, nom: 'N. ' + id, age: 19, matchs: 3, minutes: 22, titulaire: false, debuts: false, sansEssai: false, ...x });
  const dit = (joueurs, x = {}, score = [20, 10], notes = {}, historiques) => R.souvenir(avant({ complete: true, meilleurEcart: 30, lances: 0, marqueurs: 0, joueurs, records: null, ...x }), { score, joueurs: notes, historiques });
  assert.equal(dit([j('a')]), null);
  assert.equal(R.souvenir({ officiel: false }, { score: [1, 0] }), null);
  assert.equal(dit([j('a', { debuts: true, matchs: 0 })]).cle, 'debuts');
  assert.equal(dit([j('a', { debuts: true, matchs: 0, age: 27 })]), null, 'des débuts ne se fêtent que pour un jeune');
  const e = dit([j('a', { sansEssai: true }), j('b', { matchs: 99 })], {}, [20, 10], { a: { essais: 1 } });
  assert.deepEqual([e.cle, e.joueur], ['premierEssai', 'a']);
  const c = dit([j('b', { matchs: 99, age: 30 })]);
  assert.deepEqual([c.cle, c.joueur], ['cap', 'b']); assert.match(c.texte, /100/);
  assert.equal(dit([j('b', { matchs: 99, age: 30 })], { complete: false }), null, 'mémoire incomplète : aucun cap inventé');
  assert.equal(dit([], { matchs: 20 }, [41, 10]).cle, 'plusLarge');
  assert.equal(dit([], { matchs: 3 }, [41, 10]), null, 'trop tôt dans la carrière');
  // Records connus d'avant la carrière.
  const releve = { type: 'club', club: 29, saison: 1, termine: false, effectif: [['a', 'N. a']], totaux: [['a', 'N. a', 9, 9, 45, 1, 1]], saisons: [] };
  const rec = n => ({ clubs: { 29: { records: { essais: { id: null, nom: 'Ancien', valeur: n, annees: '1990-2000' } } } }, selections: {} });
  const bat = dit([j('a')], { records: releve }, [20, 10], { a: { essais: 2 } }, rec(10));
  assert.equal(bat.cle, 'record'); assert.match(bat.texte, /11 essais/);
  const pres = dit([j('a')], { records: releve }, [20, 10], { a: { essais: 1 } }, rec(12));
  assert.equal(pres.cle, 'recordProche'); assert.match(pres.texte, /2 essais/);
  assert.equal(dit([j('a')], { records: releve }, [20, 10], {}, rec(12)), null, 'sans essai ce jour, le record n’est pas annoncé');
});
