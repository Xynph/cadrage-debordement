'use strict';
// Annonce de la liste du sélectionneur (22/12/2026), carrière Monde complète : la liste retouchée avant le rassemblement se
// rejoue à l'identique depuis un journal coupé ; une ligne new_career sans la marque `annonceListe` rend la carrière d'avant.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const E = require('./helpers/effets-simules.cjs');
const { lire } = require('./helpers/feuille-selection-commun.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-annonce-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

// « Continuer » jusqu'à la condition ; les matchs de la sélection (dès le 18/07) sont confiés au staff.
function jusqua(jeu, model, condition, ou) {
  for (let n = 0; n < 80 && !condition(model); n++) {
    const match = model.international.currentManagedFixture, fromDate = model.meta.calendarToday;
    model = jeu.regler(match ? jeu.call('national_play_match', { fromDate, fixtureId: match.id }) : jeu.call('advance_until_event', { fromDate }));
  }
  assert.ok(condition(model), ou + ' : non atteint au ' + model.meta.calendarToday);
  return model;
}

test('liste annoncée, retouchée, puis rejouée du journal', { timeout: 1800000 }, () => {
  const partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe'), copie = path.join(racine, 'copie');
  const jeu = E.ouvrir(partie, { savePolicy: 'mois', deferredCommits: false, annonceListe: true });
  let attendu;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    // Journal coupé avant le premier match (joué, il publie le profil et vide le journal) : porte encore la création.
    model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    E.couper(partie, copie);
    model = jusqua(jeu, model, m => !!m.international.annonce, 'annonce');
    const { annonce } = model.international, jour = model.meta.calendarToday;
    const avance = (Date.parse(annonce.from) - Date.parse(jour)) / 86400000;
    assert.ok(avance > 0 && avance <= 10, 'annoncée avant le rassemblement : ' + avance + ' jours');
    assert.ok(model.international.mail.some(m => m.id.startsWith('annonce/')), 'courrier de la liste');
    assert.equal(model.international.choicesBySlot, null, 'pas de feuille avant le rassemblement');

    const avant = lire(jeu, 'S.national');
    const groupe = jeu.call('national_groupe').nationalGroupe;
    assert.deepEqual(lire(jeu, 'S.national'), avant, 'lecture seule');
    assert.deepEqual(groupe.convoques.map(p => p.id), annonce.playerIds);
    assert.ok(groupe.candidats.every(p => p.rating == null), 'Niveau chiffré caché hors de la liste');
    const entrant = groupe.candidats[0], sortant = groupe.convoques.find(p => p.fam === entrant.fam);
    const graine = jeu.bridge.vm.seed();
    model = jeu.call('national_set_groupe', { sortant: sortant.id, entrant: entrant.id });
    assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage');
    const choisis = model.international.annonce.playerIds;
    assert.deepEqual(choisis, annonce.playerIds.map(id => id === sortant.id ? entrant.id : id), 'un pour un');

    model = jusqua(jeu, model, m => !!m.international.choicesBySlot, 'rassemblement');
    const camp = lire(jeu, `S.national.career.callups.find(c=>c.nation==='ENG'&&c.from===${JSON.stringify(annonce.from)})`);
    assert.ok(camp.playerIds.includes(entrant.id) && !camp.playerIds.includes(sortant.id), 'la liste retouchée est celle du rassemblement');
    assert.equal(lire(jeu, 'S.national').annonce, null);
    attendu = lire(jeu, 'S.national');
    E.couper(partie, coupe);
  } finally { jeu.bridge.close(); }

  const rejouer = dir => {
    const j = E.ouvrir(dir);
    try { j.call('snapshot'); return lire(j, 'S.national'); } finally { j.bridge.close(); }
  };
  assert.deepEqual(rejouer(coupe), attendu, 'reprise identique');

  const lignes = E.lignes(copie), creation = lignes.find(l => l.c === 'new_career');
  assert.ok(creation, 'création encore au journal');
  assert.equal(creation.annonceListe, true, 'création marquée');
  assert.ok(lignes.every(l => l === creation || l.annonceListe === undefined), 'marque sur la seule ligne new_career');
  fs.writeFileSync(path.join(E.profil(copie), 'journal-actions.jsonl'), lignes.map(({ annonceListe, ...reste }) => JSON.stringify(reste) + '\n').join(''));
  const ancienne = rejouer(copie);
  assert.equal('annonce' in ancienne, false, 'carrière d’avant : aucune annonce');
});
