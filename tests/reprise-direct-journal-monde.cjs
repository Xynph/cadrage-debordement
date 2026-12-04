'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reprise-direct-'));
const ancienProfil = path.join(racine, 'ancien-profil');
const coupure = path.join(racine, 'coupure');
const ouvrir = (dataDir, options) => M.ouvrir({ dataDir, journal: true, deferredCommits: true, ...options });
const dossier = dir => path.join(dir, 'PrototypeGodot');
const profil = dir => fs.readFileSync(path.join(dossier(dir), 'donnees.json'));

let jeu;
try {
  // L'ancien format écrivait le direct lui-même. Produire le journal par les commandes du jeu.
  jeu = ouvrir(ancienProfil, { matchResume: false });
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  m = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, m), { delegue: false });
  m = jeu.call('pause', { paused: true });
  const minuteEnPause = m.live.minute;
  assert.equal(m.live.paused, true);
  jeu.call('save');
  const base = J.sha256(profil(ancienProfil));

  m = jeu.call('pause', { paused: false });
  assert.equal(m.live.paused, false, 'une reprise ordinaire relance le match');
  m = jeu.call('tick', { steps: 4 });
  assert.ok(m.live.minute > minuteEnPause, 'le direct avance après la reprise ordinaire');
  const minuteRejouee = m.live.minute;
  const scoreRejoue = m.live.score;
  jeu.call('pause', { paused: true });
  m = jeu.call('pause', { paused: false });
  assert.equal(m.live.paused, false);

  // Copier les fichiers avant que la fermeture normale n'effectue une sauvegarde complète.
  fs.mkdirSync(dossier(coupure), { recursive: true });
  for (const nom of ['donnees.json', J.FILE]) {
    fs.copyFileSync(path.join(dossier(ancienProfil), nom), path.join(dossier(coupure), nom));
  }
  assert.equal(J.sha256(profil(coupure)), base, 'le dernier « Reprendre » est seulement au journal');
  const journal = J.createJournal(dossier(coupure));
  const actions = journal.read(base).actions;
  assert.deepEqual(actions.map(a => [a.c, a.p]), [
    ['pause', { paused: false }], ['tick', { steps: 4 }], ['pause', { paused: true }], ['pause', { paused: false }],
  ]);
  jeu.fermer();
  jeu = null;

  jeu = ouvrir(coupure, { verifyCleanCopy: true });
  m = jeu.call('snapshot');
  assert.equal(m.meta.matchResumeNotice.kind, 'en-match');
  assert.equal(m.meta.autosave.notice.alert, false);
  assert.equal(m.meta.autosave.notice.replayed, actions.length);
  assert.equal(m.meta.autosave.notice.total, actions.length);
  assert.deepEqual(journal.read(base).actions, actions, 'aucune commande ajoutée au journal par la reprise');
  assert.equal(m.live.minute, minuteRejouee, 'le pas journalisé est rejoué une seule fois');
  assert.deepEqual(m.live.score, scoreRejoue);
  assert.equal(m.live.paused, true, 'premier état en pause après le rejeu de « Reprendre »');
  m = jeu.call('tick', { steps: 4 });
  assert.equal(m.live.minute, minuteRejouee, 'le match attend le choix du manager');
  m = jeu.call('pause', { paused: false });
  assert.equal(m.live.paused, false);
  m = jeu.call('tick', { steps: 4 });
  assert.ok(m.live.minute > minuteRejouee, 'le direct repart après la reprise manuelle');
  console.log('Reprise du journal en direct Monde · PASS');
} finally {
  jeu?.fermer();
  fs.rmSync(racine, { recursive: true, force: true });
}
