'use strict';
const assert = require('node:assert/strict'), M = require('./helpers/carriere-monde.cjs'), { ouvrir } = M, { jouerSaison } = require('./helpers/carriere-reprise.cjs');
const V = require('../native/engine/visages-jeunes.cjs'), { AGES } = require('../native/engine/portrait-looks.cjs'), portraits = require('../native/engine/portraits.cjs');
// Vraie partie (règles du joueur), une saison entière puis la suivante : avec et sans la règle.
const un = visagesJeunes => {
  const jeu = ouvrir({ testVm: true, rapide: true, hebdomadaire: true, partieJoueur: true, visagesJeunes, seed: 7 }), textes = [];
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const suivi = new Map(); let change = 0;
    const releve = quand => {
      const S = jeu.bridge.vm.run('S'), tous = [...S.clubs.flatMap(c => c.players), ...S.development.academy, ...(S.academyIntake?.players || []), ...S.aiRoster.academies.flatMap(a => a.players), ...S.economy.freeAgents, ...S.market];
      if (visagesJeunes) {
        for (const p of tous) { if (V.CHOISI.test(p.appearanceId || '')) { if (suivi.has(p.id) && suivi.get(p.id) !== p.appearanceId) change++; suivi.set(p.id, p.appearanceId); } else if (suivi.has(p.id)) change++; }
        const mauvais = tous.filter(p => p.age < 20 && (!V.CHOISI.test(p.appearanceId || '') || AGES[portraits.hash(p.appearanceId) % 160] === 'A'));
        console.log(quand, 'moins de 20 ans', tous.filter(p => p.age < 20).length, 'sans visage jeune', mauvais.length, mauvais.slice(0, 3).map(p => p.id + ' ' + p.age), 'visages changés', change, 'suivis', suivi.size);
        assert.equal(mauvais.length, 0); assert.equal(change, 0);
      } else assert.ok(tous.every(p => !V.CHOISI.test(p.appearanceId || '')));
      textes.push(require('node:crypto').createHash('sha256').update(JSON.stringify(S, (k, v) => ['appearanceId', 'appearanceBankVersion', 'visagesJeunes'].includes(k) ? undefined : v)).digest('hex'));
    };
    releve('création'); m = jouerSaison(jeu, m); releve('fin de saison');
    m = jeu.regler(jeu.call('next_season', { confirmed: true })); releve('saison 2');
    for (let i = 0; i < 4; i++) m = m.next ? M.jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round'));
    releve('saison 2, quatre semaines');
  } catch (e) { if (textes.length < 2) throw e; console.log('arrêt après', textes.length, e.message); assert.ok(textes.length >= 3, e.message); } finally { jeu.fermer(); }
  return textes;
};
const a = un(true), b = un(false);
console.log(a.map((x, i) => x === b[i])); assert.deepEqual(a, b);
