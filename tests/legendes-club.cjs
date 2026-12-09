'use strict';
// Écran Club > Histoire > Légendes (07/12/2026) : données du moteur (`model.legendesClub`, docs/legendes-contrat.md).
//  1. assemblage pur (legendes-club.cjs) : légende d'avant cumulée avec sa carrière, Panthéon (seuils), XV de légende (un
//     joueur par maillot, maillot de repli), titres et capitanats, « Bientôt les adieux » (cadres), scène d'adieux après le
//     dernier match à domicile, inconnues à null ;
//  2. carrière Monde (club 29) : fin de saison, scène d'adieux possible, puis passage de saison : l'effectif de la saison
//     (minutes, Niveau) et les départs de l'intersaison (retraites, fins de contrat) sont gardés, rattachés à la saison
//     écoulée ; l'écran les lit.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const legendes = require('../native/engine/legendes-club.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-legendes-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

const historiques = { version: 1, selections: {}, clubs: { 3: { records: {}, legendes: [
  { id: null, nom: 'Vieux PILIER', nationalite: 'FRA', poste: 'Pilier droit', de: 1990, a: 2002, matchs: 300, essais: 5, points: 25 },
  { id: 'h1', nom: 'Ancien OUVREUR', nationalite: 'ENG', poste: 'Demi d’ouverture', de: 2015, a: null, matchs: 150, essais: 20, points: 1500 },
  { id: null, nom: 'Sans POSTE', nationalite: null, poste: null, de: 1980, a: 1990, matchs: 200, essais: null, points: null },
  { id: null, nom: 'Troisième LIGNE', nationalite: 'FRA', poste: 'Troisième ligne', de: 1995, a: 2005, matchs: 250, essais: 30, points: 150 },
  { id: null, nom: 'Autre HUIT', nationalite: 'NZL', poste: 'Numéro 8', de: 1970, a: 1985, matchs: 400, essais: 60, points: 240 },
] } } };
const releve = {
  club: 3, saison: 4, termine: false, debut: 1,
  effectif: [['h1', 70, 4, null], ['c1', 72, 6, 4], ['c2', 60, 4, null], ['c3', 65, 8, null]],
  fiches: [['h1', 'Ouvreur JEU', 'Demi d’ouverture', 33, 'h1:c2', 2, null], ['c1', 'Pilier CADRE', 'Pilier gauche', 35, null, 2, null],
    ['c2', 'Jeune AILIER', 'Ailier', 22, null, 2, null], ['c3', 'Numéro HUIT', 'Numéro 8', 27, null, 2, null], ['d1', 'Parti CENTRE', 'Centre', 30, null, null, null]],
  saisons: [
    [1, 30, [['c1', 2000, 70], ['c3', 1000, 60], ['d1', 1500, 65], ['h1', 2200, 70]]],
    [2, 30, [['c1', 2100, 71], ['c3', 1200, 62], ['h1', 2000, 70]]],
    [3, 30, [['c1', 2000, 72], ['c3', 1300, 64], ['h1', 100, 70], ['c2', 0, 58]]],
    [4, 20, [['c1', 1500, 72], ['c3', 800, 65], ['c2', 300, 60]]],
  ],
  mouvements: [], partis: [],
  carrieres: [['c1', [[1, 28, 1, 5], [2, 29, 0, 0], [3, 27, 2, 10], [4, 19, 0, 0]]], ['c2', [[4, 4, 1, 5]]], ['h1', []]],
  dernierDomicile: { semaine: 30, adversaire: 7, pour: 31, contre: 17, affluence: 5090, dernier: true, minutes: [['c1', 61], ['c2', 0], ['h1', 80]] },
};
const records = { type: 'club', club: 3, saison: 4, totaux: [['h1', 'Ouvreur JEU', 60, 4, 400, 1, 3], ['c1', 'Pilier CADRE', 103, 3, 15, 1, 4],
  ['c3', 'Numéro HUIT', 90, 12, 60, 1, 4], ['d1', 'Parti CENTRE', 25, 3, 15, 1, 1], ['c2', 'Jeune AILIER', 4, 1, 5, 4, 4]] };
