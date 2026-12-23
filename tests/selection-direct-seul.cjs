'use strict';
// Sélectionneur sans club (22/12/2026, marque `directSelectionSeul`) : il dirige ses matchs en direct, comme en double poste
// (bulle de selection-direct.cjs). Carrière Monde créée sélectionneur des États-Unis, premier match le 18/07/2026.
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
const F = require('./helpers/feuille-selection-commun.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-direct-seul-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
const creer = (nom, options) => {
  const jeu = E.ouvrir(path.join(racine, nom), { savePolicy: 'mois', deferredCommits: false, ...options });
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'USA', feuille: 'manuel' }));
  model = F.jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'premier match');
  return { jeu, model };
};

test('sélectionneur sans club : feuille, coup d’envoi, direct, clôture, jour suivant, puis rejeu du journal', { timeout: 1800000 }, () => {
  const { jeu, model: debut } = creer('partie', { directSelectionSeul: true });
  const coupe = path.join(racine, 'coupe');
  let attendu;
  try {
    let model = debut;
    const jour = model.meta.calendarToday, match = model.international.currentManagedFixture;
    assert.equal(model.international.role, 'nation', 'aucun club dirigé');
    assert.equal(model.next?.competitionId, 'selection', 'la sélection est la rencontre du jour');
    assert.equal(model.next.international.fixtureId, match.id);
    assert.equal(model.meta.calendarCadence.matchReady, true);
    assert.equal(model.meta.calendarCadence.canAdvance, false);
    const refus = jeu.brut('begin_match');
    assert.equal(refus.ok, false, 'feuille incomplète');
    assert.match(refus.error, /23/u);
    assert.equal(jeu.brut('delegate').ok, false, 'aucune commande du direct avant le coup d’envoi');
    assert.equal(jeu.brut('auto_lineup').ok, false, 'les commandes du club restent refusées');

    const pose = F.poser(jeu, F.completer(model.international.choicesBySlot));
    assert.equal(pose.ok, true, pose.error);
    model = jeu.call('begin_match');
    assert.ok(model.live, 'direct ouvert');
    assert.deepEqual([...model.live.teams.map(t => t.nation)].sort(), [match.homeId, match.awayId].sort());
    assert.equal(F.lire(jeu, 'S.live'), null, 'le direct vit hors de la carrière');
    for (let i = 0; i < 3; i++) model = jeu.call('tick', { steps: 10 });
    assert.ok(model.live.minute > 0);
    assert.equal(jeu.brut('advance_day', { fromDate: jour }).ok, false, 'pas de jour suivant pendant le direct');
    model = jeu.call('delegate');
    assert.ok(model.live.finished, 'match joué jusqu’au bout');
    model = jeu.regler(jeu.call('finish_round'));
    assert.ok(!model.live);
    assert.equal(model.next, null, 'plus de rencontre du jour');
    const resultat = F.lire(jeu, `S.national.career.results[2026][${JSON.stringify(match.id)}]`);
    assert.ok(Number.isInteger(resultat?.home) && Number.isInteger(resultat?.away), 'résultat écrit');
    assert.ok(F.jouee(jeu, match.id, 'USA')?.length >= 15, 'apparitions');
    assert.match(model.international.mail.find(m => m.id === 'result/' + match.id)?.body ?? '', /Homme du match/u, 'compte rendu du direct');
    model = jeu.regler(jeu.call('advance_day', { fromDate: jour }));
    assert.ok(model.meta.calendarToday > jour, 'jour suivant');
    attendu = F.lire(jeu, 'S.national');
    E.couper(path.join(racine, 'partie'), coupe);
  } finally { jeu.bridge.close(); }
  const repris = E.ouvrir(coupe);
  try { repris.call('snapshot'); assert.deepEqual(F.lire(repris, 'S.national'), attendu, 'reprise identique'); }
  finally { repris.bridge.close(); }
});

test('carrière d’avant : aucun direct, le match reste simulé', { timeout: 1800000 }, () => {
  const { jeu, model: debut } = creer('avant', {});
  try {
    const match = debut.international.currentManagedFixture;
    assert.equal(F.lire(jeu, 'S.national').directSeul, undefined);
    assert.equal(debut.next, null);
    assert.equal(jeu.brut('begin_match').ok, false);
    assert.equal(F.poser(jeu, F.completer(debut.international.choicesBySlot)).ok, true);
    const model = jeu.call('national_play_match', { fromDate: debut.meta.calendarToday, fixtureId: match.id });
    assert.equal(model.international.currentManagedFixture, null);
    assert.ok(F.lire(jeu, `S.national.career.results[2026][${JSON.stringify(match.id)}]`));
  } finally { jeu.bridge.close(); }
});
