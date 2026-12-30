'use strict';
// Mémoire longue du club (marque `memoireLongue`, 30/12/2026) : beaux moments gardés (titre, montée, record, première sélection,
// victoire marquante), lettres souvenir à 1, 2, 3 et 5 ans, quatre par saison au plus, jamais deux fois le même fait, tournures
// qui tournent, joueur parti bien évoqué, rechargement identique, journal d'avant inchangé. Carrière Monde (club 29).
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2600', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const DATA = require('../native/engine/club-mail.json').types.souvenir;

const jeu = M.ouvrir({ testVm: true, seed: 12345 });
after(() => jeu.fermer());
const run = src => jeu.bridge.vm.run(src, 600000);
const json = src => JSON.parse(run(`JSON.stringify(${src})`));
jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
run("S.clubMail=null;nativeSystems.domain('clubMail').observe();globalThis.depart=JSON.stringify(S);''");
const depart = (saison, src = '') => run(`S=JSON.parse(depart);S.season=${saison};${src};''`);
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const jour0 = json('S.clubMail.last');
const recevoir = (saison, semaine) => run(`S.season=${saison};S.worldMode.week=${semaine};nativeSystems.domain('clubMail').recevoir(S,${JSON.stringify(plus(jour0, (saison - 1) * 364 + semaine * 7))});''`);
const lettres = () => json("nativeSystems.domain('clubMail').project().mails.filter(m=>m.type==='souvenir')").reverse();
const moment = x => `nativeSystems.domain('memoireClub').moment(S,${JSON.stringify({ info: '', ...x })})`;
const [reste, parti, retraite] = json('S.clubs[29].players.slice(18,21).map(p=>[String(p.id),p.name])');

// Six saisons d'une vie de club : chaque sorte de fait, à des semaines différentes.
const memoire = n => {
  let src = '';
  const saisons = [], mouvements = [], debuts = [];
  for (let a = 1; a <= n; a++) {
    const annee = 2025 + a, date = w => plus(`${annee}-07-01`, w * 7);
    src += [
      { genre: 'derby', semaine: 6, adversaire: 2, pour: 24, contre: 17 + a % 3 },
      { genre: 'arrachee', semaine: 13, adversaire: 3 + a, pour: 21, contre: 20 },
      { genre: 'large', semaine: 20, adversaire: 10 + a, pour: 45 + a, contre: 7 },
      { genre: 'selection', info: 'ITA', semaine: 27, adversaire: null, pour: null, contre: null, joueur: { id: 'sel' + a, nom: 'Sacha Cap' + 'abcdefghij'[a] } },
      a % 2 ? { genre: 'titre', info: 'elite', semaine: 41, adversaire: 5, pour: 27, contre: 20 } : { genre: 'record', info: 'toi', semaine: 34, adversaire: 7, pour: 62, contre: 5 },
    ].map(x => moment({ ...x, saison: a, date: date(x.semaine) })).join(';') + ';';
    saisons.push({ saison: a, club: 29, bilan: [15, 1, 9], pour: 500, contre: 400, largeVictoire: { pour: 40 + a, contre: 3, adversaire: 20 + a, semaine: 31 }, affluence: null, capitaine: null, joueurs: [] });
    debuts.push(['j' + a, 3, a, 16, 63, 24, 10, 1, 60, 29]);
    mouvements.push([a, 29, 1, reste[0], 2, null, 70, 'transfert', null], [a, 29, -1, 'p' + a, 38, null, 70, 'finContrat', null]);
  }
  const fiches = { [reste[0]]: [reste[1], 'Ailier', 24, null, null, null] };
  for (let a = 1; a <= n; a++) { fiches['j' + a] = ['Théo Jeune' + a, 'Ailier', 19, null, null, null]; fiches['p' + a] = ['Paul Cadre' + a, 'Pilier', 33, null, null, null]; }
  return src + `S.memoireClub.saisons=${JSON.stringify(saisons)};S.memoireJoueurs=${JSON.stringify({ version: 1, debut: null, courant: null, fiches, mouvements,
    saisons: saisons.map(l => ({ saison: l.saison, club: 29, matchs: 25, joueurs: [['p' + l.saison, 1500, 70]] })), frais: [], grand: [], debuts, suivi: { 29: 1 } })}`;
};

