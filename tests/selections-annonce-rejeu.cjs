'use strict';
// Annonce de la liste du sélectionneur (22/12/2026), carrière Monde complète : la liste retouchée avant le rassemblement se
// rejoue à l'identique depuis un journal coupé ; une carrière créée sans la règle n'annonce rien, reprise comprise.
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
  const partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe');
  const jeu = E.ouvrir(partie, { savePolicy: 'mois', deferredCommits: false, annonceListe: true });
  let attendu;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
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
    // Forfait posé : un joueur de la liste se blesse en club avant le rassemblement (sauvegarde complète : le journal rejoué part
    // d'ici). D'autres peuvent se blesser d'ici là, le contrôle du rassemblement vaut pour chacun.
    const forfait = groupe.convoques.find(p => p.id !== sortant.id).id;
    jeu.bridge.vm.run(`S.clubs.flatMap(c=>c.players).find(p=>p.id===${JSON.stringify(forfait)}).injury=8;0`);
    jeu.call('save');
    const graine = jeu.bridge.vm.seed();
    model = jeu.call('national_set_groupe', { sortant: sortant.id, entrant: entrant.id });
    assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage');
    const choisis = model.international.annonce.playerIds;
    assert.deepEqual(choisis, annonce.playerIds.map(id => id === sortant.id ? entrant.id : id), 'un pour un');

    model = jusqua(jeu, model, m => !!m.international.choicesBySlot, 'rassemblement');
    const camp = lire(jeu, `S.national.career.callups.find(c=>c.nation==='ENG'&&c.from===${JSON.stringify(annonce.from)})`);
    // Un joueur de la liste, l'entrant compris, peut se blesser en club avant le premier jour : forfait, remplacé et nommé
    // dans le courrier. Tous les autres sont ceux de la liste retouchée, dans le même ordre.
    const courrier = lire(jeu, 'S.national.mail').find(m => m.id === 'camp/' + [annonce.competitionId, 'ENG', annonce.from].join('/')).body;
    const forfaits = choisis.filter(id => !camp.playerIds.includes(id));
    const noms = lire(jeu, `S.clubs.flatMap(c=>c.players).filter(p=>${JSON.stringify(forfaits)}.includes(p.id)).map(p=>p.name)`);
    assert.equal(noms.length, forfaits.length);
    assert.ok(forfaits.includes(forfait), 'le blessé ne se présente pas au rassemblement');
    for (const nom of noms) assert.ok(courrier.includes(nom + ', remplacé par '), nom + ' : absent sans forfait annoncé');
    assert.deepEqual(camp.playerIds.filter(id => choisis.includes(id)), choisis.filter(id => !forfaits.includes(id)), 'la liste retouchée est celle du rassemblement');
    assert.equal(camp.playerIds.length, choisis.length, 'chaque forfait est remplacé');
    assert.ok(!camp.playerIds.includes(sortant.id) || courrier.includes('remplacé par ' + sortant.name), 'le joueur écarté ne revient que pour un forfait');
    assert.equal(lire(jeu, 'S.national').annonce, null);
    attendu = lire(jeu, 'S.national');
    E.couper(partie, coupe);
  } finally { jeu.bridge.close(); }

  const rejouer = dir => {
    const j = E.ouvrir(dir);
    try { j.call('snapshot'); return lire(j, 'S.national'); } finally { j.bridge.close(); }
  };
  assert.deepEqual(rejouer(coupe), attendu, 'reprise identique');
});

// La création est une sauvegarde complète (jamais une ligne du journal) : la règle suit le profil, pas une marque de ligne.
test('carrière créée sans la règle : aucune annonce, reprise du journal comprise', { timeout: 1800000 }, () => {
  const partie = path.join(racine, 'ancienne'), coupe = path.join(racine, 'ancienne-coupe');
  const jeu = E.ouvrir(partie, { savePolicy: 'mois', deferredCommits: false, annonceListe: false });
  let attendu;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    for (let n = 0; n < 2; n++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    attendu = lire(jeu, 'S.national');
    assert.equal('annonce' in attendu, false, 'aucune annonce');
    E.couper(partie, coupe);
    assert.ok(E.lignes(coupe).some(l => l.c === 'advance_day'), 'jours au journal, à rejouer');
  } finally { jeu.bridge.close(); }
  // Rouverte par un jeu qui connaît la règle : la carrière d'avant reste intacte.
  const reprise = E.ouvrir(coupe, { annonceListe: true });
  try { reprise.call('snapshot'); assert.deepEqual(lire(reprise, 'S.national'), attendu); } finally { reprise.bridge.close(); }
});