const memoire = { saisons: [{ saison: 1, capitaine: { id: 'c1', nom: 'x' } }, { saison: 2, capitaine: { id: 'c1', nom: 'x' } }, { saison: 3, capitaine: { id: 'h1', nom: 'y' } }] };
const titres = new Map([[2, 1], [3, 1]]);
const nation = id => ({ c1: 'FRA', c3: 'TGA' })[id] ?? null;

test('assemblage : Panthéon, XV de légende, adieux, scène, inconnues à null', () => {
  const m = legendes.build({ releve, records, memoire, historiques, titres, nation, nomClub: id => (id === 7 ? 'Club Sept' : null) });
  assert.deepEqual([m.club, m.saison], [3, '2029-30']);
  const par = nom => m.pantheon.find(x => x.nom === nom);

  // Légende d'avant encore au club : son total grandit, son identité est celle du jeu.
  const h1 = par('Ouvreur JEU');
  assert.deepEqual([h1.id, h1.matchs, h1.essais, h1.points, h1.de, h1.a, h1.periode, h1.titres, h1.capitaine, h1.etat, h1.nation],
    ['h1', 210, 24, 1900, 2015, null, '2015-', 2, 1, 'avecToi', 'ENG']);
  assert.deepEqual(h1.avecToi, { matchs: 60, essais: 4, points: 400, saisons: 3 });
  assert.deepEqual([h1.poste, h1.age, h1.appearanceId], ['Demi d’ouverture', 33, 'h1:c2']);
  // Joueurs de la carrière : seuils du Panthéon.
  const c1 = par('Pilier CADRE');
  assert.deepEqual([c1.matchs, c1.titres, c1.capitaine, c1.de, c1.a, c1.etat, c1.nation], [103, 2, 2, 2026, null, 'avecToi', 'FRA']);
  assert.deepEqual([par('Numéro HUIT').matchs, par('Numéro HUIT').titres], [90, 2], '50 matchs et 2 titres');
  assert.equal(par('Parti CENTRE'), undefined, '25 matchs : pas au Panthéon');
  assert.equal(par('Jeune AILIER'), undefined);
  // Légendes d'avant seules : en gris, inconnues à null.
  const sp = par('Sans POSTE');
  assert.deepEqual([sp.etat, sp.titres, sp.essais, sp.points, sp.avecToi, sp.periode], ['avant', null, null, null, null, '1980-1990']);
  assert.deepEqual(m.pantheon.map(x => x.nom), ['Ouvreur JEU', 'Pilier CADRE', 'Numéro HUIT', 'Autre HUIT', 'Vieux PILIER', 'Troisième LIGNE', 'Sans POSTE'],
    'avec toi d’abord, puis titres et matchs');

  // XV de légende : un joueur par maillot ; le n° 8 passé derrière une légende va en troisième ligne aile.
  assert.deepEqual(m.xv.map(p => p.numero), Array.from({ length: 15 }, (_, i) => i + 1));
  const xv = Object.fromEntries(m.xv.map(p => [p.numero, p.joueur?.nom ?? null]));
  assert.deepEqual(xv, { 1: 'Pilier CADRE', 2: null, 3: 'Vieux PILIER', 4: null, 5: null, 6: 'Troisième LIGNE', 7: 'Numéro HUIT', 8: 'Autre HUIT', 9: null, 10: 'Ouvreur JEU',
    11: null, 12: null, 13: null, 14: null, 15: null });
  assert.equal(m.xv[10].titulaire.id, 'c2', '4 matchs : titulaire du moment, pas une légende');
  assert.deepEqual([m.xv[0].poste, m.xv[9].poste], ['Pilier gauche', 'Demi d’ouverture']);

  // Titulaires du moment : maillots sans légende seulement ; la feuille d'abord, sinon le poste ; jamais deux fois.
  assert.ok(m.xv.every(p => !p.joueur || p.titulaire === undefined), 'pas de titulaire sur une légende');
  const frais = { club: 9, saison: 1, saisons: [[1, 2, [['t2', 80, 50]]]], mouvements: [], partis: [], carrieres: [], dernierDomicile: null,
    effectif: [['t1', 80, 3, null], ['t2', 50, 3, null], ['p1', 70, 3, null], ['n8', 66, 3, null], ['a1', 60, 3, null]],
    fiches: [['t1', 'Talon UN', 'Talonneur', 25, 't1:a', 2, null], ['t2', 'Talon DEUX', 'Talonneur', 22, null, null, 'FRA'], ['p1', 'Pilier UN', 'Pilier', 28, null, null, null],
      ['n8', 'Huit UN', 'Numéro 8', 24, null, null, null], ['a1', 'Ailier UN', 'Ailier', 21, null, null, null]] };
  const noms = x => Object.fromEntries(x.xv.filter(p => p.titulaire).map(p => [p.numero, p.titulaire.id]));
  const sans = legendes.build({ releve: frais, historiques });
  assert.deepEqual(noms(sans), { 1: 'p1', 2: 't2', 8: 'n8', 11: 'a1' }, 'minutes avant le Niveau');
  assert.deepEqual(sans.xv[1].titulaire, { id: 't2', nom: 'Talon DEUX', poste: 'Talonneur', nation: 'FRA', age: 22 });
  const feuille = Array(15).fill(null);
  feuille[1] = 't1'; feuille[13] = 'a1'; feuille[2] = 'inconnu';
  assert.deepEqual(noms(legendes.build({ releve: frais, historiques, feuille })), { 1: 'p1', 2: 't1', 8: 'n8', 14: 'a1' }, 'la feuille d’abord');
  assert.deepEqual([sans.compteurs.xvAvecToi, sans.xv.filter(p => p.joueur).length], [0, 0], 'jamais compté dans le XV');

  // Bientôt les adieux : cadres seulement (le jeune ailier en fin de contrat n'en est pas un).
  assert.deepEqual(m.adieux.map(a => [a.nom, a.motif]), [['Ouvreur JEU', 'finContrat'], ['Pilier CADRE', 'retraite']]);
  assert.deepEqual(m.compteurs, { pantheon: 7, xvAvecToi: 3, adieux: 2 });

  // Scène d'adieux : après le dernier match à domicile.
  const sc = m.scenes.find(s => s.joueur.id === 'c1');
  assert.equal(sc.cle, 'adieux:2029-30:c1');
  assert.equal(sc.rangMatchs, 6);
  assert.deepEqual(sc.saisons.map(s => [s.saison, s.matchs, s.titre]), [['2026-27', 28, false], ['2027-28', 29, true], ['2028-29', 27, true], ['2029-30', 19, false]]);
  assert.deepEqual(sc.match, { pour: 31, contre: 17, adversaire: { id: 7, nom: 'Club Sept' }, affluence: 5090, minutes: 61 });
  assert.equal(m.scenes.length, 2);
  // Encore un match à domicile au calendrier : pas de scène.
  const avant = legendes.build({ releve: { ...releve, dernierDomicile: { ...releve.dernierDomicile, dernier: false } }, records, memoire, historiques, titres });
  assert.deepEqual(avant.scenes, []);
  assert.equal(avant.adieux.length, 2);

  // Rien connu : XV vide, Panthéon des seules légendes d'avant.
  const vide = legendes.build({ releve: { club: 9, saison: 1, effectif: [], fiches: [], saisons: [], mouvements: [], partis: [], carrieres: [], dernierDomicile: null }, historiques });
  assert.ok(vide.xv.every(p => p.joueur === null));
  assert.deepEqual([vide.pantheon, vide.adieux, vide.scenes], [[], [], []]);
  assert.equal(legendes.build({ releve: null }), null);
  // Familles de postes (textes du jeu et des données d'avant carrière).
  assert.deepEqual(['Pilier gauche', 'Pilier', 'Talonneur', 'Deuxième ligne', 'Troisième ligne', 'Numéro 8', 'Demi de mêlée', 'Demi d’ouverture', "Demi d'ouverture", 'Ailier', 'Centre', 'Arrière', null]
    .map(legendes.famille), ['pilierG', 'pilier', 'talonneur', 'deuxieme', 'troisieme', 'huit', 'demi', 'ouvreur', 'ouvreur', 'ailier', 'centre', 'arriere', null]);
});

