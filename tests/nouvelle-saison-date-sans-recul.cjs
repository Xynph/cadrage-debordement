'use strict';
// « Nouvelle saison » avec la carrière internationale (12/12/2026) : l'intersaison des sélections se vit jusqu'à
// l'ouverture (16 août 2027) ; au clic, la date du jeu ne recule plus vers la reprise du club (12 ou 19 juillet).
// Club français (7) et club anglais (102) : date jamais en recul, sélections au même jour que le club, amicaux d'avant le
// jour du clic disputés (aucun amical daté du passé laissé en attente) ; sauvegardes rechargées à l'identique.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

const options = { testVm: true, leanModel: true, journal: true, savePolicy: 'mois', mandatoryPress: false };
const profil = dossier => path.join(dossier, 'PrototypeGodot', 'donnees.json');
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-saison-sans-recul-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')') ?? 'null');
// Jour du jeu affiché (reprise.cjs, today : jour de l'avant-saison, sinon calendrier du club ; à l'intersaison, le plus tardif
// du club et des sélections), lu dans la carrière : la simulation rapide ne projette pas le modèle rendu.
// Copie d'une partie sauvegardée (sans le verrou du jeu ouvert).
const copier = (de, vers) => fs.cpSync(path.dirname(profil(de)), path.dirname(profil(vers)), { recursive: true, filter: f => !/verrou|lock/i.test(path.basename(f)) });
const jourDuJeu = jeu => lire(jeu, 'new Date(CDReprise.today(S)*864e5).toISOString().slice(0,10)');

// Saison 1 close (résultats synthétiques), sélections menées jusqu'à l'ouverture de la saison suivante : état du jeu
// réel au moment où le bouton « Nouvelle saison » apparaît. Sauvegarde, puis clic.
function jusquAuClic(club) {
  const dossier = path.join(racine, String(club));
  const jeu = ouvrir({ ...options, dataDir: dossier });
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' }));
  jeu.bridge.vm.run('CDPreseason.open(S);CDReprise.handover(S)');
  preparerFin(jeu);
  assert.equal(lire(jeu, 'S.phase'), 'ended');
  const ouverture = lire(jeu, 'CDWorldCareer.nextOpening(S)');
  // Calendrier international rattrapé jusqu'à la fin de la saison du club, puis « Jour suivant » jusqu'à l'ouverture.
  jeu.bridge.vm.run('nativeNationalTo(CDWorldCareer.calendarToday(S))');
  let model = jeu.call('snapshot');
  for (let i = 0; i < 80 && lire(jeu, 'S.national.career.date') < ouverture; i++) { jeu.regler(model); model = jeu.call('advance_day', { fromDate: lire(jeu, 'S.national.career.date') }); }
  assert.equal(model.meta.canAdvanceSeason, true, 'bouton « Nouvelle saison »');
  jeu.call('save');
  copier(dossier, path.join(racine, club + '-avant'));
  return { jeu, dossier, ouverture };
}

for (const club of [7, 102]) {
  test(`Monde club ${club} : « Nouvelle saison » ne fait jamais reculer la date ; sauvegarde rechargée à l’identique`, { timeout: 900000 }, () => {
    const { jeu, dossier, ouverture } = jusquAuClic(club);
    let vu;
    try {
      const avant = jourDuJeu(jeu);
      assert.equal(avant, ouverture);
      let model = jeu.call('next_season', { confirmed: true });
      assert.equal(model.meta.season, 2);
      assert.ok(jourDuJeu(jeu) >= avant, `recul : ${avant} -> ${jourDuJeu(jeu)}`);
      assert.equal(lire(jeu, 'S.national.career.date'), jourDuJeu(jeu), 'sélections au jour du club');
      // Deux semaines jour par jour : jamais de recul, sélections au même jour, amicaux passés disputés.
      let precedent = jourDuJeu(jeu);
      for (let i = 0; i < 14 && !lire(jeu, '!!CDWorldCareer.dailyStatus(S)?.matchReady&&!CDReprise.amicalDuJour(S)'); i++) {
        jeu.regler(model);
        model = jeu.call('advance_day', { fromDate: jourDuJeu(jeu) });
        const jour = jourDuJeu(jeu);
        assert.ok(jour >= precedent, `recul : ${precedent} -> ${jour}`);
        assert.equal(lire(jeu, 'S.national.career.date'), jour, 'sélections au jour du club, ' + jour);
        precedent = jour;
      }
      const amicaux = lire(jeu, 'S.reprise.amicaux?.matchs ?? []');
      assert.ok(amicaux.length >= 1, 'amicaux de la saison 2');
      for (const m of amicaux) if (m.date < precedent) assert.ok(m.r, `amical du ${m.date} passé sans être disputé`);
      jeu.bridge.vm.run('validateCareer(S)');
      jeu.call('save');
      vu = { jour: precedent, amicaux };
    } finally { jeu.fermer(); }

    // Sauvegarde après le clic : rechargée à l'identique.
    const jeu2 = ouvrir({ ...options, dataDir: dossier });
    try {
      jeu2.call('snapshot');
      assert.equal(jourDuJeu(jeu2), vu.jour);
      assert.equal(lire(jeu2, 'S.national.career.date'), vu.jour);
      assert.deepEqual(lire(jeu2, 'S.reprise.amicaux?.matchs ?? []'), vu.amicaux);
      jeu2.bridge.vm.run('validateCareer(S)');
    } finally { jeu2.fermer(); }
  });
}

// Carrière déjà passée en saison 2 avec l'ancienne règle (été repris à la reprise du club, date en recul) : rechargée telle
// quelle, été en cours, sans correction ni refus. Ancienne règle reproduite par la marque de rejeu d'un ancien journal.
test('Monde club 7 : carrière passée en saison 2 avant le correctif, rechargée à l’identique', { timeout: 600000 }, () => {
  const dossier = path.join(racine, '7-ancienne-regle');
  copier(path.join(racine, '7-avant'), dossier);
  let jour;
  const jeu = ouvrir({ ...options, dataDir: dossier });
  try {
    jeu.call('snapshot');
    assert.equal(jourDuJeu(jeu), '2027-08-16');
    jeu.bridge.vm.run('globalThis.nativeAncienEteRecul=true');
    jeu.call('next_season', { confirmed: true });
    jeu.bridge.vm.run('delete globalThis.nativeAncienEteRecul');
    jour = jourDuJeu(jeu);
    assert.ok(jour < '2027-08-16', 'ancienne règle : été repris à la reprise du club (' + jour + ')');
    jeu.call('save');
  } finally { jeu.fermer(); }
  const jeu2 = ouvrir({ ...options, dataDir: dossier });
  try {
    jeu2.call('snapshot');
    assert.equal(jourDuJeu(jeu2), jour);
    assert.equal(lire(jeu2, 'CDPreseason.pending(S)?.today ?? null'), jour, 'été en cours');
    assert.equal(lire(jeu2, 'S.national.career.date'), '2027-08-16');
    jeu2.bridge.vm.run('validateCareer(S)');
  } finally { jeu2.fermer(); }
});
