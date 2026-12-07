'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { gunzipSync } = require('node:zlib');
const { createHash } = require('node:crypto');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

// Coup d'envoi figé (main bb703c230, carrière Monde club 0, noms neutres, voir fixtures/rejeu-frontrow/README.md) :
// une carrière recréée ici changerait avec la règle des remplacements avant même ce match.
const COUP_ENVOI = path.join(__dirname, 'fixtures', 'rejeu-frontrow', 'coup-envoi.json.gz');

function rejouer(graines) {
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
  const vm = jeu.bridge.vm;
  try {
    vm.ctx.coupEnvoi = gunzipSync(fs.readFileSync(COUP_ENVOI)).toString('utf8');
    return graines.map(graine => {
      vm.run('S = JSON.parse(coupEnvoi)');
      vm.setSeed(graine);
      const etats = createHash('sha256');
      const journaux = createHash('sha256');
      vm.ctx.releverMinute = (etat, journal) => {
        etats.update(etat + '\n');
        journaux.update(journal + '\n');
      };
      const resultat = vm.run(`(() => {
        const l = S.live;
        do {
          l.paused = false;
          advanceRugby(l);
          const {events, ...etat} = l;
          releverMinute(JSON.stringify(etat), JSON.stringify(events));
        } while (!l.finished);
        const premiereLigne = l.sheets.some(s => s.front.exclusions.length)
          || [...(l.incidents || []), ...(l.hia || [])].some(x => x.slot < 3);
        return {premiereLigne, minute: l.minute, score: l.score.join('-')};
      })()`);
      return { graine, ...resultat, etats: etats.digest('hex'), journaux: journaux.digest('hex') };
    });
  } finally {
    jeu.fermer();
  }
}

// Référence bb703c230 (main), même coup d'envoi, trois rencontres Monde sans incident en première ligne.
// Chaque empreinte inclut toutes les minutes, y compris les arrêts de jeu.
// La graine 808 remplace la 404 : à la 81e, un camp de la 404 a déjà fait ses 8 changements et sort des candidats
// à la blessure, effet voulu des 8 remplacements définitifs.
const references = [
  [202, 'd92ca0a2aae0f6e9727adaee64962385119b18a542eb7fa0dd6eb02761876f61', '968332c67680e49c052044abe62719dd82de3d0a0e1aa11b30b69dff3029a563'],
  [303, 'ab758fa8a3a5954d908889c201337569f6e4ae4e1883cb95d21e99e4f7341a87', '4fe4ee73fa88fda54de5430fb8dcb6acce1a5f08eac906cd072a4f0678c4da29'],
  [808, 'a23b4a3926c970965b7d08122a37cb879684c085b1cf8b03667380cbd91ff066', 'c49b630ae77e66e34e7d638d3cd9643e9997961b20bcc392a69224cfb444cea1'],
];
const resultats = rejouer(references.map(([graine]) => graine));
for (const [i, match] of resultats.entries()) {
  const [graine, etats, journaux] = references[i];
  assert.equal(match.premiereLigne, false, 'Incident en première ligne, graine ' + graine);
  assert.equal(match.etats, etats, 'État du direct, graine ' + graine);
  assert.equal(match.journaux, journaux, 'Journal du direct, graine ' + graine);
  console.log('Graine ' + graine + ' : ' + match.score + ' à la ' + match.minute + 'e, état et journal identiques à chaque minute.');
}