// Joueur de la carrière seule : [matchs, première saison, dernière saison] pour le club 9, saison 3 en cours.
const carriere = (lignes, { effectif = Object.keys(lignes), legendes: anciennes = [], ...plus } = {}) => ({
  releve: { club: 9, saison: 3, termine: false, debut: 1, effectif: effectif.map(id => [id, 60, 9, null]),
    fiches: Object.keys(lignes).map(id => [id, 'Joueur ' + id, 'Talonneur', 25, null, null, null]),
    saisons: [], mouvements: [], partis: [], carrieres: [], dernierDomicile: null, ...plus },
  records: { type: 'club', club: 9, totaux: Object.entries(lignes).map(([id, [matchs, de, a, points = 0]]) => [id, 'Joueur ' + id, matchs, 0, points, de, a]) },
  historiques: { clubs: { 9: { legendes: anciennes } } },
});

test('XV et Panthéon : un joueur de la carrière n’est une légende qu’à partir de 50 matchs pour le club', () => {
  assert.equal(legendes.LEGENDE_MATCHS, 50);
  for (const [matchs, legende] of [[1, false], [49, false], [50, true]]) {
    const m = legendes.build(carriere({ x: [matchs, 1, 3] }));
    assert.deepEqual([m.xv[1].joueur?.id ?? null, m.xv[1].titulaire?.id ?? null, m.compteurs.xvAvecToi], legende ? ['x', null, 1] : [null, 'x', 0], matchs + ' match(s)');
  }
  assert.deepEqual(legendes.build(carriere({ x: [30, 1, 3, 1200] })).pantheon, [], '1 200 points en 30 matchs : pas encore au Panthéon');
  // Légende des données : elle reste, même sous le seuil ; son total d'avant compte.
  const ancienne = { id: 'x', nom: 'Joueur x', poste: 'Talonneur', de: 2020, a: null, matchs: 49, essais: 0, points: 0 };
  assert.equal(legendes.build(carriere({ x: [1, 3, 3] }, { legendes: [ancienne] })).xv[1].joueur.matchs, 50);
  assert.equal(legendes.build(carriere({}, { legendes: [{ ...ancienne, id: null, matchs: 12, a: 2022 }] })).xv[1].joueur.matchs, 12);
});

