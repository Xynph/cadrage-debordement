'use strict';
// Génère les sauvegardes de fin de saison des essais tests/selection-retour-club*.cjs (voir
// tests/helpers/fin-de-saison-retour-club.cjs). Sans argument : les deux, en parallèle (processus séparés) ; « club » ou
// « selection » : une seule. No-op si le cache est à jour (--force pour refaire).
// Coût : 10 à 15 min et ~2 Go de tas par sauvegarde. Reproductible (graine fixe).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { chemin, GENRES } = require('../tests/helpers/fin-de-saison-retour-club.cjs');
const force = process.argv.includes('--force');
const genre = process.argv.slice(2).find(a => GENRES.includes(a));

function ecrire(genre, texte) {
  const zlib = require('node:zlib');
  const cible = chemin(genre);
  fs.mkdirSync(path.dirname(cible), { recursive: true });
  const tmp = cible + '.' + process.pid + '.tmp';
  fs.writeFileSync(tmp, zlib.gzipSync(texte, { level: 9 })); fs.renameSync(tmp, cible);
  console.log('Sauvegarde écrite :', cible, '(' + (texte.length / 1e6).toFixed(1) + ' Mo)');
}

if (!genre) {
  Promise.all(GENRES.map(g => new Promise((ok, ko) => {
    const p = spawn(process.execPath, [__filename, g, ...(force ? ['--force'] : [])], { stdio: 'inherit' });
    p.on('exit', c => (c === 0 ? ok() : ko(new Error(g + ' : code ' + c))));
  }))).catch(e => { console.error(e.message); process.exit(1); });
} else if (fs.existsSync(chemin(genre)) && !force) {
  console.log('Sauvegarde à jour :', chemin(genre));
} else if (genre === 'club') {
  process.env.CD_REPRISES = '0';
  const { ouvrirSaison, jouerSaison } = require('../tests/helpers/carriere-reprise.cjs');
  const rapide = ouvrirSaison({ graine: 4242, saison: 1, carriere: { mode: 'world-champ', club: 102, start: 'premiers-clubs' } });
  try { jouerSaison(rapide.jeu, rapide.model); ecrire('club', rapide.jeu.call('export').meta.exportText); } finally { rapide.jeu.fermer(); }
} else {
  const M = require('../tests/helpers/carriere-monde.cjs');
  const j = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = j.regler(j.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'USA' }));
    for (let n = 0; n < 600 && model.meta.phase !== 'ended'; n++) {
      const m = model.international.currentManagedFixture;
      const r = m && m.date === model.meta.calendarToday ? j.brut('national_play_match', { fromDate: m.date, fixtureId: m.id }) : j.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      assert.equal(r.ok, true, r.error);
      model = r.model;
    }
    assert.equal(model.meta.phase, 'ended', 'saison terminée');
    ecrire('selection', j.call('export').meta.exportText);
  } finally { j.fermer(); }
}
