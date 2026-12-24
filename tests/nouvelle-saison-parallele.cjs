'use strict';
// « Nouvelle saison » et l'été des sélections (14/12/2026, décision de Léo) : le bouton s'ouvre le jour de la reprise du club
// (12/07 en Élite, 19/07 si la reprise est décalée) et la sélection continue son été en parallèle, au même jour que le club.
// Ni retour en arrière (avant : clic au 16/08, jeu ramené au 12/07, intersaison vécue deux fois), ni été de club perdu
// (amicaux jouables), Monde seulement. Club 7, sans poste de sélectionneur :
//   1. reprise du 12/07 : l'intersaison s'arrête ce jour-là, le clic garde la date, l'été se vit jour par jour jusqu'au 16/08,
//      une partie rechargée en cours d'été reprend à l'identique ;
//   2. reprise décalée au 19/07 par le manager : le bouton s'ouvre ce jour-là ;
//   3. ligne de journal d'avant (sans la marque `repriseOuvre`) : ancienne règle, bouton au 16/08, été repris à la reprise,
//      sélections datées de l'ouverture, comme avant (rejeu des anciens journaux).
// Une seule fin de saison, sauvegardée puis copiée pour chaque cas.
// Voir aussi nouvelle-saison-parallele-double-poste.cjs (match de sélection) et nouvelle-saison-parallele-limites.cjs (club 30).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { OUVERTURE, lire, jourDuJeu, dateNationale, amicauxJoues, finDeSaison, saison } = require('./helpers/nouvelle-saison-parallele.cjs');

const options = { testVm: true, journal: true, savePolicy: 'mois', mandatoryPress: false, leanModel: true };
const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-saison-parallele-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
// Copie d'une partie sauvegardée (sans le verrou du jeu ouvert).
const copier = (de, vers) => fs.cpSync(de, vers, { recursive: true, filter: f => !/verrou|lock/i.test(path.basename(f)) });
const depart = path.join(racine, 'depart');
let copies = 0;
// Partie ouverte sur la fin de saison 1 (club 7, sélections au jour du club) : la fin de saison est préparée une seule fois.
function ouvrirFin() {
  const dossier = path.join(racine, 'partie-' + copies++);
  if (!fs.existsSync(depart)) {
    const jeu = ouvrir({ ...options, dataDir: dossier });
    try {
      finDeSaison(jeu, 7);
      jeu.call('save');
    } finally { jeu.fermer(); }
    copier(dossier, depart);
  } else copier(depart, dossier);
  const jeu = ouvrir({ ...options, dataDir: dossier });
  return { jeu, dossier, model: jeu.regler(jeu.call('snapshot')) };
}

test('Monde club 7 : « Nouvelle saison » au 12/07, été vécu jour par jour, sauvegarde rechargée à l\'identique', { timeout: 600000 }, () => {
  const { jeu, dossier, model } = ouvrirFin();
  const h = { jeu };
  let vu = null;
  try {
    assert.equal(jourDuJeu(h.jeu), '2027-07-05');
    const milieu = m => {
      // Partie rechargée en plein été : mêmes jours, mêmes amicaux, sélections au jour du club.
      h.jeu.call('save');
      vu = { jour: jourDuJeu(h.jeu), nat: dateNationale(h.jeu), amicaux: amicauxJoues(h.jeu), pre: lire(h.jeu, 'S.preseason') };
      h.jeu.fermer();
      h.jeu = ouvrir({ ...options, dataDir: dossier });
      const recharge = h.jeu.regler(h.jeu.call('snapshot'));
      assert.equal(jourDuJeu(h.jeu), vu.jour);
      assert.equal(dateNationale(h.jeu), vu.nat);
      assert.deepEqual(lire(h.jeu, 'S.preseason'), vu.pre);
      assert.deepEqual(amicauxJoues(h.jeu), vu.amicaux);
      return recharge;
    };
    const { vus } = saison(h, model, { reprise: '2027-07-12', milieu });
    assert.ok(vus.includes('2027-07-12') && vus.includes('2027-08-15'), 'tous les jours d\'été vécus');
    assert.ok(vu && vu.jour > '2027-07-12', 'rechargement en cours d\'été');
    // Aucun amical perdu : tous ceux d'avant l'ouverture sont disputés, aucun avant la reprise.
    const amicaux = amicauxJoues(h.jeu).filter(m => m.date < OUVERTURE);
    assert.ok(amicaux.length >= 1, 'amicaux de la préparation');
    for (const m of amicaux) {
      assert.ok(m.r, 'amical du ' + m.date + ' sans score');
      assert.ok(m.date >= '2027-07-12', 'amical avant la reprise : ' + m.date);
    }
  } finally { h.jeu.fermer(); }
});

test('Monde club 7 : reprise décalée au 19/07 par le manager, « Nouvelle saison » s\'ouvre ce jour-là', { timeout: 600000 }, () => {
  const { jeu, model } = ouvrirFin();
  const h = { jeu };
  try {
    h.jeu.bridge.vm.run('nativeSystems.execute(\'reprise_choose\',{date:\'2027-07-19\'})');
    assert.equal(lire(h.jeu, 'CDReprise.project().club.date'), '2027-07-19');
    const { vus } = saison(h, model, { reprise: '2027-07-19', jours: 3 });
    assert.ok(vus.includes('2027-07-18') && vus.includes('2027-07-19'), 'l\'intersaison va jusqu\'au 19/07');
    assert.equal(lire(h.jeu, 'CDReprise.project().club.date'), '2027-07-19', 'reprise décalée conservée dans la saison 2');
  } finally { h.jeu.fermer(); }
});

test('Monde club 7 : ligne de journal sans la marque, ancienne règle (bouton au 16/08, été repris à la reprise)', { timeout: 600000 }, () => {
  const { jeu } = ouvrirFin();
  try {
    jeu.bridge.vm.run('globalThis.nativeAncienRepriseOuvre=true');
    assert.equal(lire(jeu, 'CDReprise.jourOuverture(S)'), null, 'ouverture du calendrier, comme avant');
    assert.throws(() => jeu.call('next_season', { confirmed: true }), /Termine les journées de l’intersaison/);
    jeu.bridge.vm.run('nativeNationalTo(' + JSON.stringify(OUVERTURE) + ')');
    jeu.regler(jeu.call('next_season', { confirmed: true }));
    jeu.bridge.vm.run('delete globalThis.nativeAncienRepriseOuvre');
    assert.equal(jourDuJeu(jeu), '2027-07-12', 'ancienne règle : été repris à la reprise du club');
    assert.equal(lire(jeu, 'S.preseason.calendrierInternational'), null, 'sélections datées de l\'ouverture, sans marque');
  } finally { jeu.fermer(); }
});
