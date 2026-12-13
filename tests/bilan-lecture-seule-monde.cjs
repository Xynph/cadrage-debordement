'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const empreinte = state => createHash('sha256').update(state).digest('hex');

test('Le premier Bilan laisse la carrière intacte et le potentiel monte à la reprise', () => {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
  try {
    creer(jeu, 103);
    const vm = jeu.bridge.vm;
    const id = vm.run(`(() => {
      const jeunes = S.clubs[S.club].players.filter(p => p.worldRatingsVersion === 1 && p.attributesV2);
      const joueur = jeunes.find(p => {
        const cle = (S.careerVariation?.seed ?? 'legacy') + ':' + p.id + ':' + S.season + ':potential';
        let h = 2166136261;
        for (const c of cle) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
        return ((h ^ (h >>> 16)) >>> 0) % 1000 < 240;
      });
      if (!joueur) throw Error('Aucun jeune éligible à une percée dans cette carrière');
      Object.assign(joueur, { age: 20, rating: 72, contractEnd: S.season + 2,
        hiddenTraitsV2: { professionalism: 100, ambition: 100, adaptability: 100 } });
      Object.assign(joueur.dev, { potential: 75, seasonStart: 70, minutes: 640,
        appearances: 8, etale: { s: S.season, t: 0 } });
      S.potentialEvolution = { version: 1, records: [[
        [joueur.id, S.season, 70, 75, 12, 12, -1, 8, 640, 256, 640, 0, 0, 0, 0, 'stable', 0],
      ]] };
      S.phase = 'ended';
      return joueur.id;
    })()`);
    const joueur = `S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(id)})`;
    const courriers = `S.manager.inbox.filter(m => m.title === 'Évolution du potentiel' && m.body.startsWith(${joueur}.name + ' :')).length`;
    const avant = vm.etat();
    assert.ok(vm.run('nativeModel().seasonRecap'), 'le premier Bilan a bien été calculé');
    const apres = vm.etat();

    const reprendre = () => {
      assert.equal(vm.run('advanceSeason(); S.season'), 2);
      return { potentiel: vm.run(`${joueur}.dev.potential`), courriers: vm.run(courriers),
        etat: empreinte(vm.etat().state), graine: vm.seed() };
    };
    const avecBilan = reprendre();
    vm.reprendre(avant);
    const sansBilan = reprendre();

    assert.deepEqual({
      etatIntact: apres.state === avant.state,
      graineIntacte: apres.seed === avant.seed,
      sauvegardeIntacte: JSON.stringify(apres.store) === JSON.stringify(avant.store),
      potentielAvecBilan: avecBilan.potentiel,
      potentielSansBilan: sansBilan.potentiel,
      courriersAvecBilan: avecBilan.courriers,
      courriersSansBilan: sansBilan.courriers,
      reprisesIdentiques: avecBilan.etat === sansBilan.etat && avecBilan.graine === sansBilan.graine,
    }, {
      etatIntact: true, graineIntacte: true, sauvegardeIntacte: true,
      potentielAvecBilan: 77, potentielSansBilan: 77, courriersAvecBilan: 1, courriersSansBilan: 1,
      reprisesIdentiques: true,
    });
  } finally {
    jeu.fermer();
  }
});
