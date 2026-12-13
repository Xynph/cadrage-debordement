'use strict';
// Demande unique d'une recrue et anciennes parties (marque de journal `vRecrue`, 04/12/2026) :
//  - une ligne écrite par le moteur de main (sans marque) se rejoue avec la règle de main (aucun plancher, liste à
//    actuel × 1,05) : la carrière reprise est celle de la partie continue de main ; la réécriture du journal à la reprise
//    laisse ces lignes sans marque ;
//  - les nouvelles lignes portent vRecrue 1 ; la même ligne rejouée avec la règle neuve donne la même affaire : seule la demande
//    d'ouverture affichée change, l'accord et les contre-demandes de l'agent restent ceux de main (périmètre réduit du 05/12) ;
//  - les masses salariales des clubs IA ne bougent pas : règle neuve et règle de main donnent les mêmes effectifs, salaires
//    et caisses au bit près (le recrutement IA est la PR 3).
// Carrière Monde, Béziers (petit club de Pro D2), vitesse max.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const BEZIERS = 14;
const lecteur = jeu => s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
// Joueur du Top 14 le mieux noté, achetable, dont l'agent demandait (règle de main) moins que son salaire actuel.
const CHOIX = `(()=>{const L=S.worldMode.leagues,c=nativeSystems.domain('interclubMarket').project().candidates
  .filter(x=>!x.releaseReason&&x.reason!=='Il vise un club plus ambitieux'&&!x.clause&&x.niveauCalcule&&L.elite.members.includes(x.clubId))
  .sort((a,b)=>b.niveauCalcule.niveau-a.niveauCalcule.niveau||(a.id<b.id?-1:1));
  globalThis.nativeReglesRecrueJournal=0;
  try{const x=c.find(x=>{const p=S.clubs[x.clubId].players.find(q=>q.id===x.id);return affairesDemandeRecrue(p)<p.salary;});return {id:x.id,sellerId:x.clubId,fee:x.fee};}
  finally{delete globalThis.nativeReglesRecrueJournal;}})()`;
const ETAT = `({affaires:S.affairesTransferts??null,ton:S.tonAgent??null,cash:S.clubs.map(c=>c.cash),budget:S.budgetTransferts??null})`;