test('départ en cours de saison : la période se ferme aussitôt ; un prêt ne la ferme pas', () => {
  const periodes = d => legendes.build(d).pantheon.map(x => [x.a, x.periode]);
  assert.deepEqual(periodes(carriere({ x: [120, 1, 3] }, { effectif: [] })), [[2029, '2026-2029']]);
  assert.deepEqual(periodes(carriere({ x: [120, 1, 3] }, { effectif: [], pretes: ['x'] })), [[null, '2026-']]);
  assert.deepEqual(periodes(carriere({ x: [120, 1, 3] })), [[null, '2026-']]);
  // Légende d'avant partie sans avoir rejoué : fermée à la saison du départ.
  const ancienne = { id: 'h', nom: 'Parti AVANT', poste: 'Talonneur', de: 2018, a: null, matchs: 90, essais: 0, points: 0 };
  assert.deepEqual(periodes(carriere({}, { legendes: [ancienne], mouvements: [[2, -1, 'h', 3, null, 60, 'depart', 4]] })), [[2028, '2018-2028']]);
  assert.deepEqual(periodes(carriere({}, { legendes: [ancienne] })), [[null, '2018']], 'ni à l’effectif ni départ connu : pas de tiret');
});

test('arrivée inconnue : jamais de période « -2029 »', () => {
  const ancienne = { id: 'x', nom: 'Joueur x', poste: 'Talonneur', de: null, a: null, matchs: 90, essais: 0, points: 0 };
  const [x] = legendes.build(carriere({ x: [5, 3, 3] }, { effectif: [], legendes: [ancienne] })).pantheon;
  assert.deepEqual([x.de, x.a, x.periode], [null, 2029, 'jusqu’en 2029']);
  assert.equal(legendes.build(carriere({}, { effectif: ['x'], legendes: [ancienne] })).pantheon[0].periode, null);
});

