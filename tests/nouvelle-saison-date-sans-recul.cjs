'use strict';
// « Nouvelle saison » avec la carrière internationale (12/12/2026) : l'intersaison des sélections se vit jusqu'à
// l'ouverture (16 août 2027) ; au clic, la date du jeu ne recule plus vers la reprise du club (12 juillet, club 7).
// Date jamais en recul, sélections au jour du club, sauvegarde rechargée à l'identique ; une ligne next_season sans la
// marque `eteSansRecul` (ancien journal) garde l'ancienne règle.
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
// Copie d'une partie sauvegardée (sans le verrou du jeu ouvert).
const copier = (de, vers) => fs.cpSync(path.dirname(profil(de)), path.dirname(profil(vers)), { recursive: true, filter: f => !/verrou|lock/i.test(path.basename(f)) });
// Jour du jeu affiché (reprise.cjs, today : jour de l'avant-saison, sinon calendrier du club ; à l'intersaison, le plus
// tardif du club et des sélections), lu dans la carrière.
const jourDuJeu = jeu => lire(jeu, 'new Date(CDReprise.today(S)*864e5).toISOString().slice(0,10)');
const OUVERTURE = '2027-08-16';
const depart = path.join(racine, 'depart');

// Saison 1 close (résultats synthétiques), sélections menées d'un coup jusqu'à l'ouverture de la saison suivante : état
// du jeu réel au moment où le bouton « Nouvelle saison » apparaît. Sauvegardé, puis copié pour chaque cas.
test('Monde club 7 : « Nouvelle saison » ne fait jamais reculer la date ; sauvegarde rechargée à l’identique', { timeout: 600000 }, () => {
  const dossier = path.join(racine, 'partie');
  const jeu = ouvrir({ ...options, dataDir: dossier });
  let vu;
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 7, start: 'premiers-clubs' }));
    jeu.bridge.vm.run('CDPreseason.open(S);CDReprise.handover(S)');
    preparerFin(jeu);
    assert.equal(lire(jeu, 'CDWorldCareer.nextOpening(S)'), OUVERTURE);
    jeu.bridge.vm.run('nativeNationalTo(' + JSON.stringify(OUVERTURE) + ')');
    assert.equal(jourDuJeu(jeu), OUVERTURE);
    jeu.call('save');
    copier(dossier, depart);
    let model = jeu.call('next_season', { confirmed: true });
    assert.equal(model.meta.season, 2);
    assert.equal(jourDuJeu(jeu), OUVERTURE, 'pas de recul au clic');
    assert.equal(lire(jeu, 'S.national.career.date'), OUVERTURE, 'sélections au jour du club');
    let precedent = OUVERTURE;
    for (let i = 0; i < 3; i++) {
      jeu.regler(model);
      model = jeu.call('advance_day', { fromDate: precedent });
      const jour = jourDuJeu(jeu);
      assert.ok(jour > precedent, `recul : ${precedent} -> ${jour}`);
      assert.equal(lire(jeu, 'S.national.career.date'), jour, 'sélections au jour du club, ' + jour);
      precedent = jour;
    }
    const amicaux = lire(jeu, 'S.reprise.amicaux?.matchs ?? []');
    for (const m of amicaux) if (m.date < precedent) assert.ok(m.r, `amical du ${m.date} passé sans être disputé`);
    jeu.bridge.vm.run('validateCareer(S)');
    jeu.call('save');
    vu = { jour: precedent, amicaux };
  } finally { jeu.fermer(); }
  const jeu2 = ouvrir({ ...options, dataDir: dossier });
  try {
    jeu2.call('snapshot');
    assert.equal(jourDuJeu(jeu2), vu.jour);
    assert.equal(lire(jeu2, 'S.national.career.date'), vu.jour);
    assert.deepEqual(lire(jeu2, 'S.reprise.amicaux?.matchs ?? []'), vu.amicaux);
  } finally { jeu2.fermer(); }
});

// Ligne next_season d'avant le correctif (sans `eteSansRecul`), rejouée : été repris à la reprise du club, comme avant.
test('Monde club 7 : ligne next_season sans la marque, ancienne règle', { timeout: 300000 }, () => {
  const dossier = path.join(racine, 'ancienne-regle');
  copier(depart, dossier);
  const jeu = ouvrir({ ...options, dataDir: dossier });
  try {
    jeu.call('snapshot');
    assert.equal(jourDuJeu(jeu), OUVERTURE);
    jeu.bridge.vm.run('globalThis.nativeAncienEteRecul=true');
    jeu.call('next_season', { confirmed: true });
    jeu.bridge.vm.run('delete globalThis.nativeAncienEteRecul');
    assert.equal(jourDuJeu(jeu), '2027-07-12', 'ancienne règle : été repris à la reprise du club');
    assert.equal(lire(jeu, 'CDPreseason.pending(S)?.today ?? null'), '2027-07-12');
  } finally { jeu.fermer(); }
});
