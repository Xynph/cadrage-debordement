'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { gunzipSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { basculeReglesDeLaBase } = require('./helpers/mouvements-juillet.cjs');

test('La prolongation à la reprise prend en compte le niveau de fin de saison', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  const { vm } = jeu.bridge;
  try {
    const fichier = path.join(__dirname, 'fixtures', 'monde-fin-saison-e1a6d6e49.json.gz');
    const importe = jeu.call('import', { text: gunzipSync(readFileSync(fichier)).toString('utf8') });
    assert.equal(importe.meta.phase, 'ended');
    assert.equal(vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const finDeSaison = JSON.parse(vm.run(`JSON.stringify((() => {
      const effectif = club().players;
      const donneur = S.clubs.find(c => c.id !== S.club && c.players.some(p => p.id.startsWith('depth-') && !p.attributesV2));
      const [p] = donneur.players.splice(donneur.players.findIndex(p => p.id.startsWith('depth-') && !p.attributesV2), 1);
      effectif.push(p);
      Object.assign(p, { age: 34, rating: 96, skillBase: 96, salary: 2000, contractEnd: S.season + 1 });
      p.skills = Object.fromEntries(Object.keys(p.skills).map(cle => [cle, 96]));
      Object.assign(p.dev, { seasonStart: 95, potential: 96, xp: 0, minutes: 160, appearances: 2, careerMinutes: 160, retireAge: 39 });
      return { id: p.id, niveau: p.rating, saison: S.season };
    })())`));

    // Fin de saison figée (e1a6d6e49) : la bascule garde les règles de sa base (piste C2 : les signatures des clubs gérés
    // changent le marché et donc le barème de renouvellement).
    const reprise = basculeReglesDeLaBase(jeu, () => jeu.call('next_season', { confirmed: true }));
    assert.equal(reprise.meta.season, finDeSaison.saison + 1);
    const salaires = JSON.parse(vm.run(`JSON.stringify((() => {
      const p = player(${JSON.stringify(finDeSaison.id)});
      const history = p.dev.history.at(-1);
      // Sur la base, la note de fin de saison était relevée avant de vieillir le joueur.
      const base = { ...p, dev: { ...p.dev, history: [...p.dev.history.slice(0, -1), { ...history, end: ${finDeSaison.niveau} }] } };
      function offre(joueur) {
        const demande = salaryDemandBreakdown(joueur, 'renew');
        return { progression: demande.factors.find(f => f.key === 'progression').rate,
          demande: askingWage(joueur, 'renew'), seuils: [2, 3].map(duree => reservationWage(joueur, 'renew', duree)) };
      }
      return { avantPremierMatch: club().played === 0 && p.dev.appearances === 0 && p.dev.minutes === 0,
        negociable: contractBase() + 1 > p.contractEnd && careerContractYears(p) >= 3,
        age: p.age, niveau: p.rating, echantillon: [history.season, history.minutes, history.appearances],
        actuelle: offre(p), base: offre(base) };
    })())`));
    assert.equal(salaires.avantPremierMatch, true);
    assert.equal(salaires.negociable, true);
    assert.equal(salaires.age, 35);
    assert.equal(salaires.niveau, 95);
    assert.deepEqual(salaires.echantillon, [finDeSaison.saison, 160, 2]);
    assert.equal(salaires.base.progression, 0.01);
    assert.deepEqual(salaires.base.seuils, [7100, 8000]);
    assert.deepEqual(salaires.actuelle, salaires.base);
  } finally {
    jeu.fermer();
  }
});
