'use strict';
// Écran Club > Histoire > Anciens et recrues (07/12/2026) : données du moteur (`model.devenusClub`, docs/devenus-contrat.md)
// et mémoire des joueurs passés au club (S.memoireJoueurs, memoire-joueurs.cjs).
//  1. assemblage pur (devenus-club.cjs) : temps de jeu, coût, verdicts (bonne pioche, correct, raté, regretté), retraite,
//     joueur libre, solde des transferts, inconnues à null ;
//  2. taille de la mémoire après 20 saisons (état réaliste construit, validé) ;
//  3. carrière Monde : une vente et un achat (écritures du grand livre) deviennent des mouvements avec leur montant ; le
//     relevé ne touche ni l'état ni la graine ; état abîmé refusé ;
//  4. rejeu : lignes marquées `memoireJoueurs` rejouées à l'identique ; mêmes lignes sans la marque (moteur d'avant) : rien
//     d'écrit dans la mémoire, le reste de la carrière identique.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const devenus = require('../native/engine/devenus-club.cjs');
const J = require('../native/engine/action-journal.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-devenus-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));

test('assemblage : temps de jeu, coût, verdicts, retraite, solde, inconnues à null', () => {
  const effectif = [['a1', 66, 6, null], ['a3', 60, 5, null], ['a4', 61, 6, null]];
  for (let i = 0; i < 12; i++) effectif.push(['e' + i, 61 + i, 6, null]); // 15 joueurs : 15e Niveau = 60
  const releve = {
    club: 3, saison: 4, termine: false, debut: 2, effectif,
    fiches: [['a1', 'Recrue SOLIDE', 'Centre', 27, 'a1:c3', 2, null], ['a2', 'Recrue RATÉE', 'Ailier', 24, null, null, null],
      ['a3', 'Libre PEU', 'Arrière', 31, null, 2, null], ['a4', 'Recrue NEUVE', 'Talonneur', 22, null, 2, null],
      ['p1', 'Parti REGRETTÉ', 'Demi de mêlée', 26, null, 2, null], ['r1', 'Vieux RETRAITÉ', 'Pilier droit', 36, null, 2, null], ['p2', 'Parti LIBRE', 'Ailier', 29, null, 2, null]],
    saisons: [
      [2, 30, [['a1', 2000, 65], ['p1', 1800, 70]]],
      [3, 30, [['a1', 2100, 66], ['a2', 200, 55], ['a3', 600, 60], ['r1', 900, 68]]],
      [4, 10, [['a1', 700, 66], ['a3', 0, 60]]],
    ],
    mouvements: [
      [2, 1, 'a1', 3, 200000, 62, 'transfert', null],
      [2, -1, 'p1', 40, 0, 70, 'finContrat', -1],
      [3, 1, 'a3', 1, 0, 60, 'libre', null],
      [3, 1, 'a2', 5, 150000, 58, 'transfert', null],
      [3, -1, 'a2', 20, 50000, 56, 'vente', 7],
      [3, -1, 'r1', 40, null, 68, 'retraite', null],
      [4, 1, 'a4', 2, null, 61, null, null],
      [4, -1, 'p2', 2, null, 55, 'depart', 9],
    ],
    partis: [['p1', 5, false, 72], ['a2', 7, false, 58], ['r1', null, true, null], ['p2', -1, false, null]],
  };
  const noms = { 5: 'Club Cinq', 7: 'Club Sept' };
  const m = devenus.build({ releve, nomClub: id => noms[id] ?? null });
  assert.deepEqual([m.club, m.saison, m.debut], [3, '2029-30', '2027-28']);
  assert.deepEqual(m.saisons.map(s => [s.saison, s.enCours, s.solde]), [['2029-30', true, null], ['2028-29', false, -100000], ['2027-28', false, -200000]],
    'plus récente d’abord ; solde = ventes − achats connus ; aucun montant connu : null');
  const [s4, s3, s2] = m.saisons;
  const a = id => m.saisons.flatMap(s => s.arrives).find(x => x.id === id);
  const p = id => m.saisons.flatMap(s => s.partis).find(x => x.id === id);

  // Recrues : temps de jeu sur tout le séjour, verdict après au moins une saison terminée au club.
  assert.deepEqual([a('a1').tempsJeu, a('a1').verdict, a('a1').montant, a('a1').origine, a('a1').niveauArrivee, a('a1').niveau, a('a1').auClub], [86, 'bonnePioche', 200000, 'transfert', 62, 66, true]);
  assert.deepEqual([a('a1').nom, a('a1').poste, a('a1').age, a('a1').appearanceId], ['Recrue SOLIDE', 'Centre', 27, 'a1:c3']);
  assert.deepEqual([a('a2').tempsJeu, a('a2').verdict, a('a2').auClub, a('a2').niveau], [8, 'rate', false, 56], 'partie : Niveau au départ');
  assert.deepEqual([a('a3').tempsJeu, a('a3').verdict, a('a3').montant, a('a3').origine], [19, 'rate', 0, 'libre']);
  assert.deepEqual([a('a4').tempsJeu, a('a4').verdict, a('a4').montant, a('a4').origine], [null, null, null, null], 'trop tôt, rien d’inventé');

  // Partis : où ils sont, Niveau connu du staff, verdict.
  assert.deepEqual(p('p1').ou, { club: { id: 5, nom: 'Club Cinq' }, libre: false, retraite: false, revenu: false });
  assert.deepEqual([p('p1').niveauActuel, p('p1').verdict, p('p1').motif], [{ valeur: 72, estime: true }, 'regrette', 'finContrat'], 'meilleur que le 15e de l’effectif actuel');
  assert.deepEqual([p('a2').verdict, p('a2').montant, p('a2').niveauDepart], ['rate', 50000, 56], 'vendu moins cher qu’acheté');
  assert.deepEqual([p('r1').ou.retraite, p('r1').ou.club, p('r1').niveauActuel, p('r1').verdict], [true, null, null, null]);
  assert.deepEqual([p('p2').ou.libre, p('p2').niveauActuel, p('p2').verdict], [true, null, 'correct']);
  assert.equal(s2.partis[0].id, 'p1');
  assert.deepEqual(s3.arrives.map(x => x.id), ['a3', 'a2']);
  assert.deepEqual(s4.partis.map(x => x.id), ['p2']);
  assert.deepEqual(m.compteurs, { arrives: 4, partis: 4, bonnePioche: 1, correct: 1, rate: 3, regrette: 1 });

  // Moins de 15 joueurs connus : aucun « regretté » possible.
  const court = devenus.build({ releve: { ...releve, effectif: effectif.slice(0, 5) } });
  assert.equal(court.saisons.flatMap(s => s.partis).find(x => x.id === 'p1').verdict, 'correct');
  assert.equal(devenus.build({ releve: null }), null);
  // Rien d'enregistré : aucune saison.
  assert.deepEqual(devenus.build({ releve: { club: 1, saison: 1, debut: null, effectif: [], fiches: [], saisons: [], mouvements: [], partis: [] } }).saisons, []);
});

// État réaliste de 20 saisons : 45 joueurs par saison, 12 arrivées et 12 départs par saison, fiches de tous.
function etat20Saisons() {
  const fiches = {}, mouvements = [], saisons = [];
  let n = 0;
  const id = () => 'lnr:' + (10000 + n++);
  let effectif = Array.from({ length: 45 }, id);
  for (const x of effectif) fiches[x] = ['Prénom NOMDEFAMILLE', 'Troisième ligne', 27, x + ':c12', 2, null];
  for (let s = 1; s <= 20; s++) {
    saisons.push({ saison: s, club: 29, matchs: 30, joueurs: effectif.map(x => [x, 1234, 68]) });
    const partis = effectif.slice(0, 12), arrives = Array.from({ length: 12 }, id);
    for (const x of partis) mouvements.push([s, 29, -1, x, 44, 125000, 67, 'vente', 54]);
    for (const x of arrives) { mouvements.push([s + 1 <= 20 ? s + 1 : 20, 29, 1, x, 3, 180000, 66, 'transfert', null]); fiches[x] = ['Prénom NOMDEFAMILLE', 'Troisième ligne', 24, x + ':c12', 2, null]; }
    effectif = [...effectif.slice(12), ...arrives];
  }
  return { version: 1, debut: 1, courant: { club: 29, joueurs: effectif.map(x => [x, 68, 23]) }, fiches, mouvements, saisons,
    frais: Array.from({ length: 10 }, () => ['Prénom NOMDEFAMILLE', 'A', 180000, 21]), grand: ['Élite · Journée 3 · Partenaires|417600', 'b|1', 'c|2'] };
}

test('taille de la mémoire après 20 saisons : bornée', () => {
  const etat = etat20Saisons();
  const taille = JSON.stringify(etat).length;
  // ≈ 75 ko pour 285 joueurs, 480 mouvements et 20 effectifs (à comparer aux ~25 Mo d'une carrière Monde).
  assert.ok(taille < 150000, 'mémoire des joueurs : ' + taille + ' octets');
  console.log('# taille de S.memoireJoueurs après 20 saisons (estimation réaliste) : ' + taille + ' octets');
});

test('Monde : vente et achat notés avec leur montant ; relevé sans écriture ni tirage ; état abîmé refusé', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ dataDir: path.join(racine, 'carriere'), hebdomadaire: true, testVm: true });
  try {
    let model = M.creer(jeu, 1);
    const vm = jeu.bridge.vm;
    const m0 = JSON.parse(vm.run('JSON.stringify(S.memoireJoueurs)'));
    assert.equal(m0.version, 1);
    assert.equal(m0.debut, 1);
    assert.equal(m0.mouvements.length, 0, 'point de départ : aucun mouvement inventé');
    assert.equal(m0.courant.joueurs.length, Number(vm.run('S.clubs[S.club].players.length')));
    assert.equal(Object.keys(m0.fiches).length, m0.courant.joueurs.length, 'une fiche par joueur de l’effectif');
    model = M.jouer(jeu, model, 1);
    // Vente d'un joueur (club 5) et achat d'un autre (club 7) : écritures du grand livre comme le jeu les écrit.
    const ids = JSON.parse(vm.run(`(()=>{const c=S.clubs[S.club];const v=c.players[3];c.players.splice(3,1);S.clubs[5].players.push(v);
      S.ledger.unshift({title:'Vente : '+v.name+' (départ le 3 septembre)',amount:250000});
      const a=S.clubs[7].players.pop();c.players.push(a);S.ledger.unshift({title:'Indemnité de transfert : '+a.name+' (arrivée le 3 septembre)',amount:-120000});
      return JSON.stringify({v:String(v.id),a:String(a.id),nv:Math.round(v.rating),na:Math.round(a.rating)});})()`));
    model = M.jouer(jeu, model, 1);
    const m1 = JSON.parse(vm.run('JSON.stringify(S.memoireJoueurs)'));
    const achat = m1.mouvements.find(x => x[3] === ids.a), vente = m1.mouvements.find(x => x[3] === ids.v);
    assert.deepEqual([achat[0], achat[1], achat[2], achat[5], achat[6], achat[7], achat[8]], [1, 1, 1, 120000, ids.na, 'transfert', null]);
    assert.deepEqual([vente[0], vente[2], vente[5], vente[6], vente[7], vente[8]], [1, -1, 250000, ids.nv, 'vente', 5]);
    assert.deepEqual(m1.frais, [], 'montants consommés');
    assert.ok(m1.fiches[ids.a], 'fiche de la recrue');

    // Écran.
    const d = model.devenusClub;
    assert.ok(d, 'model.devenusClub');
    const s1 = d.saisons.find(s => s.saison === '2026-27');
    assert.equal(s1.solde, 130000);
    const parti = s1.partis.find(x => x.id === ids.v), arrive = s1.arrives.find(x => x.id === ids.a);
    assert.deepEqual([parti.montant, parti.ou.club.id, parti.ou.retraite, parti.niveauDepart], [250000, 5, false, ids.nv]);
    assert.ok(parti.niveauActuel === null || parti.niveauActuel.estime === true, 'Niveau d’un autre club : estimation du staff ou inconnu');
    assert.equal(typeof parti.nom, 'string');
    assert.ok(typeof arrive.appearanceId === 'string', 'visage de la recrue');
    assert.deepEqual([arrive.montant, arrive.auClub, arrive.verdict], [120000, true, null]);
    assert.equal(arrive.rating, undefined, 'la connaissance des joueurs ne greffe rien sur ces lignes');
    assert.ok(model.legendesClub, 'model.legendesClub');
    assert.deepEqual(jeu.call('snapshot').devenusClub, d, 'réponse suivante : même contenu');

    // Relevé lu deux fois : état et graine inchangés.
    const avant = vm.run('JSON.stringify(S)'), graine = vm.seed();
    const releve = vm.run(`JSON.stringify(nativeSystems.domain('memoireJoueurs').project())`);
    assert.equal(vm.run(`JSON.stringify(nativeSystems.domain('memoireJoueurs').project())`), releve);
    assert.equal(vm.run('JSON.stringify(S)'), avant, 'aucune écriture');
    assert.equal(vm.seed(), graine, 'aucun tirage');

    // Sélectionneur sans club : rien.
    assert.equal(vm.run(`(()=>{const d=nativeSystems.domain('memoireJoueurs');const a=S.national;S.national={...(a||{}),role:{club:false}};try{return JSON.stringify(d.project());}finally{if(a===undefined)delete S.national;else S.national=a;}})()`), 'null');

    // État abîmé refusé.
    const refus = etatAbime => JSON.parse(vm.run(`(()=>{try{nativeSystems.domain('memoireJoueurs').validate({season:3,clubs:S.clubs,memoireJoueurs:${JSON.stringify(etatAbime)}});return JSON.stringify('accepte');}catch(e){return JSON.stringify(e.message);}})()`));
    const bon = { version: 1, debut: 1, courant: { club: 1, joueurs: [['x', 60, 3]] }, fiches: { x: ['Nom', 'Centre', 25, null, 2, null] },
      mouvements: [[1, 1, 1, 'x', 3, 1000, 60, 'transfert', null], [2, 1, -1, 'y', 3, null, 61, 'retraite', null]], saisons: [{ saison: 1, club: 1, matchs: 30, joueurs: [['x', 900, 60]] }], frais: [], grand: [] };
    assert.equal(refus(bon), 'accepte');
    assert.match(refus({ ...bon, autre: 1 }), /état/);
    assert.match(refus({ ...bon, mouvements: [[1, 1, 1, 'x', 3, 1000, 60, 'vente', null]] }), /mouvements/);
    assert.match(refus({ ...bon, mouvements: [[1, 1, -1, 'x', 3, 1000, 60, 'vente', 999]] }), /mouvements/);
    assert.match(refus({ ...bon, saisons: [{ saison: 3, club: 1, matchs: 30, joueurs: [] }] }), /saison/);
    assert.match(refus({ ...bon, fiches: { x: ['Nom', 'Centre', 25, null, 3, null] } }), /fiches/);
    assert.match(refus({ ...bon, frais: [['Nom', 'Z', 1, 1]] }), /attente/);
    const grand = etat20Saisons();
    assert.equal(JSON.parse(vm.run(`(()=>{try{nativeSystems.domain('memoireJoueurs').validate({season:21,clubs:S.clubs,memoireJoueurs:${JSON.stringify(grand)}});return JSON.stringify('accepte');}catch(e){return JSON.stringify(e.message);}})()`)), 'accepte', 'état de 20 saisons valide');
  } finally { jeu.fermer(); }
});