test('Un souvenir à 1, 2, 3 et 5 ans : bon délai, fait exact', { timeout: 900000 }, () => {
  for (const [ans, mots] of [[1, 'un an'], [2, 'deux ans'], [3, 'trois ans'], [5, 'cinq ans']]) {
    depart(3 + ans, moment({ saison: 3, semaine: 20, date: '2028-11-18', genre: 'titre', info: 'elite', adversaire: 5, pour: 27, contre: 20 }));
    for (const w of [10, 17]) recevoir(3 + ans, w);
    assert.equal(lettres().length, 0, ans + ' : pas avant la bonne semaine');
    recevoir(3 + ans, 20);
    const [l] = lettres();
    assert.ok(l, ans + ' : lettre');
    assert.ok((l.sujet + l.corps).toLowerCase().includes('il y a ' + mots), l.sujet + ' / ' + l.corps);
    assert.match(l.corps, /27-20/); assert.match(l.corps, /Élite française/);
    assert.equal(l.nature, 'info');
    assert.equal(l.souvenir.ans, ans);
    recevoir(3 + ans, 21); recevoir(3 + ans, 22);
    assert.equal(lettres().length, 1);
    console.log(`${ans} an(s) · ${l.expediteur} · ${l.sujet} · ${l.corps.replace(/\n/g, ' | ')}`);
  }
  // Quatre ans : pas un anniversaire retenu.
  depart(7, moment({ saison: 3, semaine: 20, date: '2028-11-18', genre: 'titre', info: 'elite' }));
  recevoir(7, 20);
  assert.equal(lettres().length, 0);
});

test('Joueur parti, retraité, toujours là : ce qui est dit est vrai', { timeout: 900000 }, () => {
  const selection = (id, nom) => moment({ saison: 1, semaine: 20, date: '2026-11-18', genre: 'selection', info: 'ITA', joueur: { id, nom } });
  const fiches = JSON.stringify({ [parti[0]]: [parti[1], 'Ailier', 24, null, null, null], [retraite[0]]: [retraite[1], 'Pilier', 36, null, null, null] });
  const lire = (joueur, src) => {
    depart(3, selection(...joueur) + ';' + src);
    recevoir(3, 20);
    return lettres()[0];
  };
  const memo = id => `S.memoireJoueurs={version:1,debut:null,courant:null,fiches:${fiches},mouvements:[[2,29,-1,${JSON.stringify(id)},3,null,70,'vente',null]],saisons:[],frais:[],grand:[]}`;
  const ici = lire(reste, '');
  assert.equal(ici.ecran, 'parcours'); assert.doesNotMatch(ici.corps, /raccroché|sans club|son club/);
  const ailleurs = lire(parti, memo(parti[0]) + `;{const i=S.clubs[29].players.findIndex(p=>String(p.id)===${JSON.stringify(parti[0])});S.clubs[3].players.push(...S.clubs[29].players.splice(i,1));}`);
  assert.equal(ailleurs.ecran, 'histoire');
  assert.ok(ailleurs.corps.includes('Aujourd’hui, son club s’appelle ' + json('S.clubs[3].name')), ailleurs.corps);
  const fini = lire(retraite, memo(retraite[0]) + `;{const i=S.clubs[29].players.findIndex(p=>String(p.id)===${JSON.stringify(retraite[0])});S.clubs[29].players.splice(i,1);S.memoireJoueurs.retraites=[${JSON.stringify(retraite[0])}];}`);
  assert.match(fini.corps, /Il a raccroché depuis/);
  assert.equal(fini.ecran, 'histoire');
});

