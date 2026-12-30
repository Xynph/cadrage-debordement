'use strict';
// Courrier « Il y a un an » (19/12/2026) : un fait réel de la mémoire du club (saison précédente, à quelques semaines près),
// une fois par mois au plus, jamais deux fois le même, rien sans historique, rien pour un journal d'avant la marque
// `souvenirAnnee`. Carrière Monde (club 32) ; la mémoire est posée à la main, la réception est celle du moteur.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const DAY = 86400000, plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * DAY).toISOString().slice(0, 10);

function ouvrirCarriere() {
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  // Lettre d'avant la mémoire longue (30/12/2026, tests/memoire-longue.cjs) : règle des journaux sans sa marque.
  run("globalThis.nativeAncienMemoireLongue=true;''");
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 32, start: 'veille' }));
  // Une saison de plus au compteur : la saison « précédente » existe. Première réception : mémoire seule, aucun courrier.
  run("S.season=2;S.clubMail=null;nativeSystems.domain('clubMail').observe();''");
  const jour = json('S.clubMail.last');
  const souvenirs = () => json('(S.clubMail.mails||[]).filter(m=>m.type==="souvenir")');
  const projetes = () => json("nativeSystems.domain('clubMail').project().mails.filter(m=>m.type==='souvenir')");
  const recevoir = (d, semaine) => run(`S.worldMode.week=${semaine};nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(d)});''`);
  return { jeu, run, json, jour, souvenirs, projetes, recevoir };
}

test('Il y a un an : aucun courrier sans historique', { timeout: 900000 }, () => {
  const { jeu, run, jour, souvenirs, recevoir } = ouvrirCarriere();
  try {
    for (let i = 0; i < 6; i++) recevoir(plus(jour, 31 * (i + 1)), 8 + i);
    assert.equal(souvenirs().length, 0, 'mémoire vide : rien');
    // Mémoire présente mais fait d'une autre époque (saison d'il y a deux ans, semaine éloignée) : rien non plus.
    run(`S.memoireClub={version:1,saisons:[{saison:1,club:S.club,bilan:[1,0,0],pour:40,contre:5,largeVictoire:{pour:40,contre:5,adversaire:S.club===0?1:0,semaine:30},affluence:null,capitaine:null,joueurs:[]}]};''`);
    recevoir(plus(jour, 300), 10);
    assert.equal(souvenirs().length, 0, 'fait trop loin de la semaine actuelle');
    assert.equal(run('S.clubMail.memo.souvenirs===undefined'), true, 'aucune trace écrite');
  } finally { jeu.fermer(); }
});