test('scène d’adieux : cadre non aligné au dernier match, pas de « 0′ »', () => {
  const m = legendes.build({ releve: { ...releve, dernierDomicile: { ...releve.dernierDomicile, minutes: [['c1', 0], ['h1', 80]] } }, records, memoire, historiques, titres });
  assert.equal(m.scenes.find(s => s.joueur.id === 'c1').match, null);
  assert.equal(m.scenes.find(s => s.joueur.id === 'h1').match.minutes, 80);
});

test('« Les cadres » : les deux joueurs de l’effectif qui ont le plus de matchs pour le club', () => {
  const m = legendes.build(carriere({ a: [4, 3, 3], b: [12, 1, 3], c: [12, 1, 3], parti: [40, 1, 3], neuf: [0, 3, 3] }, { effectif: ['a', 'b', 'c', 'neuf'] }));
  assert.deepEqual(m.cadres.map(x => [x.id, x.matchs, x.age]), [['b', 12, 25], ['c', 12, 25]]);
  assert.deepEqual(legendes.build(carriere({}, { effectif: [] })).cadres, []);
});

test('records-historiques.json : légendes lisibles par l’écran', () => {
  const data = require('../native/engine/records-historiques.json');
  for (const [club, e] of Object.entries(data.clubs)) {
    const m = legendes.build({ releve: { club: Number(club), saison: 1, effectif: [], fiches: [], saisons: [], mouvements: [], partis: [], carrieres: [], dernierDomicile: null } });
    assert.equal(m.pantheon.length, e.legendes.length, 'club ' + club);
    assert.ok(m.pantheon.every(x => x.etat === 'avant' && x.titres === null), 'avant carrière : titres inconnus');
  }
});

