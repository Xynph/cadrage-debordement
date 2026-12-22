'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { gunzipSync } = require('node:zlib');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Le Bilan projette la note de reprise avec la préparation au pied du club', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    const fichier = path.join(__dirname, 'fixtures', 'monde-fin-saison-e1a6d6e49.json.gz');
    const importe = jeu.call('import', { text: gunzipSync(fs.readFileSync(fichier)).toString('utf8') });
    assert.equal(importe.meta.phase, 'ended');
    // Courbe d'âge d'avant la piste D (22/12/2026) : ce test porte sur le Bilan et la reprise, pas sur la courbe.
    jeu.bridge.vm.run('globalThis.nativeAncienCourbeAge = true;');
    const vm = jeu.bridge.vm;
    assert.equal(vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const joueurId = 'world:champ:878faa2dc3aa9b206da8';
    const joueur = `S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(joueurId)})`;
    vm.run(`(() => {
      const p = ${joueur};
      if (!p?.attributesV2 || p.worldRatingsVersion !== 1) throw Error('Profil détaillé attendu');
      Object.assign(p, { age: 36, rating: 64, skillBase: 64, injury: 0, contractEnd: S.season + 2 });
      // Niveau déjà acquis, un demi-point de qualités encore en réserve à la clôture.
      Object.assign(p.dev, { potential: 70, seasonStart: 63, xp: 0, minutes: 80, appearances: 1,
        retireAge: 39, etale: { s: S.season, t: 1, n: .5 } });
      S.matchNotes = { version: 2, saison: S.season, joueurs: {}, detail: {}, passees: {}, confiance: {},
        semaine: null, recompenses: [], dernier: null, reg: {}, regJ: {}, equipes: {}, saisons: [] };
      S.matchNotes.joueurs[p.id] = { s: [1, 70, 80, ...Array(11).fill(0)], f: [] };
      const date = CDWorldCareer.calendarToday(S);
      const lendemain = new Date(Date.parse(date) + 86400000).toISOString().slice(0, 10);
      S.calendarPlanning = { version: 1, season: S.season, fixtures: {}, through: lendemain,
        history: [{ id: 'club:' + date + ':kicking', date, kind: 'kicking', label: 'Jeu au pied' }] };
      nativeSeasonRecap.reset();
    })()`);
    const programme = jeu.bridge.programme();
    assert.deepEqual(programme.seances, [{ kind: 'kicking', label: 'Jeu au pied' }]);
    const avant = vm.run('JSON.stringify(S)');
    const graine = vm.seed();
    const bilan = jeu.call('snapshot').seasonRecap.players.list.find(p => p.id === joueurId);
    assert.ok(bilan, 'le joueur figure dans le Bilan');
    // Même écart avant correction lorsque le programme des commandes a déjà été posé.
    vm.ctx.nativeProgrammeEffets = programme;
    vm.run('nativeSeasonRecap.reset()');
    const bilanAvecProgramme = jeu.call('snapshot').seasonRecap.players.list.find(p => p.id === joueurId);
    assert.ok(bilanAvecProgramme, 'le joueur figure dans le Bilan avec le programme en vigueur');
    assert.ok(vm.run('JSON.stringify(S)') === avant, 'le Bilan laisse la carrière intacte');
    assert.equal(vm.seed(), graine, 'le Bilan laisse la graine intacte');

    const reprise = jeu.call('next_season', { confirmed: true });
    assert.equal(reprise.meta.season, 2);
    assert.equal(vm.run(`${joueur}.rating`), 64, 'note à la reprise');
    assert.deepEqual([bilan.rating, bilanAvecProgramme.rating], [64, 64], 'notes projetées dans le Bilan');
  } finally {
    jeu.fermer();
  }
});