test('Journal de main sans marque vRecrue : rejoué selon la règle de main, laissé sans marque', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-demande-unique-journal-'));
  const dataDir = path.join(racine, 'jeu'), dir = path.join(dataDir, 'PrototypeGodot');
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, journal: true, deferredCommits: true, savePolicy: 'mois', dataDir });
  try {
    M.creer(jeu, BEZIERS);
    const lire = lecteur(jeu);
    jeu.bridge.vm.run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
    jeu.call('save');
    const c = lire(CHOIX), args = { playerId: c.id, sellerId: c.sellerId };
    const neuve = lire(`nativeSystems.domain('interclubMarket').project().candidates.find(x=>x.id===${JSON.stringify(c.id)}).salary`);
    // Partie de main : même moteur, règle de main posée comme le rejeu d'une ligne sans marque.
    jeu.bridge.vm.run('globalThis.nativeReglesRecrueJournal=0');
    let demandeMain;
    try {
      jeu.call('affaire_devis', args);
      const a = jeu.call('affaire_offre', { ...args, fee: Math.ceil(c.fee * 1.08 / 10000) * 10000 }).meta.affaire;
      assert.equal(a.etape, 3);
      const devis = jeu.call('affaire_devis_contrat', { id: a.id }).meta.devis;
      demandeMain = devis.agent.demande.salaire;
      jeu.call('affaire_contrat', { id: a.id, salaire: Math.max(1000, Math.round(demandeMain * 0.93 / 100) * 100), saisons: devis.agent.demande.saisons });
    } finally { jeu.bridge.vm.run('delete globalThis.nativeReglesRecrueJournal'); }
    assert.notEqual(demandeMain, neuve, 'la règle neuve change la demande de ce joueur');
    const continue_ = lire(ETAT);
    continue_.graine = jeu.bridge.vm.seed();
    const lignes = fs.readFileSync(path.join(dir, FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l));
    const actions = lignes.filter(l => l.c);
    assert.deepEqual(actions.map(l => l.c), ['affaire_offre', 'affaire_contrat'], 'les décisions sont au journal (devis : lecture seule)');
    assert.deepEqual([...new Set(actions.map(l => l.vRecrue))], [1], 'les nouvelles lignes portent vRecrue 1');
    // Copie de la sauvegarde avec un journal « de main » (lignes sans vRecrue), puis la même avec la marque neuve.
    const copier = (nom, ligne) => {
      const d = path.join(racine, nom, 'PrototypeGodot');
      fs.mkdirSync(d, { recursive: true });
      fs.copyFileSync(path.join(dir, 'donnees.json'), path.join(d, 'donnees.json'));
      fs.writeFileSync(path.join(d, FILE), lignes.map(l => JSON.stringify(l.c ? ligne(l) : l)).join('\n') + '\n');
      return path.join(racine, nom);
    };
    const main = copier('main', l => { const { vRecrue, ...reste } = l; return reste; });
    const reprise = M.ouvrir({ testVm: true, hebdomadaire: true, journal: true, deferredCommits: true, savePolicy: 'mois', dataDir: main });
    try {
      const notice = reprise.call('snapshot').meta.autosave.notice;
      assert.ok(notice, 'la reprise du journal est signalée');
      assert.deepEqual([notice.replayed, notice.total, notice.alert], [actions.length, actions.length, false], notice.text);
      const etat = lecteur(reprise)(ETAT);
      etat.graine = reprise.bridge.vm.seed();
      assert.deepEqual(etat, continue_, 'carrière de la partie continue de main');
      const reecrit = fs.readFileSync(path.join(main, 'PrototypeGodot', FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
      assert.deepEqual(reecrit.map(l => Object.hasOwn(l, 'vRecrue')), actions.map(() => false), 'lignes de main laissées sans marque');
    } finally { reprise.fermer(); }
    // Les mêmes lignes marquées vRecrue 1 se rejouent avec la règle neuve : même affaire, même carrière (acceptation de main).
    const marque = copier('marque', l => l);
    const autre = M.ouvrir({ testVm: true, hebdomadaire: true, journal: true, deferredCommits: true, savePolicy: 'mois', dataDir: marque });
    try {
      autre.call('snapshot');
      const etat = lecteur(autre)(ETAT);
      etat.graine = autre.bridge.vm.seed();
      assert.deepEqual(etat, continue_, 'réponse de l’agent identique à main sous vRecrue 1');
    } finally { autre.fermer(); }
  } finally {
    jeu.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});

test('Masses salariales des clubs IA identiques au bit près (règle neuve / règle de main)', { timeout: 1800000 }, () => {
  const partie = main => {
    const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
    try {
      if (main) jeu.bridge.vm.run('globalThis.nativeReglesRecrueJournal=0');
      let model = M.creer(jeu, BEZIERS);
      const lire = lecteur(jeu);
      // Le manager consulte la liste chaque semaine (la demande neuve est calculée), sans rien acheter.
      for (let k = 0; k < 4; k++) { model = M.jouer(jeu, model, 1); lire(`nativeSystems.domain('interclubMarket').project().candidates.length`); }
      return { ...lire(`({semaine:S.economy.week,clubs:S.clubs.filter(c=>c.id!==S.club).map(c=>[c.id,c.cash,c.players.map(p=>[p.id,p.salary,p.contractEnd])]),transferts:S.economy.transfers})`), graine: jeu.bridge.vm.seed() };
    } finally { jeu.fermer(); }
  };
  const neuve = partie(false), main = partie(true);
  assert.ok(neuve.semaine > 0);
  assert.deepEqual(neuve, main);
});
