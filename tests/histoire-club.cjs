'use strict';
// Écran Club > Histoire (07/12/2026) : données du moteur (`model.histoireClub`, docs/histoire-club-contrat.md).
//  1. assemblage pur (histoire-club.cjs) : saisons d'avant carrière dans l'ordre, saisons archivées, salle des trophées,
//     champs inconnus à null ;
//  2. carrière Monde (club 29) : au passage de saison, la mémoire du club garde bilan, capitaine, marqueurs et affluence
//     (memoire-club.cjs) ; l'écran les lit ; la ligne de journal marquée `memoireClub` se rejoue à l'identique ; la même
//     ligne sans la marque (moteur d'avant) se rejoue sans rien écrire, le reste de la carrière identique ;
//  3. sélectionneur sans club : aucune mémoire de club projetée ; état abîmé refusé.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');
const histoire = require('../native/engine/histoire-club.cjs');
const creerMoteur = require('../native/engine/world-career.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-histmoteur-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
const dossier = dir => path.join(dir, 'PrototypeGodot');
const fichierJournal = dir => path.join(dossier(dir), J.FILE);
const lignes = dir => fs.existsSync(fichierJournal(dir)) ? fs.readFileSync(fichierJournal(dir), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)) : [];
function copie(source, nom) {
  const cible = path.join(racine, nom);
  fs.cpSync(source, cible, { recursive: true });
  fs.rmSync(path.join(dossier(cible), 'profil.lock'), { force: true });
  return cible;
}
const ouvrir = dataDir => M.ouvrir({ dataDir, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
// État complet de la carrière, sans la mémoire du club (comparaison des rejeux avec et sans la marque). Le passage de
// saison n'étant jamais rejoué par le jeu (sauvegarde complète), le courrier du calendrier (calendarMail), recalculé par
// le worker après la commande et non pendant un rejeu, est laissé hors de la comparaison.
// Premiers écarts entre deux états (chemins), pour un message lisible.
function ecarts(a, b, chemin = 'S', out = []) {
  if (out.length >= 8 || JSON.stringify(a) === JSON.stringify(b)) return out;
  if (!a || !b || typeof a !== 'object' || typeof b !== 'object') { out.push(chemin + ' : ' + JSON.stringify(a)?.slice(0, 120) + ' ≠ ' + JSON.stringify(b)?.slice(0, 120)); return out; }
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) ecarts(a[k], b[k], chemin + '.' + k, out);
  return out;
}
const egal = (texte, attendu, message) => { if (texte !== attendu) assert.fail(message + ' : ' + ecarts(JSON.parse(texte), JSON.parse(attendu)).join(' ; ')); };
const etat = (jeu, sansMemoire = false) => jeu.bridge.vm.run(`JSON.stringify(S,(k,v)=>k==='calendarMail'||${sansMemoire ? "k==='memoireClub'" : 'false'}?undefined:v)`);

test('assemblage : saisons d’avant carrière dans l’ordre, archives, trophées, inconnues à null', () => {
  const identities = { accession: { name: 'Division d’accession française', shortName: 'Accession' }, nationale: { name: 'Division fédérale française', shortName: 'Fédérale' }, elite: { name: 'Élite française', shortName: 'Élite' }, champions: { name: 'Coupe continentale Élite', shortName: 'Coupe Élite' } };
  const palmares = { totalTitles: 1, totalFinals: 1, titles: [{ competition: 'nationale', count: 1, lastYear: 2023 }], finals: [{ competition: 'challenge', finish: 'final', year: 2028 }, { competition: 'champions', finish: 'semi', year: 2028 }] };
  const history = { results: [{ competition: 'accession', rank: 5, year: 2026 }, { competition: 'nationale', titles: 1, year: 2023 }, { competition: 'champions', titles: 2, year: 2020 }] };
  const archives = { seasons: [
    { season: 1, standings: { accession: [3, 29, 4] }, champions: [{ leagueId: 'accession', clubId: 3 }], finalists: { accession: 29 } },
    { season: 2, standings: { elite: [29, 1] }, champions: [{ leagueId: 'elite', clubId: 29 }], finalists: { elite: 1 } },
  ] };
  const memoire = { club: 29, saison: 3, saisons: [{ saison: 2, bilan: { v: 20, n: 1, d: 5 }, capitaine: { id: 'a', nom: 'Capitaine' }, marqueur: { id: 'b', nom: 'Buteur', points: 214 }, affluence: 2960, affluenceMax: 3412 }],
    courant: { saison: 3, bilan: { v: 1, n: 0, d: 0 }, capitaine: null, marqueur: null, affluence: 3000, affluenceMax: 3000 }, objectifs: { 1: 'rate', 2: 'atteint' } };
  const h = histoire.build({ palmares, history, archives, memoire, clubId: 29, season: 3, identities,
    courante: { leagueId: 'elite', rang: 2, nbClubs: 14, titre: false, finale: false } });
  assert.deepEqual(h.saisons.map(s => [s.saison, s.division.id, s.rang, s.nbClubs, s.titre, s.finale, s.enCours, s.objectif]), [
    // Année de coupe sans fait de championnat : sa colonne, au nom de la coupe.
    ['2019-20', 'champions', null, null, true, false, false, null],
    ['2022-23', 'nationale', null, null, true, false, false, null],
    ['2025-26', 'accession', 5, null, false, false, false, null],
    ['2026-27', 'accession', 2, 3, false, true, false, 'rate'],
    ['2027-28', 'elite', 1, 2, true, false, false, 'atteint'],
    ['2028-29', 'elite', 2, 14, false, false, true, null],
  ]);
  assert.deepEqual(h.saisons[3].bilan, null, 'saison sans mémoire : bilan inconnu');
  assert.equal(h.saisons[3].capitaine, null);
  assert.deepEqual(h.saisons[4].bilan, { v: 20, n: 1, d: 5 });
  assert.equal(h.saisons[4].marqueur.points, 214);
  assert.equal(h.saisons[4].affluence, 2960);
  assert.deepEqual(h.saisons[4].division, { id: 'elite', nom: 'Élite française', court: 'Élite' });
  assert.deepEqual(h.compteurs, { titres: 1, finales: 1, saisons: 5, meilleurRang: 1, recordAffluence: 3412 });
  assert.deepEqual(h.coupes.map(c => [c.id, c.etat, c.saison, c.nombre]), [
    ['nationale', 'titre', '2022-23', 1], ['challenge', 'finale', '2027-28', 0], ['elite', 'aucune', null, 0], ['champions', 'aucune', null, 0],
  ]);
  assert.equal(h.coupes[0].nom, 'Division fédérale française');
  // Compétition disparue : nom court propre à la colonne.
  assert.deepEqual(histoire.build({ clubId: 7, season: 1, history: { results: [{ competition: 'eng-third', titles: 1, year: 2019 }] } }).saisons[0].division,
    { id: 'eng-third', nom: 'Troisième division anglaise', court: 'D3 anglaise' });
  // Club sans rien : compteurs vides, rien d'inventé.
  const vide = histoire.build({ clubId: 7, season: 1, identities: {} });
  assert.deepEqual(vide, { compteurs: { titres: 0, finales: 0, saisons: 0, meilleurRang: null, recordAffluence: null }, coupes: [], saisons: [] });
});

test('saison close avant le passage : ligne terminée, rang compté au meilleur rang', () => {
  const voir = courante => histoire.build({ clubId: 29, season: 1, courante: { leagueId: 'elite', rang: 3, nbClubs: 14, titre: false, finale: false, ...courante } });
  const close = voir({ terminee: true }), l = close.saisons.at(-1);
  assert.deepEqual([l.enCours, l.terminee, l.rang, close.compteurs.meilleurRang, close.compteurs.saisons], [false, true, 3, 3, 0]);
  const enCours = voir({});
  assert.deepEqual([enCours.saisons.at(-1).enCours, enCours.saisons.at(-1).terminee, enCours.compteurs.meilleurRang], [true, undefined, null]);
});

test('Monde : la saison passée garde bilan, capitaine, marqueurs et affluence ; rejeu identique, ligne d’avant sans écriture', { timeout: 1200000 }, () => {
  const dir = path.join(racine, 'carriere');
  let jeu = ouvrir(dir);
  let suite, sansMarque;
  try {
    let model = M.creer(jeu, 29);
    model = M.jouer(jeu, model, 1);
    // Fin de saison rapide : rencontres restantes avec des scores fixes (affluence fixe à domicile), phases finales
    // tirées par le moteur du Monde, puis sauvegarde complète.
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
    const attendu = JSON.parse(jeu.bridge.vm.run(`(()=>{const c=S.club;let v=0,n=0,d=0,m=0,t=0,x=0;for(const r of S.history){const i=r.pair.indexOf(c);if(i<0)continue;
      const a=r.score[i],b=r.score[1-i];if(a>b)v++;else if(a===b)n++;else d++;if(i===0&&!r.neutral&&Number.isInteger(r.affluence)){m++;t+=r.affluence;x=Math.max(x,r.affluence);}}
      return JSON.stringify({bilan:[v,n,d],affluence:{matchs:m,total:t,max:x},buteurs:Object.keys(S.matchNotes.detail).length});})()`));
    assert.ok(attendu.buteurs > 0, 'notes du match joué pour le club');
    // Rendez-vous de fin de saison (conférence de presse…) réglés comme le manager, puis sauvegarde complète.
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    // Carrière rechargée de son disque (la reprise reconstruit ce que la fin de saison rapide n'a pas tenu, rivalités
    // entre clubs) : la suite et les rejeux partent du même état.
    jeu.fermer();
    jeu = ouvrir(dir);
    model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.meta.canAdvanceSeason, true, 'saison close');
    const close = model.histoireClub.saisons.at(-1);
    assert.deepEqual([close.saison, close.enCours, close.terminee], ['2026-27', false, true], 'terminée avant le passage de saison');
    // Bilan de la carte : tous les matchs officiels ; parcours : classement du championnat seul.
    const rangee = model.leagues.find(l => l.id === model.meta.leagueId).rows.find(r => r.id === model.club.id);
    assert.deepEqual([close.bilan.v, close.bilan.n, close.bilan.d], attendu.bilan);
    assert.ok(close.bilan.v + close.bilan.n + close.bilan.d >= rangee.played, 'le championnat est compris dans les matchs officiels');
    // Une décision notée au journal (ligne modèle : marques, horloge, programme), puis le disque copié à cet instant.
    model = jeu.regler(jeu.call('set_delegation', { key: 'contracts', enabled: true }));
    const avantPassage = lignes(dir);
    const actions = avantPassage.filter(l => l.c);
    assert.ok(actions.length > 0 && actions.every(l => l.memoireClub === undefined), 'décisions notées, sans la marque (réservée au passage de saison)');
    const base = copie(dir, 'base');
    const graineAvant = jeu.bridge.vm.seed();
    model = jeu.call('next_season', { confirmed: true });
    const graineApres = jeu.bridge.vm.seed();
    // Le passage de saison est suivi d'une sauvegarde complète (SYNC_COMMANDS, worker.cjs) : il n'est jamais rejoué
    // aujourd'hui. Sa ligne est écrite ici comme le ferait journalAppend, pour prouver la marque si cela change.
    assert.equal(lignes(dir).some(l => l.c === 'next_season'), false);
    const modele = actions.at(-1);
    const passage = { ...modele, c: 'next_season', p: { confirmed: true }, s: graineAvant, e: graineApres, transferts: J.TRANSFERTS, memoireClub: true, archivesDetaillees: true, memoireJoueurs: true };
    delete passage.bilan; delete passage.reprise;

    const memoire = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.memoireClub)'));
    assert.equal(memoire.version, 1);
    assert.equal(memoire.saisons.length, 1);
    const l = memoire.saisons[0];
    assert.deepEqual([l.saison, l.club], [1, 29]);
    assert.deepEqual(l.bilan, attendu.bilan, 'bilan de toutes les rencontres du club');
    assert.deepEqual(l.affluence, attendu.affluence, 'affluence des matchs à domicile');
    assert.ok(l.capitaine && typeof l.capitaine.nom === 'string' && l.capitaine.nom.length > 0, 'capitaine de fin de saison');
    assert.equal(l.joueurs.length, attendu.buteurs, 'une ligne par joueur aligné pour le club');
    assert.ok(l.joueurs.every(j => j[2] >= 1 && Number.isInteger(j[4])), 'matchs et points connus');

    // Écran : saison 2026-27 avec ses chiffres, saison en cours ensuite.
    const h = model.histoireClub;
    const s1 = h.saisons.find(s => s.saison === '2026-27'), s2 = h.saisons.at(-1);
    assert.deepEqual(s1.bilan, { v: l.bilan[0], n: l.bilan[1], d: l.bilan[2] });
    assert.equal(s1.affluence, Math.round(l.affluence.total / l.affluence.matchs));
    assert.equal(s1.capitaine.id, l.capitaine.id);
    assert.equal(s1.enCours, false);
    assert.ok(Number.isInteger(s1.rang) && Number.isInteger(s1.nbClubs));
    const meilleur = l.joueurs.filter(j => j[4] > 0).sort((a, b) => b[4] - a[4])[0];
    assert.equal(s1.marqueur?.points ?? null, meilleur ? meilleur[4] : null, 'meilleur marqueur de la saison');
    assert.deepEqual([s2.saison, s2.enCours], ['2027-28', true]);
    assert.equal(h.compteurs.recordAffluence, l.affluence.max);
    assert.ok(h.saisons.filter(s => s.saison < '2026-27').every(s => s.bilan === null && s.capitaine === null && s.affluence === null), 'saisons d’avant : inconnues');
    assert.ok(h.coupes.length <= 5 && h.saisons.length <= 10);

    suite = etat(jeu);
    sansMarque = etat(jeu, true);
    // Disque au moment d'une coupure : profil d'avant la décision, la décision et le passage de saison au journal ;
    // la même ligne sans la marque, comme l'aurait écrite le moteur d'avant.
    const marque = copie(base, 'marque');
    const ancienne = copie(base, 'ancienne');
    const sansMarqueLigne = { ...passage };
    delete sansMarqueLigne.memoireClub;
    fs.appendFileSync(fichierJournal(marque), JSON.stringify(passage) + '\n');
    fs.appendFileSync(fichierJournal(ancienne), JSON.stringify(sansMarqueLigne) + '\n');

    jeu.fermer();
    const repris = ouvrir(marque);
    try {
      egal(etat(repris), suite, 'ligne marquée : carrière rejouée identique, mémoire comprise');
    } finally { repris.fermer(); }
    const avant = ouvrir(ancienne);
    try {
      assert.equal(avant.bridge.vm.run('S.memoireClub===undefined'), true, 'ligne d’avant : rien d’écrit');
      egal(etat(avant, true), sansMarque, 'ligne d’avant : le reste de la carrière identique');
      assert.equal(avant.call('snapshot').histoireClub.saisons.find(s => s.saison === '2026-27').bilan, null, 'saison non enregistrée : null');
    } finally { avant.fermer(); }
  } finally { try { jeu.fermer(); } catch { /* déjà fermé */ } }
});