test('Rareté et variété sur sept saisons : quatre par saison, sortes et tournures qui tournent, aucun fait redit', { timeout: 900000 }, () => {
  const derouler = ancien => {
    depart(2, memoire(8)); run(`globalThis.nativeAncienMemoireLongue=${ancien};''`);
    const tout = new Map();
    for (let a = 2; a <= 9; a++) for (let w = 0; w <= 43; w++) { recevoir(a, w); if (w % 20 === 0 || w === 43) for (const l of lettres()) if (!tout.has(l.id)) tout.set(l.id, { ...l, a }); }
    run("delete globalThis.nativeAncienMemoireLongue;''");
    return [...tout.values()];
  };
  const mesure = (nom, l, cle) => {
    const ids = l.map(cle), n = {}; let ecart = Infinity;
    ids.forEach((k, i) => { const j = ids.lastIndexOf(k, i - 1); if (i && j >= 0) ecart = Math.min(ecart, i - j); n[k] = (n[k] || 0) + 1; });
    console.log(`${nom} : ${l.length} lettres sur 8 saisons (${(l.length / 8).toFixed(1)} par saison), ${Object.keys(n).length} tournures, la plus reprise ${Math.max(...Object.values(n))} fois, écart mini ${ecart === Infinity ? 'aucune reprise' : ecart}, ${new Set(l.map(x => x.expediteur)).size} expéditeurs, ${new Set(l.map(x => x.souvenir.sorte || x.souvenir.genre)).size} sortes`);
    return { n, ecart };
  };
  const avant = derouler(true);
  const forme = l => { const F = DATA.formulations.filter(x => x.genre === l.souvenir.genre); return l.souvenir.genre + F.findIndex(x => l.sujet === remplir(x.sujet, l.souvenir)); };
  const remplir = (t, v) => t.replace(/\{(\w+)\}/g, (_, k) => v[k]);
  mesure('AVANT', avant, forme);
  const apres = derouler(false), r = mesure('APRÈS', apres, l => l.souvenir.sorte + l.souvenir.tour);
  for (const l of apres) console.log(`  S${l.a} · ${l.souvenir.ans} an(s) · ${l.souvenir.sorte} · ${l.expediteur} · ${l.sujet} · ${l.corps.replace(/\n/g, ' | ')}`);
  for (let a = 2; a <= 9; a++) {
    const s = apres.filter(l => l.a === a);
    assert.ok(s.length <= DATA.rarete.saison, 'saison ' + a + ' : ' + s.length);
    assert.equal(new Set(s.map(l => l.souvenir.sorte)).size, s.length, 'une sorte par saison');
    assert.ok(s.filter(l => l.souvenir.ans === 1).length <= DATA.rarete.unAn);
  }
  assert.ok(apres.length >= 20);
  assert.deepEqual([...new Set(apres.map(l => l.souvenir.ans))].sort(), [1, 2, 3, 5], 'tous les délais');
  assert.equal(new Set(json('S.clubMail.memo.souvenirs')).size, apres.length, 'jamais deux fois le même fait');
  for (const l of apres) assert.doesNotMatch(l.sujet + l.corps, /[{}]|undefined|NaN|null| {2}|\n\n/, l.sujet);
  // Même tournure : seulement après toutes les autres de sa sorte, donc jamais deux fois de suite.
  for (const sorte of new Set(apres.map(l => l.souvenir.sorte))) {
    const t = apres.filter(l => l.souvenir.sorte === sorte).map(l => l.souvenir.tour), n = DATA.longues[sorte].length;
    t.forEach((x, i) => assert.ok(!t.slice(Math.max(0, i - n + 1), i).includes(x) || i >= n, sorte + ' : ' + t));
  }
  assert.ok(r.ecart > 4, 'jamais deux fois la même tournure dans une saison');
  assert.equal(run("S.season=9;nativeSystems.domain('clubMail').validate(S)"), true);
  // Repères gardés par le courrier pour ne jamais redire un fait ni une tournure : poids dans la sauvegarde après huit saisons.
  const reperes = json("JSON.stringify([S.clubMail.memo.souvenirs,S.clubMail.memo.souvenirsSaison,S.clubMail.memo.souvenirsTextes]).length");
  console.log(`huit saisons : ${reperes} octets de repères`);
  assert.ok(reperes < 4000);
});

test('Partie rechargée au milieu : mêmes lettres, même mémoire, même hasard', { timeout: 900000 }, () => {
  const derouler = recharge => {
    depart(2, memoire(5));
    for (let a = 2; a <= 6; a++) for (let w = 0; w <= 43; w++) {
      if (recharge && a === 4 && w === 15) run("S=JSON.parse(JSON.stringify(S));''");
      recevoir(a, w);
    }
    return [run('JSON.stringify([S.clubMail,S.memoireClub])'), jeu.bridge.vm.seed()];
  };
  assert.deepEqual(derouler(true), derouler(false));
});

