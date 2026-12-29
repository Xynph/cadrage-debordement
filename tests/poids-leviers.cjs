'use strict';
// Poids des leviers d'argent (native/engine/poids-leviers.cjs, audit du 28/12/2026) : prix du billet, partenaire à la
// performance et projets pèsent jusqu'à ±10 % des recettes ; sans choix, ou sans la règle, rien ne change. Mode Monde (club 29).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const P = require('../native/engine/poids-leviers.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const R = P.REGLAGES;

test('Prix : neutre au prix d’usage, +1 au prix juste, −1 loin ; prix juste décalé dans les deux sens', () => {
  for (const sens of [0, 0.9]) for (const tirage of [0, 0.5, 1]) {
    const juste = P.rapportJuste(tirage, sens), d = Math.abs(Math.log(juste));
    assert.ok(d >= R.billets.decalage[0] - 1e-9 && d <= R.billets.decalage[1] + 1e-9 && (juste < 1) === (sens < 0.5));
    assert.ok(Math.abs(P.noteBillet(1, juste)) < 1e-9);
    assert.ok(P.noteBillet(juste, juste) > 0.999);
    assert.equal(P.noteBillet(juste < 1 ? 2 : 0.4, juste), -1);
  }
});

test('Partenaire : nul aux résultats attendus, plafonné à 10 % dans les deux sens', () => {
  const c = (points, joues = 30) => P.cumulPartenaire({ joues, points, attendu: 0.5, total: 30 });
  assert.equal(c(15), 0);
  assert.ok(Math.abs(c(21) - 0.1) < 1e-9 && Math.abs(c(9) + 0.1) < 1e-9);
  assert.equal(c(30), 0.1);
  assert.equal(c(0), -0.1);
  assert.ok(c(1, 1) > 0 && c(1, 1) < 0.1, 'une victoire ne donne pas toute la prime');
});

test('Projets : utiles si l’effectif en a besoin, surcoût sinon', () => {
  const { video, medical, logistique } = R.projets;
  assert.ok(P.noteProjet('video', video.milieu - 1) > 0 && P.noteProjet('video', video.milieu + 1) < 0);
  assert.ok(P.noteProjet('medical', medical.milieu + 0.05) > 0 && P.noteProjet('medical', 0) < 0);
  assert.ok(P.noteProjet('logistique', logistique.milieu + 3) > 0 && P.noteProjet('logistique', logistique.milieu - 3) < 0);
});

