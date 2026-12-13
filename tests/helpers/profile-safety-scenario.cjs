'use strict';
// Carrière Monde jetable des suites profile-safety-worker*.cjs (une suite par fichier pour tenir les limites de la CI).
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const M = require('./carriere-monde.cjs');
function fixture(t, club = 0, { ancienDirect = false } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'oval-safety-worker-'));
  const ouvrir = (dataDir, options) => M.ouvrir({ dataDir, hebdomadaire: !ancienDirect, matchHighlights: null, ...options });
  let jeu = ouvrir(root, { seed: 312, now: 1700000000000, ...(ancienDirect ? { matchResume: false } : {}) });
  const fermer = () => {
    const bridge = jeu?.bridge;
    jeu = null;
    bridge?.close();
  };
  t.after(() => { fermer(); fs.rmSync(root, { recursive: true, force: true }); });
  const call = (command, payload) => jeu.brut(command, payload);
  const good = (command, payload) => jeu.call(command, payload);
  const { meta: { dataDir } } = ancienDirect
    ? jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'veille' })) : M.creer(jeu, club);
  const file = path.join(dataDir, 'donnees.json');
  return {
    root, file, call, good, ouvrir,
    creer: club => M.creer(jeu, club),
    jourDeMatch: () => M.jusquAuMatch(jeu, good('snapshot')),
    restart() { fermer(); jeu = ouvrir(root, { seed: 999, now: 1800000000000 }); },
  };
}
module.exports = { fixture };
