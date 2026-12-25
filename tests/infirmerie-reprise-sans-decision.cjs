'use strict';
// Joueur « en reprise » sans décision du manager (enquête du 11/12/2026, partie B) : il y restait indéfiniment, alors qu'il
// joue déjà. Médical non confié au staff : à la séance qui suit sa reprise (une semaine), le médecin applique son conseil
// (reprise progressive), comme le fait déjà la délégation. Une décision du manager avant la séance l'emporte.
// Carrière Monde (club 9, cadence de la semaine : la séance tombe à chaque clôture de semaine), journal des actions.
//  1. blessé d'une semaine au suivi standard, reprise, rendez-vous lu sans décision, semaine suivante : reprise progressive,
//     plus listé « en reprise » ; export/import et rechargement du journal identiques ;
//  2. retour immédiat décidé par le manager avant la séance : il garde « termine » ;
//  3. carrière sauvegardée avant le correctif (lignes de journal sans la marque `repriseConseillee`) : rejouée à
//     l'identique de l'ancien moteur, le joueur reste en reprise.
process.env.CD_HARNAIS_COURRIER_LU ??= '1';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');

const dossiers = [];
after(() => { for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true }); });
const dossier = () => { const d = fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'rl27-reprise-sans-decision-')); dossiers.push(d); return d; };
// `preSaison: false` : la première clôture part du 17 août ; avec le programme de pré-saison, elle joue aussi les semaines
// d'été et le blessé est déjà passé par sa reprise (suivi vérifié par tests/programme-presaison.cjs).
const ouvrir = dataDir => M.ouvrir({ dataDir, testVm: true, hebdomadaire: true, partieJoueur: true, preSaison: false, journal: true, deferredCommits: true, savePolicy: 'mois' });