const dossier = dir => path.join(dir, 'PrototypeGodot');
const fichierJournal = dir => path.join(dossier(dir), J.FILE);
const lignes = dir => fs.existsSync(fichierJournal(dir)) ? fs.readFileSync(fichierJournal(dir), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l)) : [];
function copie(source, nom) {
  const cible = path.join(racine, nom);
  fs.cpSync(source, cible, { recursive: true });
  fs.rmSync(path.join(dossier(cible), 'profil.lock'), { force: true });
  return cible;
}
function ecarts(a, b, chemin = 'S', out = []) {
  if (out.length >= 8 || JSON.stringify(a) === JSON.stringify(b)) return out;
  if (!a || !b || typeof a !== 'object' || typeof b !== 'object') { out.push(chemin + ' : ' + JSON.stringify(a)?.slice(0, 120) + ' ≠ ' + JSON.stringify(b)?.slice(0, 120)); return out; }
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) ecarts(a[k], b[k], chemin + '.' + k, out);
  return out;
}
const egal = (texte, attendu, message) => { if (texte !== attendu) assert.fail(message + ' : ' + ecarts(JSON.parse(texte), JSON.parse(attendu)).join(' ; ')); };

test('rejeu : lignes marquées identiques ; lignes d’avant sans écriture, reste identique', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const dir = path.join(racine, 'journal');
  const ouvrir = d => M.ouvrir({ dataDir: d, journal: true, deferredCommits: true, savePolicy: 'mois', hebdomadaire: true, testVm: true });
  const etat = (jeu, sansMemoire = false) => jeu.bridge.vm.run(`JSON.stringify(S,(k,v)=>k==='calendarMail'||${sansMemoire ? "k==='memoireJoueurs'" : 'false'}?undefined:v)`);
  let jeu = ouvrir(dir), suite, sansMemoire, memoire, marque, ancienne, profil;
  try {
    let model = M.creer(jeu, 1);
    model = M.jouer(jeu, model, 2);
    // Décision notée au journal qui écrit au grand livre (observation ciblée payée) : la mémoire suit l'écriture.
    const cible = jeu.bridge.vm.run('String(S.clubs[7].players[0].id)');
    const contexte = JSON.parse(jeu.bridge.vm.run('JSON.stringify({season:S.season,week:S.worldMode?.week??S.round??0,club:S.club})'));
    model = jeu.call('observe_player', { playerId: cible, confirmed: true, context: contexte });
    const actions = lignes(dir).filter(l => l.c);
    const { untouched } = require('../native/engine/state-versions.cjs');
    assert.ok(actions.some(l => l.memoireJoueurs === true) && actions.every(l => l.memoireJoueurs === (untouched(l.c, l.p).includes('clubs') ? undefined : true)), 'marque sur les seules décisions qui peuvent toucher les clubs');
    suite = etat(jeu); sansMemoire = etat(jeu, true);
    memoire = jeu.bridge.vm.run('JSON.stringify(S.memoireJoueurs)');
    // Disque au moment d'une coupure (avant la fermeture, qui publie le profil complet).
    marque = copie(dir, 'marque'); ancienne = copie(dir, 'ancienne'); profil = copie(dir, 'profil');
  } finally { jeu.fermer(); }
  fs.writeFileSync(fichierJournal(ancienne), lignes(ancienne).map(l => { const x = { ...l }; delete x.memoireJoueurs; return JSON.stringify(x); }).join('\n') + '\n');
  fs.writeFileSync(fichierJournal(profil), '');
  // Mémoire du dernier profil complet (journal vidé : rien de rejoué).
  jeu = ouvrir(profil);
  let duProfil;
  try { duProfil = jeu.bridge.vm.run('JSON.stringify(S.memoireJoueurs??null)'); } finally { jeu.fermer(); }
  assert.notEqual(duProfil, memoire, 'les lignes du journal ont fait évoluer la mémoire');
  jeu = ouvrir(marque);
  try { egal(etat(jeu), suite, 'lignes marquées : carrière rejouée identique, mémoire des joueurs comprise'); } finally { jeu.fermer(); }
  jeu = ouvrir(ancienne);
  try {
    egal(etat(jeu, true), sansMemoire, 'lignes d’avant : le reste de la carrière identique');
    assert.equal(jeu.bridge.vm.run('JSON.stringify(S.memoireJoueurs??null)'), duProfil, 'lignes d’avant : rien d’écrit pendant le rejeu');
  } finally { jeu.fermer(); }
});
