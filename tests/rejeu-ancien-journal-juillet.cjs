'use strict';
// Rejeu d'un ANCIEN journal (mouvements du 1er juillet, 15/12/2026) : base figée écrite par le moteur de main
// (tests/fixtures/journal-juillet-main-*.json.br, scripts/generer-journal-juillet-main.cjs) : Castres, vente / achat / pré-contrat /
// prêt posés au début, sauvegarde complète à la semaine 42, puis la fin de saison jouée (le 1er juillet est franchi). Le disque
// coupé après la fin de saison contient la sauvegarde et un journal SANS la marque `juillet`.
//  1. le journal se rejoue sur cette branche à l'identique : même empreinte (effectifs, salaires, contrats, caisses, accords,
//     prêts, pré-contrats, grand livre, graine) que la carrière continue de main. Il couvre les changements que le drapeau
//     `nativeAncienJuillet` ne protège pas : `joinedSeason>=S.season` (club-directions, club-transfers), le retour des prêtés
//     (`retours`/`finSaison` de prets-pros) et les salaires du directeur sportif (`dsContratsSalairesAppliquer`) ;
//  2. le joueur vendu est encore au club à la fin de saison (comme sur main) ; la bascule ensuite le règle ;
//  3. de cet état, « Saison suivante » sur la branche donne l'empreinte de main après sa bascule (retours de prêt, salaires du
//     directeur sportif, arrivées) : couvre `retours`/`finSaison` et `dsContratsSalairesAppliquer` ;
//  4. un journal mêlé (lignes de main puis lignes de cette version, marquées `juillet`) : le mouvement a lieu à la première avance.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test, after } = require('node:test');
const E = require('./helpers/effets-simules.cjs');
const J = require('./helpers/mouvements-juillet.cjs');

const fichier = fs.readdirSync(path.join(__dirname, 'fixtures')).find(f => /^journal-juillet-main-.*\.json\.br$/.test(f));
const base = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', fichier))).toString('utf8'));
let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

test('Ancien journal de main rejoué à l’identique sur la branche (1er juillet franchi sans la marque)', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-juillet-'));
  const partie = path.join(racine, 'partie');
  fs.mkdirSync(E.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(E.profil(partie), f), t);
  const lignes = E.lignes(partie).slice(1);
  assert.equal(lignes.length, base.lignes);
  assert.equal(lignes.filter(l => l.juillet !== undefined).length, 0, 'lignes de main sans marque');
  const jeu = E.ouvrir(partie, { hebdomadaire: true, savePolicy: 'mois' });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [base.lignes, base.lignes, false], notice.text);
    const fin = J.empreinte(jeu);
    assert.deepEqual(fin, base.continu, '1. journal de main rejoué à l’identique (effectifs, argent, accords, prêts, graine)');
    // 2. Le 1er juillet est passé sans rien déplacer : le vendu est encore là.
    if (base.pose.vente) assert.equal(jeu.bridge.vm.run(`club().players.some(p=>p.id===${JSON.stringify(base.pose.vente.id)})`), true, '2. vendu encore au club après le 1er juillet (ancien rejeu)');
    // 4. Journal mêlé : une nouvelle commande de cette version (marquée) rattrape le mouvement dû.
    assert.equal(jeu.bridge.vm.run('typeof calJuilletObserver'), 'function');
    assert.equal(jeu.bridge.vm.run('calJuilletObserver()'), true, '4. rattrapage du 1er juillet par le nouveau moteur');
    if (base.pose.vente) assert.equal(jeu.bridge.vm.run(`club().players.some(p=>p.id===${JSON.stringify(base.pose.vente.id)})`), false, '4. vendu parti après le rattrapage');
    J.controler(jeu, 'après rattrapage');
  } finally { jeu.bridge.close(); }
});

test('Ancien journal de main puis « Saison suivante » sur la branche : même état que main après la bascule', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-juillet2-'));
  const partie = path.join(racine, 'partie');
  fs.mkdirSync(E.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(E.profil(partie), f), t);
  const jeu = E.ouvrir(partie, { hebdomadaire: true, savePolicy: 'mois' });
  try {
    const modele = jeu.regler(jeu.call('snapshot'));
    assert.equal(modele.meta.phase, 'ended');
    // La bascule du nouveau moteur sur la carrière d'un ancien journal (le 1er juillet n'a rien déplacé) règle tout comme main :
    // retours de prêt, salaires du directeur sportif, arrivées, ventes.
    J.basculeReglesDeLaBase(jeu, () => jeu.regler(jeu.call('next_season', { confirmed: true })));
    assert.deepEqual(J.empreinte(jeu), base.continu2, '3. bascule identique à celle de main (prêts, salaires, effectifs, argent)');
  } finally { jeu.bridge.close(); }
});
