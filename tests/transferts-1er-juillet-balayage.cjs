'use strict';
// Balayage de séquences courtes autour du 1er juillet (15/12/2026) : clubs et graines variés, gestes tirés au hasard (vente,
// achat, pré-contrat, prêt, libre signé), la fin de saison est jouée (28 juin → 5 juillet), puis la bascule. Une séquence sur deux est
// exportée puis réimportée avant la fin de saison et après le 1er juillet. Contrôles à chaque étape : validation de sauvegarde (validateCareer), aucun joueur dans deux effectifs, masse de Finances = effectif × 52, mouvements annoncés faits après le 1er juillet
// (vendu parti, acheté et pré-contrat arrivés, prêté revenu), et rien de refait à la bascule.
// Variables : BALAYAGE_N (défaut 60), BALAYAGE_DEBUT (défaut 0), BALAYAGE_PAS / BALAYAGE_RESTE pour partager entre processus.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');
const J = require('./helpers/mouvements-juillet.cjs');

const N = Number(process.env.BALAYAGE_N || 60), DEBUT = Number(process.env.BALAYAGE_DEBUT || 0);
const PAS = Number(process.env.BALAYAGE_PAS || 1), RESTE = Number(process.env.BALAYAGE_RESTE || 0);
// Clubs français de l'élite (prêts possibles) ; graines variées.
const CLUBS = [9, 7, 1, 2, 3, 4, 5, 6, 8, 10];
const GESTES = ['vente', 'achat', 'precontrat', 'pret', 'libre'];
const prng = graine => { let x = (graine * 2654435761) >>> 0 || 1; return () => { x ^= x << 13; x >>>= 0; x ^= x >>> 17; x ^= x << 5; x >>>= 0; return x / 4294967296; }; };

function sequence(i) {
  const hasard = prng(i + 1000), club = CLUBS[Math.floor(hasard() * CLUBS.length)], graine = 100 + i;
  const gestes = GESTES.filter(() => hasard() < 0.6), rechargement = i % 2 === 1;
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-balayage-'));
  const options = { hebdomadaire: true, simulation: true, testVm: true, dataDir, seed: graine };
  let jeu = ouvrir(options);
  const etiquette = '#' + i + ' club ' + club + ' graine ' + graine + ' gestes ' + gestes.join('+') + (rechargement ? ' +rechargement' : '');
  try {
    creer(jeu, club);
    const pose = J.poser(jeu, gestes);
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
    return { etiquette, ok: true, sha: sha.sha.slice(0, 8) };
  } finally { try { jeu.fermer(); } catch (e) { /* fermé */ } fs.rmSync(dataDir, { recursive: true, force: true }); }
}

test('Balayage du 1er juillet : ' + N + ' séquences aléatoires', { timeout: 6 * 3600 * 1000 }, () => {
  const echecs = [];
  let faites = 0;
  for (let i = DEBUT; i < DEBUT + N; i++) {
    if (i % PAS !== RESTE) continue;
    try { const r = sequence(i); faites++; console.log('# ok ' + r.etiquette); }
    catch (e) { echecs.push('#' + i + ' ' + e.message.split('\n')[0]); console.log('# ECHEC #' + i + ' ' + e.message.split('\n')[0]); }
  }
  console.log('# ' + faites + ' séquences sans écart, ' + echecs.length + ' échec(s)');
  assert.deepEqual(echecs, []);
});
