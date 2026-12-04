'use strict';
// Version stricte du journal mêlé (reprise-journal-banc-mele.cjs) : toutes les lignes notées après la mise à jour
// sont lues, sans filtre, et doivent porter la marque `banc` ; l'empreinte couvre tout l'état, interclubWorld compris.
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { ligneAllerBase, atelier } = require('./helpers/journal-banc.cjs');
const { createJournal } = require('../native/engine/action-journal.cjs');

const hashTout = jeu => createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex');
const a = atelier('journal-banc-mele-strict');
try {
  // Partie : l'aller noté par le jeu de base est rejoué au chargement, puis le moteur actuel joue jusqu'au retour.
  const partie = a.rejouer([ligneAllerBase], jeu => {
    let model = jeu.call('snapshot');
    for (let garde = 0; garde < 20; garde++) {
      model = jeu.regler(model);
      if (model.meta.calendarToday > '2027-05-30') break;
      model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    assert.ok(model.meta.calendarToday > '2027-05-30', 'journées jouées jusqu’au retour');
    const lignes = fs.readFileSync(createJournal(path.join(jeu.dataDir, 'PrototypeGodot')).file, 'utf8')
      .split('\n').filter(Boolean).map(l => JSON.parse(l))
      // Seule l'en-tête du journal ({base, journal}) est écartée : toutes les lignes d'action sont gardées.
      .filter(l => typeof l.c === 'string' || !(typeof l.base === 'string' && Object.keys(l).length === 2));
    return { lignes, seed: jeu.bridge.vm.seed(), tout: hashTout(jeu) };
  });
  assert.equal(partie.notice?.alert, false, partie.notice?.text);
  const { lignes: journal } = partie.suite;
  assert.ok(journal.length >= 8, 'journal complet relu');
  // La reprise réécrit les lignes rejouées avec leur marque des comptes (`vDettes`, 0 pour le jeu de base, worker.cjs).
  const { vDettes, ...ligneBase } = journal[0];
  assert.equal(vDettes, 0, 'marque des comptes du jeu de base');
  assert.deepEqual(ligneBase, ligneAllerBase, 'la ligne du jeu de base est conservée telle quelle, sans marque du banc');
  const notees = journal.slice(1);
  assert.ok(notees.length >= 7, 'semaine du retour notée après la mise à jour');
  assert.deepEqual(notees.filter(l => l.banc !== 1).map(l => l.c), [], 'aucune ligne notée sans la marque du banc');

  const rejeu = a.rejouer(journal, jeu => ({ seed: jeu.bridge.vm.seed(), tout: hashTout(jeu) }));
  assert.equal(rejeu.notice?.alert, false, rejeu.notice?.text);
  assert.equal(rejeu.notice.replayed, journal.length, rejeu.notice.text);
  assert.equal(rejeu.suite.seed, partie.suite.seed, 'graine de la partie');
  assert.equal(rejeu.suite.tout, partie.suite.tout, 'tout l’état identique, interclubWorld compris');
  console.log('Journal mêlé strict : ' + journal.length + ' lignes, toutes marquées après la mise à jour, état complet identique.');
} finally { a.fin(); }