test('Beaux moments : jamais deux fois, trois victoires par saison, finale dans le titre, soixante au plus, taille sur dix ans', { timeout: 900000 }, () => {
  const g = x => json(`[${moment({ saison: 1, semaine: 3, date: '2026-09-05', adversaire: 2, pour: 30, contre: 5, ...x })},S.memoireClub.moments.length]`);
  depart(1);
  assert.deepEqual(g({ genre: 'arrachee' }), [true, 1]);
  assert.deepEqual(g({ genre: 'arrachee' }), [false, 1], 'même match');
  g({ genre: 'large', date: '2026-09-12' }); g({ genre: 'large', date: '2026-09-19', pour: 60 });
  assert.deepEqual(g({ genre: 'arrachee', date: '2026-09-26' }), [false, 3], 'moins belle : non gardée');
  assert.deepEqual(g({ genre: 'derby', date: '2026-10-03' }), [true, 3], 'plus belle : prend la place');
  assert.ok(!json('S.memoireClub.moments').some(x => x.genre === 'arrachee'));
  assert.deepEqual(g({ genre: 'titre', info: 'elite', date: '2026-10-03' }), [true, 3], 'finale gagnée : une seule histoire');
  assert.equal(json('nativeSystems.domain("memoireClub").project().moments')[0].libelle, 'Champions · Élite française');
  assert.equal(run("nativeSystems.domain('memoireClub').validate(S)"), true);
  depart(11, memoire(10));
  const taille = json('JSON.stringify(S.memoireClub.moments).length');
  console.log(`dix saisons : ${json('S.memoireClub.moments.length')} moments, ${taille} octets`);
  assert.ok(taille < 12000);
  run(`for(let i=0;i<200;i++)${moment({ saison: 2, semaine: 3, date: '2027-09-05', genre: 'selection', info: 'ITA' }).replace('"info":"ITA"', '"info":"ITA","joueur":{"id":"b"+i,"nom":"B"}').replace('"info":"","saison"', '"saison"')};''`);
  assert.equal(json('S.memoireClub.moments.length'), 60, 'plafond');
});

test('Relevé dans la partie : titre, première sélection, victoire marquante ; ni courrier ni hasard ; journal d’avant : rien', { timeout: 900000 }, () => {
  const prep = `const d=CDWorldCareer.calendarToday(S),f=S.worldMode.fixtures.find(f=>f.homeId===29);S.history.push({pair:[29,f.awayId],score:[41,7],tries:[5,1],season:S.season,competitionId:'elite',leagueId:'elite',fixtureId:f.id,phase:'final',week:0,date:d,stats:[{},{}]});
    S.national??={};const p=S.clubs[29].players.find(p=>{const x=nativeFacts.source(p.id)||{};return x.seniorCaps===0||x.seniorCaps===undefined&&!x.seniorNation;});globalThis.elu=String(p.id);
    globalThis.carriere0=S.national.career;S.national.career={...(S.national.career||{}),archivedCaps:{},appearances:[{fixtureId:'x',date:d,nation:'ITA',playedIds:[p.id]}]};`;
  const observer = () => run("nativeSystems.domain('clubMail').observe('snapshot');''");
  depart(1); run(`{${prep}}''`);
  const compte = () => [json('S.clubMail.seq'), jeu.bridge.vm.seed()], avant = compte();
  observer();
  assert.deepEqual(json('S.memoireClub.moments.map(x=>x.genre).sort()'), ['large', 'selection'], 'victoire marquante et première sélection');
  assert.equal(json('S.memoireClub.moments.find(x=>x.genre==="selection").joueur.id'), json('elu'));
  run("S.worldMode.leagues.elite.champion=29;''"); observer(); observer();
  assert.deepEqual(json('S.memoireClub.moments.map(x=>x.genre).sort()'), ['selection', 'titre'], 'la finale devient le titre');
  assert.deepEqual(json('S.memoireClub.moments.find(x=>x.genre==="titre")').pour, 41);
  assert.deepEqual(compte(), avant, 'aucun courrier, aucun tirage');
  depart(1); run(`{${prep}}globalThis.nativeAncienMemoireLongue=true;''`); observer();
  assert.equal(run('S.memoireClub?.moments===undefined'), true, 'journal d’avant : rien');
  run("delete globalThis.nativeAncienMemoireLongue;''");
});