test('Carrière : règle posée à la création, écritures de la semaine, neutre sans choix ; sans la règle, rien', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, poidsLeviers: true }), sans = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    creer(jeu, 29);
    creer(sans, 29);
    assert.equal(sans.bridge.vm.run('S.poidsLeviers===undefined'), true);
    // La semaine d'argent, sur une copie de la caisse et du journal de compte.
    const semaine = (vm, prepare = '') => JSON.parse(vm.run(`(()=>{const g=JSON.stringify(S),avant=S.ledger.length?S.ledger[0]:null;${prepare};const n=club().cash;careerSponsorWeek(false);
      const lignes=S.ledger.slice(0,S.ledger.indexOf(avant)<0?undefined:S.ledger.indexOf(avant)),d=club().cash-n;const s=JSON.parse(g);for(const k of Object.keys(S))delete S[k];Object.assign(S,s);
      return JSON.stringify({d,lignes});})()`));
    const annuel = run('nativeClubBudget.recettes(budgetForces()).get(S.club)'), semaines = run('wageForecastWeeks()'), pas = R.billets.effet * annuel / semaines;
    assert.equal(semaine(jeu.bridge.vm).d, 0, 'aucun choix : aucun effet');
    const prix = p => `S.billetterie={version:1,saison:S.season,base:${p},abonnement:null,affiche:null,delegue:false}`;
    const ref = run('budgetPrixReference(club()).base'), juste = run('poidsLeviersJuste(club())');
    const bon = semaine(jeu.bridge.vm, prix(Math.max(1, Math.round(ref * juste)))), cher = semaine(jeu.bridge.vm, prix(ref * 3));
    assert.ok(bon.d > pas * 0.5 && bon.d <= pas + 100, 'bon prix : ' + bon.d);
    assert.ok(Math.abs(cher.d + pas) <= 100, 'prix trop cher : ' + cher.d);
    assert.match(cher.lignes[0].title, /Loges et hospitalités$/);
    assert.equal(semaine(sans.bridge.vm, prix(ref * 3)).d, 0, 'carrière sans la règle : aucun effet');
    // Projet lancé cette saison : écriture à son nom, rien la saison suivante.
    const projet = s => `S.v105to110={version:1,season:S.season,confidence:55,priority:'stabilite',missions:[],projects:[{kind:'logistique',started:${s},complete:false}],risks:[],history:[],spent:0};club().players.length=Math.min(club().players.length,30)`;
    const surcout = semaine(jeu.bridge.vm, projet('S.season'));
    assert.match(surcout.lignes[0].title, /Logistique · surcoût$/);
    assert.ok(Math.abs(surcout.d + R.projets.effet * annuel / semaines) <= 100);
    assert.equal(semaine(jeu.bridge.vm, projet('S.season-1')).d, 0);
    // Le conseil du staff vise le prix juste de la saison.
    assert.equal(run('budgetPrixOptimaux(club()).base'), Math.max(1, Math.round(ref * juste)));
    // Partenaire à la performance : point de départ noté à la signature, prime puis malus plafonnés.
    const partenaire = `S.phase='league';S.round=0;S.careerManagement.sponsor=null;if(!careerSponsorPick('performance'))throw Error('signature');`;
    const total = lire("S.worldMode.fixtures.filter(f=>f.phase==='league'&&(f.homeId===S.club||f.awayId===S.club)).length");
    assert.ok(total > 10);
    const lignes = r => r.lignes.filter(l => /de résultats du partenaire$/.test(l.title));
    assert.equal(lignes(semaine(jeu.bridge.vm, partenaire)).length, 0, 'aucun match joué');
    const gagne = lignes(semaine(jeu.bridge.vm, partenaire + `club().played+=${total};club().won+=${total}`)), perd = lignes(semaine(jeu.bridge.vm, partenaire + `club().played+=${total}`));
    assert.match(gagne[0].title, /Prime/);
    assert.ok(Math.abs(gagne[0].amount - 0.1 * annuel) <= 100);
    assert.match(perd[0].title, /Malus/);
    assert.ok(Math.abs(perd[0].amount + 0.1 * annuel) <= 100);
  } finally { jeu.fermer(); sans.fermer(); }
});

// Copie du dossier pendant la partie = coupure : le prix fixé après la création se rejoue depuis le journal.
test('Coupure : la carrière garde la règle et rejoue le prix fixé, à l’identique', () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-leviers-')), dataDir = path.join(dossier, 'a'), copie = path.join(dossier, 'b');
  fs.mkdirSync(dataDir);
  const options = { journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true };
  let jeu = ouvrir({ ...options, dataDir, poidsLeviers: true });
  try {
    creer(jeu, 29);
    const lire = s => jeu.bridge.vm.run('JSON.stringify(' + s + ')'), etat = () => [lire('S.poidsLeviers'), lire('S.billetterie'), lire('budgetConseils(club())')];
    jeu.call('club_ticket_price', { context: JSON.parse(lire("nativeSystems.domain('clubStrategy').project().context")), kind: 'base', prix: 11 });
    const avant = etat();
    assert.equal(JSON.parse(avant[0]).version, 1);
    assert.equal(JSON.parse(avant[1]).base, 11);
    fs.cpSync(dataDir, copie, { recursive: true, filter: f => !f.endsWith('profil.lock') });
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir: copie });
    jeu.call('snapshot');
    assert.deepEqual(etat(), avant);
  } finally { jeu.fermer(); fs.rmSync(dossier, { recursive: true, force: true }); }
});
