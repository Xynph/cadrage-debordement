'use strict';
// Jour d'un amical : les internationaux encore en tournée quittent la feuille du manager dès le passage du jour
// (avant-saison.cjs, feuilleAmicale, 12/12/2026), pas seulement au coup d'envoi. Carrière Monde world-champ, club 9,
// « Reprise des premiers clubs » (amicaux les 01/08, 15/08 et 29/08), feuille « vides » (la vraie règle).
//  a. veille de l'amical : rien ne bouge ; jour de l'amical : plus aucun absent sur la feuille, feuille complète ;
//  b. journal coupé rejoué à l'identique (lignes marquées feuilleAmicale) ;
//  c. ligne de journal sans la marque (partie d'avant) : rejouée comme avant, absents sur la feuille jusqu'au coup d'envoi.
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

// Feuille du manager un jour d'amical : absents (en tournée) encore dessus, places occupées, mode de feuille.
const feuille = (jeu, date) => A.lire(jeu, `(()=>{const ids=new Set(CDReprise.absentsAmical(S,${JSON.stringify(date)}).flatMap(c=>c.playerIds)),sel=[...S.lineup,...S.reserves];
 return {amical:!!CDReprise.rencontre(S),mode:feuilleMode(),absents:ids.size,absentsSurFeuille:sel.filter(id=>ids.has(id)).length,places:sel.filter(Boolean).length,lineup:S.lineup,reserves:S.reserves}})()`);

test('Jour d’amical : les internationaux en tournée ne restent pas sur la feuille', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amical-feuille-'));
  const partie = path.join(racine, 'partie');
  const jeu = A.ouvrir(partie);
  let coupure;
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs', detailedLeagues: [], feuille: 'vides' });
    model = settleClubMeetings(model, jeu.call);
    jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'rodage' }));
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    const premier = A.lire(jeu, 'S.reprise.amicaux.matchs[0].date');
    assert.equal(premier, '2026-08-01');

    // Veille : pas d'amical, la feuille est celle du manager.
    model = A.jusqua(jeu, model, '2026-07-31');
    const veille = feuille(jeu, premier);
    assert.deepEqual([veille.amical, veille.mode], [false, 'vides']);

    // Le jour même : la feuille est nettoyée par le passage du jour (« vides » : et complétée).
    model = A.jour(jeu, model);
    assert.equal(model.meta.calendarToday, premier);
    const jour = feuille(jeu, premier);
    assert.equal(jour.amical, true);
    assert.ok(jour.absents > 0, 'des internationaux sont encore en tournée le 1er août');
    assert.equal(jour.absentsSurFeuille, 0, 'aucun international en tournée sur la feuille du jour');
    assert.equal(jour.places, 23, 'feuille complète (remplaçants choisis hors absents)');
    coupure = { dir: path.join(racine, 'coupure'), jour };
    A.couper(partie, coupure.dir);
  } finally { jeu.bridge.close(); }

  // Copie du disque pour la partie « d'avant » (la reprise du journal ci-dessous le compacte).
  const ancien = path.join(racine, 'ancien');
  A.couper(coupure.dir, ancien);

  // Journal rejoué : même feuille.
  const reprise = A.ouvrir(coupure.dir);
  try {
    const notice = reprise.call('snapshot').meta.autosave.notice;
    assert.ok(notice && notice.replayed > 5 && notice.alert === false, JSON.stringify(notice));
    const rejoue = feuille(reprise, '2026-08-01');
    assert.deepEqual([rejoue.lineup, rejoue.reserves], [coupure.jour.lineup, coupure.jour.reserves], 'feuille identique après reprise du journal');
  } finally { reprise.bridge.close(); }

  // Ligne d'un journal d'avant (sans la marque) : comme avant, les absents restent jusqu'au coup d'envoi.
  const fichier = path.join(A.profil(ancien), require('../native/engine/action-journal.cjs').FILE);
  const lignes = fs.readFileSync(fichier, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
  assert.ok(lignes.filter(l => l.c).every(l => l.feuilleAmicale === true || l.c === 'set_tactics'), 'lignes marquées feuilleAmicale');
  fs.writeFileSync(fichier, lignes.map(({ feuilleAmicale, ...reste }) => JSON.stringify(reste)).join('\n') + '\n');
  const avant = A.ouvrir(ancien);
  try {
    const notice = avant.call('snapshot').meta.autosave.notice;
    assert.ok(notice && notice.replayed > 5, 'le journal sans marque est rejoué : ' + JSON.stringify(notice));
    const f = feuille(avant, '2026-08-01');
    assert.equal(f.amical, true);
    assert.ok(f.absentsSurFeuille > 0, 'sans la marque : règle d’avant, absents encore sur la feuille');
  } finally { avant.bridge.close(); }
});