test('Monde : fin de saison, scène d’adieux, passage de saison gardé ; rien d’inventé', { timeout: 1200000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const creerMoteur = require('../native/engine/world-career.cjs');
  const dir = path.join(racine, 'carriere');
  const ouvrir = () => M.ouvrir({ dataDir: dir, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
  let jeu = ouvrir();
  try {
    let model = M.creer(jeu, 29);
    model = M.jouer(jeu, model, 1);
    // Fin de saison rapide (comme tests/histoire-club.cjs) : scores fixes, affluence fixe à domicile.
    jeu.bridge.vm.run(`(()=>{const ed=CDWorldCareer.edition(S);const W=(${creerMoteur})(ed,e=>CDWorldCareer.edition(e)===ed,CDWorldInitialContracts,CDWorldLnrCalendar,CDWorldSeniorCalibration,CDWorldPlayerCorrections);
      const joues=new Set(S.history.map(r=>r.fixtureId));
      while(S.worldMode.fixtures.some(f=>!joues.has(f.id))){
       for(const f of S.worldMode.fixtures.filter(f=>!joues.has(f.id))){
        const pair=[f.homeId,f.awayId],gagne=Math.min(...pair),tries=pair.map(id=>id===gagne?3:1);
        const r={pair,tries,score:tries.map(k=>7*k),duration:80,weather:'Sec',season:S.season,competitionId:f.competitionId,leagueId:f.competitionId,
         fixtureId:f.id,phase:f.phase,week:f.week,round:f.week,competitionRound:f.round,date:f.date,poolId:f.poolId??null,neutral:f.neutral,
         stats:tries.map(k=>({...makeStats(),conversions:k,conversionAttempts:k})),...(f.neutral?{}:{affluence:4000+f.week})};
        if(!['league','pool','promotion'].includes(f.phase)){r.winner=gagne;r.decision={method:'score',extraTime:false,redCards:[0,0]};}
        S.history.push(r);joues.add(f.id);
       }
       W.planStages(S);
      }
      S.worldMode.week=W.sizing(S).rounds;W.sync(S,new Map());S.ending='Fin de saison.';
      const ordre=new Map(S.worldMode.fixtures.map((f,i)=>[f.id,i]));S.history.sort((a,b)=>ordre.get(a.fixtureId)-ordre.get(b.fixtureId));})()`);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.meta.canAdvanceSeason, true, 'saison close');
    const vm = jeu.bridge.vm;
    const releveFin = JSON.parse(vm.run(`JSON.stringify(nativeSystems.domain('memoireJoueurs').project())`));
    const attendu = JSON.parse(vm.run(`(()=>{let n=0,dom=null;for(const r of S.history){if(!r.pair.includes(S.club))continue;n++;if(r.pair[0]===S.club&&!r.neutral)dom=r;}
      const ret=S.clubs[S.club].players.filter(p=>Number.isInteger(p.dev?.retireAge)&&p.dev.retireAge-p.age-1<=0).map(p=>String(p.id));
      return JSON.stringify({n,dom:dom&&{pour:dom.score[0],contre:dom.score[1],adversaire:dom.pair[1],affluence:dom.affluence},ret});})()`));
    assert.deepEqual(releveFin.dernierDomicile && [releveFin.dernierDomicile.pour, releveFin.dernierDomicile.contre, releveFin.dernierDomicile.adversaire, releveFin.dernierDomicile.affluence, releveFin.dernierDomicile.dernier],
      [attendu.dom.pour, attendu.dom.contre, attendu.dom.adversaire, attendu.dom.affluence, true], 'dernier match à domicile, plus aucun au calendrier');
    const lf = model.legendesClub;
    assert.ok(lf, 'model.legendesClub');
    assert.equal(lf.xv.length, 15);
    assert.equal(lf.scenes.length, lf.adieux.length, 'une scène par cadre qui part');
    for (const a of lf.adieux) assert.ok(a.motif === 'finContrat' || attendu.ret.includes(a.id), 'retraite annoncée par le jeu');
    assert.ok(lf.pantheon.length >= require('../native/engine/records-historiques.json').clubs['29'].legendes.length);
    for (const p of [...lf.pantheon, ...lf.xv.map(x => x.joueur).filter(Boolean)]) assert.equal(p.rating, undefined, 'aucune note greffée');

    const graine = vm.seed();
    model = jeu.call('next_season', { confirmed: true });
    const m = JSON.parse(vm.run('JSON.stringify(S.memoireJoueurs)'));
    const l1 = m.saisons.find(l => l.saison === 1);
    assert.ok(l1, 'effectif de la saison écoulée gardé');
    assert.equal(l1.club, 29);
    assert.equal(l1.matchs, attendu.n, 'matchs du club');
    assert.ok(l1.joueurs.some(j => j[1] > 0) && l1.joueurs.every(j => j[2] === null || Number.isInteger(j[2])), 'minutes et Niveau');
    // Départs de l'intersaison rattachés à la saison écoulée ; les retraités restent lisibles.
    const departs = m.mouvements.filter(x => x[2] === -1);
    for (const x of departs.filter(x => x[7] === 'retraite')) {
      assert.equal(x[0], 1, 'retraite de fin de saison 2026-27');
      assert.ok(m.fiches[x[3]] && m.fiches[x[3]][0].length > 0, 'fiche du retraité gardée');
    }
    assert.ok(attendu.ret.every(id => departs.some(x => x[3] === id && x[7] === 'retraite')), 'retraites annoncées notées');
    const d = model.devenusClub;
    assert.ok(d.saisons.some(s => s.saison === '2026-27') && d.saisons[0].saison === '2027-28');
    const s1 = d.saisons.find(s => s.saison === '2026-27');
    assert.equal(s1.partis.length, departs.filter(x => x[0] === 1).length);
    for (const p of s1.partis.filter(x => x.motif === 'retraite')) assert.deepEqual([p.ou.retraite, p.niveauActuel, typeof p.nom], [true, null, 'string']);
    assert.notEqual(vm.seed(), graine, 'le passage de saison a tourné');
    assert.equal(model.legendesClub.saison, '2027-28');
    console.log('# saison 2026-27 : ' + l1.joueurs.length + ' joueurs, ' + departs.length + ' départs (' + departs.filter(x => x[7] === 'retraite').length + ' retraites), ' + lf.adieux.length + ' adieux, Panthéon ' + model.legendesClub.pantheon.length);
  } finally { jeu.fermer(); }
});
