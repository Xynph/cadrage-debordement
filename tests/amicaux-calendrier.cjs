'use strict';
// Amicaux du club montrés au calendrier, au Bureau et dans Traitement (lots 2 et 3, 07/12/2026), carrière Monde
// world-champ : projection en lecture seule des amicaux figés (section `amicaux` du modèle), score une fois joués,
// jamais mêlés au calendrier officiel, au classement ni au prochain match ; section absente sans amical figé.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');

let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const classements = model => JSON.stringify(model.leagues.map(l => l.rows.map(r => [r.id, r.played, r.points])));

test('Amicaux au calendrier : adversaire et date figés, score une fois joués, rien au championnat', { timeout: 1200000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amic23-projection-'));
  const jeu = A.ouvrir(path.join(racine, 'partie'));
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [] });
    assert.equal('amicaux' in model, false, 'programme pas encore arrêté : aucune section');
    model = settleClubMeetings(model, jeu.call);
    const officiel = JSON.stringify([model.calendar, model.next, model.figures.nextFixtureId]);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const figes = A.lire(jeu, 'S.reprise.amicaux.matchs');
    assert.deepEqual(model.amicaux.map(a => [a.date, a.numero, a.total, a.label, a.competitionId, a.played, a.score]),
      figes.map((m, i) => [m.date, i + 1, 3, `Amical ${i + 1}/3`, 'amical', false, null]));
    model.amicaux.forEach((a, i) => {
      const [moi, adv] = figes[i].dom ? [a.home, a.away] : [a.away, a.home];
      assert.equal(moi.id, model.club.id);
      assert.equal(adv.id, figes[i].adv);
      assert.ok(adv.name && a.venue && a.kickoffLocal);
    });
    assert.equal(JSON.stringify([model.calendar, model.next, model.figures.nextFixtureId]), officiel, 'calendrier officiel et prochain match inchangés');
    const avant = classements(model);

    model = A.jusqua(jeu, model, '2026-08-01');
    const [premier] = A.lire(jeu, 'S.reprise.amicaux.matchs'), joue = model.amicaux[0];
    assert.equal(joue.played, true);
    assert.deepEqual(joue.score, premier.dom ? [premier.r.nous, premier.r.eux] : [premier.r.eux, premier.r.nous], 'score dans l’ordre domicile-extérieur');
    assert.deepEqual(model.amicaux.slice(1).map(a => a.played), [false, false]);
    assert.equal(classements(model), avant, 'rien au classement');
    assert.equal(model.calendar.some(f => f.competitionId === 'amical'), false, 'jamais dans le calendrier officiel');

    // Amical à l'extérieur : le score reste dans l'ordre domicile-extérieur.
    model = A.jusqua(jeu, model, '2026-08-15');
    const second = A.lire(jeu, 'S.reprise.amicaux.matchs')[1];
    assert.equal(second.dom, false);
    assert.deepEqual(model.amicaux[1].score, [second.r.eux, second.r.nous]);

    // Carrière sans amical figé (ancienne sauvegarde), autre saison ou autre club : rien à montrer.
    for (const reprise of ['amicaux:undefined', 'amicaux:{...S.reprise.amicaux,season:99}', 'amicaux:{...S.reprise.amicaux,club:1}'])
      assert.deepEqual(A.lire(jeu, `CDReprise.amicauxVus({...S,reprise:{...S.reprise,${reprise}}})`), [], reprise);
  } finally { jeu.bridge.close(); }
});
