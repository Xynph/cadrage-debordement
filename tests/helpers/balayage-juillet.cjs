'use strict';
// Balayage de séquences courtes autour du 1er juillet (15/12/2026) : clubs et graines variés, gestes tirés au hasard (vente,
// achat, pré-contrat, prêt, libre signé), la fin de saison est jouée (28 juin → 5 juillet), puis la bascule. Une séquence sur deux est
// exportée puis réimportée avant la fin de saison et après le 1er juillet. Contrôles à chaque étape : validation de sauvegarde (validateCareer), aucun joueur dans deux effectifs, masse de Finances = effectif × 52, mouvements annoncés faits après le 1er juillet
// (vendu parti, acheté et pré-contrat arrivés, prêté revenu), et rien de refait à la bascule.
// Découpage en tranches (2 séquences chacune, pour rester sous 500 s en CI (délai 900 s)) : tests/transferts-1er-juillet-balayage-K.cjs lance les séquences
// i ≡ K-1 (mod 16) parmi les 32 premières graines ; chaque tranche a ses propres seuils (≥ 3 gestes acceptés par séquence, ≥ 70 % des gestes acceptés,
// chaque type de geste accepté au moins une fois). BALAYAGE_N (défaut 32) et BALAYAGE_DEBUT permettent de balayer d'autres graines à la main.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./carriere-monde.cjs');
const { preparerFin, reprendre } = require('./fin-de-saison-monde.cjs');
const J = require('./mouvements-juillet.cjs');

// Clubs français de l'élite (prêts possibles) ; graines variées.
const CLUBS = [9, 7, 1, 2, 3, 4, 5, 6, 8, 10];
const GESTES = ['vente', 'achat', 'precontrat', 'pret', 'libre'];
const prng = graine => { let x = (graine * 2654435761) >>> 0 || 1; return () => { x ^= x << 13; x >>>= 0; x ^= x >>> 17; x ^= x << 5; x >>>= 0; return x / 4294967296; }; };

