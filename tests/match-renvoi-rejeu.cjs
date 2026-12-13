'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Une ancienne rencontre Monde reprend le même renvoi après import', t => {
  const jeu = M.ouvrir({ seed: 25973, hebdomadaire: true, rapide: true, testVm: true });
  t.after(() => jeu.fermer());
  const vm = jeu.bridge.vm;
  // Le club 92 joue dès l'ouverture du calendrier, les visiteurs marquent à la première minute.
  M.jouerLeMatch(jeu, M.creer(jeu, 92), { delegue: false });
  const versionNeuve = vm.run('S.live.renvoiScoreVersion');
  // Avancer l'ancien match jusqu'aux points qui déclenchent un vrai renvoi en attente.
  const cause = vm.run(`(() => {
    const l = S.live;
    delete l.renvoiScoreVersion;
    // Ancienne rencontre : sans l'effet des qualités des joueurs non plus (marque qualitesVersion, 08/12/2026).
    delete l.qualitesVersion;
    l.paused = false;
    advanceRugby(l);
    return l.chrono.relance?.[2];
  })()`);
  assert.equal(cause, 'score');
  const texte = vm.run('JSON.stringify(createSaveDocument())');
  const renvoi = () => JSON.parse(vm.run(`(() => {
    const l = S.live, debut = l.events.length, rng = Math.random;
    let tirages = 0;
    Math.random = () => { tirages++; return .09; };
    try {
      const relance = l.chrono.relance;
      l.chrono.relance = null;
      const joue = performKickRestart(l, ...relance);
      return JSON.stringify({ joue, possession: l.possession, territoire: l.territory,
        tirages, reprise: l.restartLog.at(-1), evenements: l.events.slice(debut) });
    } finally { Math.random = rng; }
  })()`));
  const avantImport = renvoi();
  jeu.call('import', { text: texte });
  assert.equal(vm.run('S.live.renvoiScoreVersion'), undefined);
  const apresImport = renvoi();
  assert.deepEqual(apresImport, avantImport, 'même reprise, mêmes joueurs et événements après rechargement');
  // Référence du moteur avant réglage : à 0–7, le camp 1 reçoit à 65 m, après deux tirages.
  assert.deepEqual(
    [apresImport.joue, apresImport.possession, apresImport.territoire, apresImport.tirages],
    [true, 1, 65, 2],
    'possession, point de chute et nombre de tirages de l’ancien moteur'
  );
  assert.equal(versionNeuve, 1, 'une rencontre créée aujourd’hui enregistre sa version de renvoi');
  assert.throws(
    () => vm.run('validateRestartState({ ...S.live, renvoiScoreVersion: 2 }, S)'),
    /version du renvoi/i
  );
});