test('Monde : rang inconnu avant le 1er match, champion reconnu, capitaine de la saison ; sélectionneur sans club ; état abîmé refusé', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ dataDir: path.join(racine, 'selection'), hebdomadaire: true, testVm: true });
  try {
    let model = M.creer(jeu, 29);
    const courante = () => model.histoireClub.saisons.at(-1);
    assert.deepEqual([courante().enCours, courante().rang, courante().titre, courante().finale], [true, null, false, false], 'aucun rang avant le premier match');
    const ligue = JSON.stringify(model.meta.leagueId);
    jeu.bridge.vm.run(`S.worldMode.leagues[${ligue}].champion=29;`);
    model = jeu.call('snapshot');
    assert.equal(courante().titre, true, 'champion de la saison en cours reconnu');
    jeu.bridge.vm.run(`S.worldMode.leagues[${ligue}].champion=null;S.worldMode.leagues[${ligue}].finalist=29;`);
    model = jeu.call('snapshot');
    assert.deepEqual([courante().titre, courante().finale], [false, true], 'finale de la saison en cours reconnue');
    jeu.bridge.vm.run(`S.worldMode.leagues[${ligue}].finalist=null;`);
    // Saison close, pas encore passée : le titre est déjà dans la salle et dans les faits de la saison.
    const titres = model.histoireClub.compteurs.titres;
    jeu.bridge.vm.run(`S.worldMode.leagues[${ligue}].champion=29;globalThis.phaseEssai=S.phase;S.phase='ended';`);
    model = jeu.call('snapshot');
    assert.deepEqual([courante().enCours, courante().terminee, courante().titre], [false, true, true]);
    assert.equal(model.histoireClub.compteurs.titres, titres + 1, 'titre compté avant le passage de saison');
    assert.ok(model.club.palmares.timeline.some(x => x.year === 2027 && x.kind === 'titre'), 'fait de la saison');
    jeu.bridge.vm.run(`S.worldMode.leagues[${ligue}].champion=null;S.phase=phaseEssai;`);
    model = jeu.call('snapshot');
    assert.deepEqual([courante().enCours, model.histoireClub.compteurs.titres], [true, titres]);
    // Capitaine de la saison : celui des courriers du capitaine, même épuisé le jour du relevé ; aucun hasard.
    const releve = () => JSON.parse(jeu.bridge.vm.run('JSON.stringify(nativeSystems.domain("memoireClub").releve(S).capitaine)'));
    const leader = jeu.bridge.vm.run('CDRelationsV70.leader(S).id');
    assert.equal(releve().id, leader, 'sans courrier : le premier au mental');
    const graine = jeu.bridge.vm.seed();
    jeu.bridge.vm.run(`player(${JSON.stringify(leader)}).condition=20;`);
    assert.notEqual(jeu.bridge.vm.run('CDRelationsV70.leader(S).id'), leader, 'le leader du jour a changé');
    assert.equal(releve().id, leader, 'sans courrier : l’état du jour ne compte pas');
    const autre = jeu.bridge.vm.run(`S.clubs[S.club].players.find(p=>String(p.id)!==${JSON.stringify(String(leader))}).id`);
    jeu.bridge.vm.run(`(()=>{const avant=S.clubMail;S.clubMail={mails:[['2026-09-01',${JSON.stringify(autre)}],['2026-09-15',${JSON.stringify(autre)}],['2026-09-29',${JSON.stringify(leader)}],['2026-06-01',${JSON.stringify(leader)}],['2026-06-08',${JSON.stringify(leader)}]]
      .map(([date,player])=>({type:'moral_groupe',date,player,vars:{capitaine:'x'}}))};globalThis.releveEssai=nativeSystems.domain('memoireClub').releve(S).capitaine;S.clubMail=avant;})()`);
    assert.equal(jeu.bridge.vm.run('releveEssai.id'), autre, 'le plus nommé par les courriers de la saison');
    assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage');
    const lire = expr => JSON.parse(jeu.bridge.vm.run(`(()=>{const d=nativeSystems.domain('memoireClub');${expr}})()`));
    assert.equal(lire(`const avant=S.national;S.national={...(avant||{}),role:{club:false}};try{return JSON.stringify(d.project());}finally{if(avant===undefined)delete S.national;else S.national=avant;}`), null);
    assert.equal(lire(`return JSON.stringify(d.project()?.club);`), 29);
    const refus = etatAbime => lire(`try{d.validate({season:3,clubs:S.clubs,memoireClub:${JSON.stringify(etatAbime)}});return JSON.stringify('accepte');}catch(e){return JSON.stringify(e.message);}`);
    const ligne = { saison: 1, club: 29, bilan: [1, 0, 0], pour: 20, contre: 10, largeVictoire: { pour: 20, contre: 10, adversaire: 3, semaine: 2 }, affluence: { matchs: 1, total: 5000, max: 5000 }, capitaine: null, joueurs: [['x', 'Nom', 1, 0, 5]] };
    assert.equal(refus({ version: 1, saisons: [ligne] }), 'accepte');
    assert.match(refus({ version: 1, saisons: [{ ...ligne, bilan: [1, 0] }] }), /bilan/);
    assert.match(refus({ version: 1, saisons: [{ ...ligne, saison: 3 }] }), /saison/);
    assert.match(refus({ version: 1, saisons: [ligne, ligne] }), /désordre/);
    assert.match(refus({ version: 1, saisons: [ligne], autre: 1 }), /état/);
  } finally { jeu.fermer(); }
});