test('Il y a un an : le bon souvenir, une fois par mois, jamais deux fois le même, lien vers la fiche ou l’Histoire', { timeout: 900000 }, () => {
  const { jeu, run, json, jour, souvenirs, projetes, recevoir } = ouvrirCarriere();
  try {
    const [jeune, autre] = json('S.clubs[S.club].players.slice(18,20).map(p=>String(p.id))');
    const adv = json('S.club===0?1:0'), nomAdv = json(`S.clubs[${adv}].name`), nomJeune = json(`S.clubs[S.club].players.find(p=>String(p.id)===${JSON.stringify(jeune)}).name`);
    run(`S.memoireClub={version:1,saisons:[{saison:1,club:S.club,bilan:[10,0,5],pour:300,contre:200,largeVictoire:{pour:45,contre:7,adversaire:${adv},semaine:10},affluence:null,capitaine:null,joueurs:[]}]};
      S.memoireJoueurs={version:1,debut:null,courant:null,fiches:{zz1:['Aurélien Faux','Pilier',33,null,null,null]},mouvements:[[1,S.club,-1,'zz1',11,null,70,'retraite',null]],
       saisons:[{saison:1,club:S.club,matchs:20,joueurs:[['zz1',1400,70]]}],frais:[],grand:[],
       debuts:[[${JSON.stringify(jeune)},3,1,9,63,24,10,${adv},60,S.club],[${JSON.stringify(jeune)},1,1,10,null,20,10,${adv},60,S.club],[${JSON.stringify(autre)},2,1,12,null,17,10,${adv},60,S.club]],suivi:{[S.club]:1}};''`);
    // Semaine 11 : un essai de débutant (le plus fort), puis rien avant un mois.
    recevoir(plus(jour, 40), 11);
    let l = souvenirs();
    assert.equal(l.length, 1, 'un seul souvenir');
    assert.equal(l[0].player, jeune);
    assert.equal(l[0].status, 'info');
    recevoir(plus(jour, 41), 11);
    recevoir(plus(jour, 55), 11);
    assert.equal(souvenirs().length, 1, 'pas avant un mois');
    let p = projetes()[0];
    assert.match(p.sujet + p.corps, new RegExp(nomJeune.split(' ').pop()), 'nomme le joueur');
    assert.match(p.corps, /63e minute/, 'minute réelle de l’essai');
    assert.equal(p.ecran, 'parcours', 'lien vers la fiche d’un joueur du club');
    assert.equal(p.joueur, jeune);
    assert.ok(!/\{/.test(p.sujet + p.corps));
    // Un mois plus tard : la plus large victoire.
    recevoir(plus(jour, 70), 11);
    l = souvenirs();
    assert.equal(l.length, 2);
    p = projetes()[0];
    assert.ok(/45-7/.test(p.sujet + p.corps) && (p.sujet + p.corps).includes(nomAdv), 'score et adversaire réels : ' + p.sujet + ' / ' + p.corps);
    assert.equal(p.ecran, 'histoire', 'lien vers l’Histoire du club');
    // Puis la titularisation, le départ du cadre : chacun une fois, dans l'ordre de la mémoire, jamais deux fois le même.
    recevoir(plus(jour, 100), 11);
    recevoir(plus(jour, 130), 11);
    recevoir(plus(jour, 160), 11);
    recevoir(plus(jour, 190), 11);
    l = souvenirs();
    const cles = json('S.clubMail.memo.souvenirs');
    assert.equal(new Set(cles).size, cles.length, 'jamais deux fois le même : ' + cles.join(','));
    assert.deepEqual(cles, ['d:' + jeune + ':3', 'v:1', 'd:' + autre + ':2', 'p:zz1', 'd:' + jeune + ':1'], 'ordre de force, un par mois');
    assert.equal(l.length, 5);
    const depart = projetes().find(m => m.joueur === 'zz1');
    assert.equal(depart.ecran, 'histoire', 'joueur parti : lien vers l’Histoire');
    assert.ok(depart.corps.includes('raccroché') && /Faux/.test(depart.sujet + depart.corps));
    // Les clés d'envoi purgées au bout de 150 jours : le souvenir ne revient pas.
    run('S.clubMail.sent={};\'\'');
    recevoir(plus(jour, 400), 11);
    recevoir(plus(jour, 440), 11);
    assert.equal(souvenirs().length, 5, 'jamais deux fois le même, même sans trace d’envoi');
    assert.equal(run("nativeSystems.domain('clubMail').validate(S)"), true);
  } finally { jeu.fermer(); }
});

test('Il y a un an : journal d’avant la marque — aucun souvenir, rien d’écrit', { timeout: 900000 }, () => {
  const { jeu, run, json, jour, souvenirs, recevoir } = ouvrirCarriere();
  try {
    const adv = json('S.club===0?1:0');
    run(`S.memoireClub={version:1,saisons:[{saison:1,club:S.club,bilan:[10,0,5],pour:300,contre:200,largeVictoire:{pour:45,contre:7,adversaire:${adv},semaine:10},affluence:null,capitaine:null,joueurs:[]}]};''`);
    run("globalThis.nativeAncienSouvenir=true;''");
    recevoir(plus(jour, 40), 10);
    recevoir(plus(jour, 80), 10);
    assert.equal(souvenirs().length, 0, 'ancien journal : rien');
    assert.equal(run('S.clubMail.memo.souvenirs===undefined'), true);
    run("delete globalThis.nativeAncienSouvenir;''");
    recevoir(plus(jour, 120), 10);
    assert.equal(souvenirs().length, 1, 'avec la marque : le souvenir est écrit');
  } finally { jeu.fermer(); }
});