function sequence(i) {
  const hasard = prng(i + 1000), club = CLUBS[Math.floor(hasard() * CLUBS.length)], graine = i || 60000;
  // Au moins 4 gestes tentés sur 5 (ordre tiré au hasard), pour que chaque séquence ait de quoi vérifier.
  const gestes = GESTES.map(g => [hasard(), g]).sort().map(x => x[1]).slice(0, 4 + Math.floor(hasard() * 2)), rechargement = i % 2 === 1;
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-balayage-'));
  const options = { hebdomadaire: true, simulation: true, testVm: true, dataDir, seed: graine };
  let jeu = ouvrir(options);
  const etiquette = '#' + i + ' club ' + club + ' graine ' + graine + ' gestes ' + gestes.join('+') + (rechargement ? ' +rechargement' : '');
  try {
    creer(jeu, club);
    const pose = J.poser(jeu, gestes);
    assert.ok(pose.acceptes.length >= 3, etiquette + ' : seulement ' + pose.acceptes.length + ' geste(s) accepté(s) (' + pose.acceptes.join('+') + ') sur ' + gestes.join('+'));
    // Quelques semaines jouées pour que les accords vivent un peu avant la fin de saison.
    for (let k = 0; k < 2; k++) J.semaine(jeu);
    J.controler(jeu, etiquette + ' début');
    preparerFin(jeu, { derniereSemaine: true });
    jeu.bridge.vm.run('validateCareer(S)');
    // Rechargement : export puis import de la carrière (même chemin que la sauvegarde du jeu, validation complète).
    if (rechargement) reprendre(jeu);
    const L = J.lire(jeu);
    const present = id => L(`club().players.some(p=>p.id==='${id}')`);
    const avant = { vendu: pose.vente && present(pose.vente.id), achete: pose.achat && present(pose.achat.id), pre: pose.precontrat && present(pose.precontrat.id) };
    assert.ok(!pose.achat || !avant.achete, etiquette + ' : acheté déjà là avant le 1er juillet');
    assert.ok(!pose.precontrat || !avant.pre, etiquette + ' : pré-contrat déjà là avant le 1er juillet');
    J.semaine(jeu);
    assert.ok(L('CDWorldCareer.calendarToday(S)') > (2026 + L('S.season')) + '-07-01', etiquette + ' : 1er juillet franchi');
    const c1 = J.controler(jeu, etiquette + ' après le 1er juillet');
    if (pose.vente) assert.equal(present(pose.vente.id), false, etiquette + ' : vendu encore là');
    if (pose.achat) assert.equal(present(pose.achat.id), true, etiquette + ' : acheté absent');
    if (pose.precontrat) assert.equal(present(pose.precontrat.id), true, etiquette + ' : pré-contrat absent');
    if (pose.pret) assert.equal(L(`S.pretsPros.prets.find(l=>l.joueur==='${pose.pret.id}').statut`), 'termine', etiquette + ' : prêt non terminé');
    assert.equal(c1.ecart, 0, etiquette + ' : masse de Finances après le 1er juillet (' + c1.annuelle + ' ≠ ' + c1.masse * 52 + ')');
    const sha = J.empreinte(jeu);
    jeu.bridge.vm.run('validateCareer(S)');
    if (rechargement) { reprendre(jeu); assert.deepEqual(J.empreinte(jeu), sha, etiquette + ' : état changé par le rechargement'); }
    // La bascule ne refait rien : mêmes joueurs aux mêmes endroits pour ceux qui ont bougé.
    jeu.bridge.vm.run('settleContracts()');
    for (const k of ['achat', 'precontrat']) if (pose[k]) assert.equal(present(pose[k].id), true, etiquette + ' : ' + k + ' reparti à la bascule');
    if (pose.vente) assert.equal(present(pose.vente.id), false, etiquette + ' : vendu revenu à la bascule');
    J.controler(jeu, etiquette + ' bascule');
    return { etiquette, ok: true, tentes: pose.tentes, acceptes: pose.acceptes, sha: sha.sha.slice(0, 8) };
  } finally { try { jeu.fermer(); } catch (e) { /* fermé */ } fs.rmSync(dataDir, { recursive: true, force: true }); }
}

function lancer(tranche, tranches) {
  const N = Number(process.env.BALAYAGE_N || 32), DEBUT = Number(process.env.BALAYAGE_DEBUT || 0);
  test('Balayage du 1er juillet, tranche ' + tranche + '/' + tranches, { timeout: 1500000 }, () => {
    const echecs = [], T = Object.fromEntries(GESTES.map(g => [g, [0, 0]]));
    let faites = 0;
    for (let i = DEBUT; i < DEBUT + N; i++) {
      if (i % tranches !== tranche - 1) continue;
      try { const r = sequence(i); faites++; for (const g of r.tentes) T[g][0]++; for (const g of r.acceptes) T[g][1]++; console.log('# ok ' + r.etiquette); }
      catch (e) { echecs.push('#' + i + ' ' + e.message.split('\n')[0]); console.log('# ECHEC #' + i + ' ' + e.message.split('\n')[0]); }
    }
    const tot = Object.values(T).reduce((a, [t, o]) => [a[0] + t, a[1] + o], [0, 0]);
    console.log('# ' + faites + ' séquences sans écart, ' + echecs.length + ' échec(s)');
    console.log('# gestes tentés/acceptés : ' + GESTES.map(g => g + ' ' + T[g][1] + '/' + T[g][0]).join(', ') + ' ; total ' + tot[1] + '/' + tot[0]);
    assert.deepEqual(echecs, []);
    assert.ok(faites >= 1, 'aucune séquence dans cette tranche');
    assert.ok(tot[1] >= 0.7 * tot[0], 'moins de 70 % des gestes acceptés : ' + tot[1] + '/' + tot[0]);
    for (const g of GESTES) assert.ok(T[g][1] >= 1, 'geste jamais accepté dans la tranche : ' + g);
  });
}

module.exports = { lancer };
