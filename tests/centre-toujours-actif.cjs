'use strict';
// Le centre de formation est toujours activé dans la partie du joueur (décision de Léo, 30/12/2026) : carrière créée,
// partie en cours rouverte et sauvegarde importée. L'Encadrement a alors ses trois notes au lieu de tirets.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');

const parcours = model => model.clubLife.academyPathways;
const actif = (model, quoi) => {
  assert.equal(parcours(model).active, true, quoi + ' : parcours activés');
  for (const cle of ['coaches', 'facilities', 'cohesion']) assert.equal(typeof parcours(model)[cle], 'number', quoi + ' : ' + cle);
};
const dossier = () => fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-centre-'));

// Partie en cours : créée sans centre, puis rouverte par le jeu.
const enCours = dossier();
let jeu = M.ouvrir({ dataDir: enCours, centreActif: false });
assert.equal(parcours(M.creer(jeu, 29)).active, false, 'avant : parcours à activer');
const texte = jeu.call('export').meta.exportText;
jeu.fermer();
jeu = M.ouvrir({ dataDir: enCours, centreActif: true });
actif(jeu.call('snapshot'), 'partie rouverte');
jeu.fermer();

// Sauvegarde sans centre importée.
jeu = M.ouvrir({ centreActif: true });
actif(M.creer(jeu, 29), 'nouvelle carrière');
actif(jeu.call('import', { text: texte }), 'sauvegarde importée');
jeu.fermer();

// La carrière créée avec le centre se relit et la partie continue après réouverture.
const relue = dossier();
jeu = M.ouvrir({ dataDir: relue, centreActif: true, journal: true });
jeu.regler(M.creer(jeu, 29));
jeu.fermer();
jeu = M.ouvrir({ dataDir: relue, centreActif: true, journal: true });
actif(jeu.call('snapshot'), 'carrière relue');
jeu.fermer();

for (const d of [enCours, relue]) fs.rmSync(d, { recursive: true, force: true });
console.log('centre toujours actif : OK');
