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
        for (const p of tous) { const av = suivi.get(p.id), ok = V.CHOISI.test(p.appearanceId || ''); if (av && av.a !== p.appearanceId) { change++; console.log('CHANGE', quand, JSON.stringify(av), JSON.stringify({ a: p.appearanceId, n: p.name, age: p.age, r: p.rating, pos: p.pos, acad: p.academy, club: S.clubs.find(c => c.players.includes(p))?.id })); } if (ok) suivi.set(p.id, { a: p.appearanceId, n: p.name, age: p.age, r: p.rating, pos: p.pos }); }
        const mauvais = tous.filter(p => p.age < 20 && (!V.CHOISI.test(p.appearanceId || '') || AGES[portraits.hash(p.appearanceId) % 160] === 'A'));
        console.log(quand, 'moins de 20 ans', tous.filter(p => p.age < 20).length, 'sans visage jeune', mauvais.length, mauvais.slice(0, 3).map(p => p.id + ' ' + p.age), 'visages changés', change, 'suivis', suivi.size);
        if (mauvais.length) process.exitCode = 1;
      } else assert.ok(tous.every(p => !V.CHOISI.test(p.appearanceId || '')));
      textes.push(require('node:crypto').createHash('sha256').update(JSON.stringify(S, (k, v) => ['appearanceId', 'appearanceBankVersion', 'visagesJeunes'].includes(k) ? undefined : Array.isArray(v) ? v.map(x => typeof x === 'string' && /:(j|look|u|c)\d+$|^v[0-9a-z]{4,8}$/.test(x) ? null : x) : v)).digest('hex')); console.log('EMPREINTE', visagesJeunes, quand, textes.at(-1).slice(0, 20));
    };
    releve('création'); m = jouerSaison(jeu, m); releve('fin de saison');
    m = jeu.regler(jeu.call('next_season', { confirmed: true })); releve('saison 2');
    for (let i = 0; i < 4; i++) m = m.next ? M.jouerLeMatch(jeu, m) : jeu.regler(jeu.call('finish_round'));
    releve('saison 2, quatre semaines');
  } catch (e) { if (textes.length < 2) throw e; console.log('arrêt après', textes.length, e.message); assert.ok(textes.length >= 3, e.message); } finally { jeu.fermer(); }
  return textes;
};
console.log('EMPREINTES', JSON.stringify(un(__filename.includes('avec'))));