const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
const medical = (jeu, id) => lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)}).medicalV68??null`);
const enReprise = (model, id) => (model.clubLife.clubSupport?.medical?.players || []).some(p => p.id === id && p.stage === 'reprise');
// Empreinte des joueurs du club (dont l'état médical), de tous les clubs (E.empreinte) et de la graine.
const etat = jeu => ({ ...E.empreinte(jeu), club: lire(jeu, 'S.clubs[S.club].players.map(p=>[p.id,p.injury||0,p.condition,p.physicalLoad??null,p.medicalV68??null])') });
// Une semaine comme le manager : match joué (délégué) s'il y en a un, sinon clôture ; la séance tombe à la clôture.
const t0 = Date.now(), pas = m => console.log(m + ' (' + Math.round((Date.now() - t0) / 1000) + ' s)');
const semaine = (jeu, model) => jeu.regler(model.next ? M.jouerLeMatch(jeu, model) : jeu.call('finish_round'));

test('Reprise sans décision : le médecin tranche à la séance suivante ; décision du manager prioritaire ; anciennes carrières identiques', { timeout: 900000 }, () => {
  const partie = dossier();
  let jeu = ouvrir(partie), id, avant, graine, apres;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 9, start: 'premiers-clubs' }));
    assert.equal(lire(jeu, 'S.manager.delegation.medical===true'), false, 'médical non confié (réglage des carrières du jeu)');
    // Blessé d'une semaine ; le rendez-vous de blessure choisit le suivi standard. Sauvegarde complète : base du journal.
    id = lire(jeu, `(() => { const p = S.clubs[S.club].players.find(p => !p.injury && !p.medicalV68); p.injury = 1; return p.id; })()`);
    jeu.call('save');
    model = jeu.regler(jeu.call('auto_lineup'));
    assert.deepEqual(medical(jeu, id), { version: 1, protocol: 'standard', stage: 'blesse' });
    // Séance de la semaine : guéri, « en reprise » ; le rendez-vous de reprise est lu sans décider.
    for (let k = 0; k < 4 && medical(jeu, id).stage === 'blesse'; k++) model = semaine(jeu, model);
    assert.equal(medical(jeu, id).stage, 'reprise');
    assert.equal(lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)}).injury`), 0);
    assert.ok(enReprise(model, id), 'listé en reprise à l’infirmerie');
    assert.equal(model.clubLife.clubMeetings.receipts.find(r => r.kind === 'medical' && r.playerId === id && /:reprise:/.test(r.sourceKey))?.decision.value, 'maintain', 'rendez-vous de reprise lu sans décision');
    pas('reprise, rendez-vous lu sans décision');
    avant = jeu.bridge.vm.run('JSON.stringify(S)'); graine = jeu.bridge.vm.seed();

    // 1. Semaine suivante sans décision : reprise progressive conseillée par le médecin.
    model = semaine(jeu, model);
    assert.equal(medical(jeu, id).stage, 'progressif', 'reprise progressive à la séance suivante');
    assert.ok(!enReprise(model, id), 'plus listé en reprise');
    const lignes = E.lignes(partie).slice(1);
    assert.ok(lignes.length && lignes.every(l => l.c === 'set_tactics' || l.repriseConseillee === true), 'lignes marquées repriseConseillee');
    pas('semaine suivante : reprise progressive');
    apres = etat(jeu);
    E.couper(partie, partie + '-copie'); dossiers.push(partie + '-copie');
    const texte = jeu.call('export').meta.exportText;
    jeu.call('import', { text: texte });
    assert.deepEqual(etat(jeu), apres, 'export/import identique');

    // 2. Décision du manager avant la séance (retour immédiat) : le médecin ne la change pas.
    const restaurer = () => { jeu.bridge.vm.ctx.repriseAvant = avant; jeu.bridge.vm.run('S=JSON.parse(repriseAvant);delete globalThis.repriseAvant'); jeu.bridge.vm.setSeed(graine); };
    restaurer();
    model = jeu.call('snapshot');
    model = jeu.call('medical_return', { context: model.clubLife.clubSupport.context, id, choice: 'complet' });
    assert.equal(medical(jeu, id).stage, 'termine');
    model = semaine(jeu, model);
    assert.equal(medical(jeu, id).stage, 'termine', 'décision du manager gardée après la séance');
    // Référence de l'ancien moteur : même semaine sans la règle.
    restaurer();
    jeu.bridge.vm.run('globalThis.nativeAncienneReprise=true');
    semaine(jeu, jeu.call('snapshot'));
    jeu.bridge.vm.run('delete globalThis.nativeAncienneReprise');
    assert.equal(medical(jeu, id).stage, 'reprise', 'ancien moteur : reste en reprise');
    avant = etat(jeu);
    pas('retour immédiat gardé ; référence de l’ancien moteur');
  } finally { jeu.fermer(); }

  // Rechargement du journal (lignes marquées) : même carrière.
  const copie = partie + '-copie';
  // Copie pour le cas 3, avant la reprise de la copie (qui publie le profil et vide le journal) : lignes sans la marque.
  const ancienne = partie + '-ancienne';
  dossiers.push(ancienne);
  E.couper(copie, ancienne);
  const fichier = path.join(E.profil(ancienne), 'journal-actions.jsonl');
  const [entete, ...actions] = fs.readFileSync(fichier, 'utf8').split('\n').filter(Boolean);
  fs.writeFileSync(fichier, [entete, ...actions.map(l => { const a = JSON.parse(l); delete a.repriseConseillee; return JSON.stringify(a); })].join('\n') + '\n');
  jeu = ouvrir(copie);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.ok(notice && notice.replayed > 0 && notice.replayed === notice.total && !notice.alert, 'journal rejoué : ' + notice?.text);
    assert.deepEqual(etat(jeu), apres, 'journal rejoué identique');
    pas('journal rejoué identique');
  } finally { jeu.fermer(); }

  // 3. Même journal sans la marque (carrière d'avant le correctif) : rejoué comme l'ancien moteur.
  jeu = ouvrir(ancienne);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.ok(notice && notice.replayed > 0 && notice.replayed === notice.total && !notice.alert, 'journal ancien rejoué : ' + notice?.text);
    assert.equal(medical(jeu, id).stage, 'reprise', 'carrière d’avant : le joueur reste en reprise');
    assert.deepEqual(etat(jeu), avant, 'carrière d’avant rejouée à l’identique de l’ancien moteur');
    pas('carrière d’avant le correctif rejouée identique');
  } finally { jeu.fermer(); }
});
