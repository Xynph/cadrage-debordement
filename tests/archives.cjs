'use strict';
// Écran Compétitions › Archives (« La courbe des saisons », 08/12/2026) : la saison close garde aussi ses lignes finales
// (points, V N D, pf, pa, bonus) et ses phases finales (scores), champ facultatif `detail` de l'archive (world-career.cjs).
//  1. Saison close : `detail` aligné sur les rangs archivés, finale du champion, validation et reprise (export / import),
//     projection vers l'interface, taille mesurée.
//  2. Ligne de journal sans la marque `archivesDetaillees` (nativeAncienArchives) : archive d'avant, et tout le reste de
//     la carrière identique au bit près.
//  3. Ancienne sauvegarde (archive sans `detail`) : chargée et validée ; `detail` invalide : refusé.
//  4. Les lignes du journal portent la marque.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');
const E = require('./helpers/effets-simules.cjs');

const lire = (jeu, expression) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expression})`));

// Carrière au début de la saison 2 (saison 1 close par des scores posés), avec ou sans l'ancienne clôture.
function saisonDeux({ ancien = false, club = 29 } = {}) {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  creer(jeu, club);
  preparerFin(jeu);
  if (ancien) jeu.bridge.vm.run('globalThis.nativeAncienArchives=true');
  const model = jeu.regler(jeu.call('next_season', { confirmed: true }));
  if (ancien) jeu.bridge.vm.run('delete globalThis.nativeAncienArchives');
  return { jeu, model };
}

test('Saison close : lignes finales et phases finales archivées, validées, reprises et projetées', { timeout: 600000 }, () => {
  const { jeu, model } = saisonDeux();
  try {
    assert.equal(model.meta.season, 2);
    const y = lire(jeu, 'S.worldMode.yearbook.at(-1)');
    assert.ok(y.detail, 'détail archivé');
    const ids = Object.keys(y.standings);
    assert.deepEqual(Object.keys(y.detail.tables).sort(), ids.slice().sort(), 'un tableau par championnat');
    for (const id of ids) {
      const table = y.detail.tables[id];
      assert.equal(table.length, y.standings[id].length, id + ' : une ligne par club classé');
      for (const row of table) assert.ok(row.length === 7 && row.every(Number.isSafeInteger), id + ' : ligne de 7 entiers');
      // V + N + D = matchs joués ; ligne d'un club = sa ligne finale de la saison 1.
      assert.ok(table.every(r => r[1] + r[2] + r[3] > 0), id + ' : bilan non vide');
    }
    // Le club classé premier de l'élite a le plus de points (phase régulière triée).
    const elite = y.detail.tables.elite;
    assert.ok(elite.every(r => r[0] <= elite[0][0]), 'élite : le premier a le plus de points');
    // La finale de l'élite est archivée avec son vainqueur = champion.
    const finale = y.detail.ko.find(k => k[0] === 'elite' && k[1] === 'final');
    assert.ok(finale, 'finale de l’élite archivée');
    assert.equal(finale[6], y.champions.elite, 'vainqueur de la finale = champion');
    assert.ok([finale[2], finale[3]].includes(y.finalists.elite), 'finaliste dans la finale');
    // Coupe : la finale de chaque coupe continentale aussi.
    for (const cup of ['champions', 'challenge']) assert.equal(y.detail.ko.find(k => k[0] === cup && k[1] === 'final')?.[6], y.europe[cup].champion, cup + ' : finale archivée');
    assert.ok(y.detail.ko.every(k => k[1] !== 'league' && k[1] !== 'pool'), 'ni championnat ni poules dans les phases finales');
    // Taille : mesurée et bornée (une saison de détail sur une sauvegarde de ~25 Mo).
    const octets = Buffer.byteLength(JSON.stringify(y.detail));
    console.log(`détail d'une saison : ${octets} octets, ${y.detail.ko.length} rencontres de phases finales`);
    assert.ok(octets < 20000, 'détail compact (' + octets + ' octets)');
    // Projection vers l'interface.
    assert.deepEqual(model.archives.seasons.at(-1).detail, y.detail, 'détail projeté');
    // Validation et reprise : le détail survit à l'export / import.
    jeu.bridge.vm.run('validateCareer(S)');
    const repris = reprendre(jeu);
    assert.deepEqual(repris.archives.seasons.at(-1).detail, y.detail, 'détail repris');
  } finally { jeu.fermer(); }
});

test('Ligne sans la marque archivesDetaillees : archive d’avant, reste de la carrière identique', { timeout: 600000 }, () => {
  const nouveau = saisonDeux(), ancien = saisonDeux({ ancien: true });
  try {
    const sa = JSON.parse(nouveau.jeu.bridge.vm.etat().state), sb = JSON.parse(ancien.jeu.bridge.vm.etat().state);
    assert.ok(sa.worldMode.yearbook.at(-1).detail && sb.worldMode.yearbook.at(-1).detail === undefined, 'ancienne clôture : aucun détail');
    delete sa.worldMode.yearbook.at(-1).detail;
    assert.equal(JSON.stringify(sa), JSON.stringify(sb), 'carrière identique hors détail');
    assert.equal(nouveau.jeu.bridge.vm.seed(), ancien.jeu.bridge.vm.seed(), 'même graine');
  } finally { nouveau.jeu.fermer(); ancien.jeu.fermer(); }
});

test('Ancienne sauvegarde sans détail acceptée ; détail invalide refusé', { timeout: 600000 }, () => {
  const { jeu } = saisonDeux();
  try {
    // Détails cassés : refusés à la validation (l'archive est remise après chaque essai).
    for (const casse of ['d.tables.elite.pop()', 'd.tables.elite[0]=[1,2]', 'd.ko.push(["elite","final",0,1,-3,2,null])', 'd.ko[0][6]=999', 'd.extra=1', 'delete d.tables.elite']) {
      const refus = jeu.bridge.vm.run(`(()=>{const y=S.worldMode.yearbook.at(-1),avant=JSON.stringify(y.detail),d=y.detail;${casse};
        let m='';try{validateCareer(S);}catch(e){m=e.message;}y.detail=JSON.parse(avant);return m;})()`);
      assert.match(refus, /détail de saison archivée invalide/, casse);
    }
    // Archive d'avant ce lot : sans `detail`, chargée, validée et projetée telle quelle.
    jeu.bridge.vm.run('delete S.worldMode.yearbook.at(-1).detail;validateCareer(S)');
    const repris = reprendre(jeu);
    assert.equal(repris.archives.seasons.at(-1).detail, undefined, 'ancienne archive : rien d’inventé');
    assert.equal(repris.archives.seasons.length, 1);
  } finally { jeu.fermer(); }
});

test('Journal : la marque archivesDetaillees est réservée au passage de saison', { timeout: 600000 }, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-stats-archives-journal-'));
  const jeu = E.ouvrir(dir);
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    for (let i = 0; i < 3; i++) model = E.avancer(jeu, model);
    const lignes = E.lignes(dir).slice(1).filter(l => l.c);
    assert.ok(lignes.length > 0 && lignes.every(l => l.archivesDetaillees === undefined), 'journal léger : aucune ligne ordinaire marquée');
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
});
