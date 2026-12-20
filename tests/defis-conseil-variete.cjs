'use strict';
// Défis du conseil : un seul défi actif, genres variés (jamais deux fois le même d'affilée, plafonds par saison), pause
// plus longue après un défi manqué, lettre du président en vraie phrase, tuiles chiffrées propres à chaque genre
// (valeurs formatées), le tout sur de vrais défis produits par le moteur pour les six genres.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const H = require('./helpers/defis-conseil-vrais.cjs');

test('Six genres : un seul défi actif, tuiles et lettre propres à chacun (vrais défis du moteur)', { timeout: 1500000 }, () => {
  for (const genre of H.GENRES) {
    const r = H.defiDuGenre(genre);
    try {
      assert.deepEqual(r.obtenu, [genre], genre + ' : un seul défi, du genre attendu');
      const t = r.vue.tuiles;
      assert.equal(t.length, 3, genre + ' : trois tuiles');
      assert.deepEqual(t.map(x => x.l).slice(0, 2), ['OBJECTIF', 'ACTUEL']);
      assert.ok(t.every(x => typeof x.v === 'string' && x.v.length > 0), genre + ' : valeurs non vides');
      assert.ok(['MATCHS', 'SEMAINES'].includes(t[2].l));
      assert.ok(t.every(x => !/\d{4,}/.test(x.v)), genre + ' : aucun grand nombre collé ' + JSON.stringify(t));
      assert.ok(!/NaN|undefined/.test(JSON.stringify(t)));
      if (genre === 'tresorerie') assert.match(t[0].v, /^\d{1,3}( \d{3})+ €$/), assert.match(t[1].v, /^\d{1,3}( \d{3})+ €$/);
      if (genre === 'classement') assert.match(t[0].v, /^(1er|\d+e) ou mieux$/), assert.notEqual(t[2].l, 'MATCHS', 'pas de tuile MATCHS 0 pour le classement');
      if (genre === 'infirmerie') assert.match(t[0].v, /^\d+ au plus$/);
      if (genre === 'derby') assert.deepEqual([t[0].v, t[1].v, t[2].v], ['Victoire', 'À jouer', '1']);
      if (genre === 'redressement') assert.equal(t[2].l, 'MATCHS');
      if (genre !== 'redressement' && genre !== 'derby') assert.equal(t[2].l, 'SEMAINES');
      // Lettre de proposition : une phrase, sans « : » ni minuscule forcée au milieu d'un titre.
      const courrier = H.json(r.jeu, "[...(S.clubMail?.mails||[]).filter(m=>m.type==='defi_conseil').map(m=>m.vars),...(S.defisConseil?.attente||[]).filter(c=>c.type==='defi_conseil').map(c=>c.vars)]");
      assert.equal(courrier.length, 1, genre + ' : une lettre de proposition');
      assert.match(courrier[0].texte, /^Coach, pour les [4-6] semaines à venir, le conseil [^:]+\.$/, genre + ' : ' + courrier[0].texte);
      assert.equal(H.vm(r.jeu, "nativeSystems.domain('defisConseil').validate(S)"), true);
    } finally { r.jeu.fermer(); }
  }
});

test('Un seul défi à la fois : infirmerie pleine ET jeunes ET classement possibles, un seul est proposé', { timeout: 900000 }, () => {
  const jeu = H.carriere();
  try {
    H.terrain(jeu);
    H.blesser(jeu, 6);
    H.vm(jeu, 'S.clubs[S.club].players.filter(p=>!(p.injury>0)).slice(0,3).forEach(p=>{p.age=20;})');
    H.observe(jeu);
    assert.equal(H.etat(jeu).actifs.length, 1);
    assert.equal(H.vue(jeu).actif.length, 1);
  } finally { jeu.fermer(); }
});

test('Variété : jamais deux fois le même genre de suite, pause de 3 semaines après un défi manqué', { timeout: 900000 }, () => {
  const jeu = H.carriere();
  try {
    const { w } = H.terrain(jeu);
    H.observe(jeu);
    const premier = H.etat(jeu).actifs[0];
    assert.equal(premier.genre, 'classement');
    // Échéance atteinte avec un classement raté : manqué.
    H.vm(jeu, 'S.clubs.forEach(c=>{})');
    H.semaine(jeu, premier.echeance);
    H.vm(jeu, `(()=>{const d=S.defisConseil.actifs[0];d.cible=0;})()`);
    H.observe(jeu);
    const c = H.etat(jeu).clos.at(-1);
    assert.equal(c.etat, 'manque');
    // Pause de 3 semaines après un manqué (1 seulement après un tenu).
    for (const k of [1, 2, 3]) { H.semaine(jeu, c.fin + k); H.observe(jeu); assert.equal(H.etat(jeu).actifs.length, 0, 'pause semaine +' + k); }
    // Même si le classement s'y prêterait encore : pas deux « classement » à la suite.
    H.semaine(jeu, c.fin + 4); H.observe(jeu);
    assert.ok(H.etat(jeu).actifs.every(d => d.genre !== 'classement'), 'pas deux classements de suite : ' + H.etat(jeu).actifs.map(d => d.genre));
    assert.ok(w > 0);
  } finally { jeu.fermer(); }
});
