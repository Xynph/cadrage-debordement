'use strict';
// Mise en place commune des trois parts de la suite « Responsabilités confiées au staff » (tests/responsabilites.cjs, -courrier.cjs, -journal.cjs) :
// dossiers temporaires et outils de lecture / de commande sur la carrière ouverte (ctx.jeu : chaque part le renseigne, et le remplace à la réouverture).
const assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('./carriere-monde.cjs');
const { signerExport } = require('./signature-export.cjs');

const NOUVELLES = ['seances', 'charges', 'individuel', 'doublon', 'ete', 'jeunes', 'consignes', 'courrier', 'offres', 'ventes', 'prets'];

function banc() {
  const dossiers = [], ctx = { jeu: null };
  const dossier = prefixe => { const d = fs.mkdtempSync(path.join(os.tmpdir(), prefixe)); dossiers.push(d); return d; };
  const doc = () => JSON.parse(ctx.jeu.call('export').meta.exportText);
  const etat = () => ctx.jeu.bridge.vm.run('S');
  const lire = expression => JSON.parse(ctx.jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
  const confier = (key, value = true) => ctx.jeu.call('responsabilite', { key, value });
  const refuse = (command, payload) => assert.equal(ctx.jeu.brut(command, payload).ok, false, command + ' doit être refusé');
  // Première semaine de championnat passée : on travaille ensuite sur des semaines ordinaires.
  const semaineSuivante = () => jusquALaSemaineSuivante(ctx.jeu, jouerLeMatch(ctx.jeu, jusquAuMatch(ctx.jeu, ctx.jeu.call('snapshot'))));
  const nettoyer = () => { for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true }); };
  return { assert, fs, path, ctx, dossier, dossiers, doc, etat, lire, confier, refuse, semaineSuivante, nettoyer, ouvrir, jusquAuMatch, signerExport, NOUVELLES };
}

module.exports = { banc };
