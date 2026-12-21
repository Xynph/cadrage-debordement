'use strict';
// Concurrence dans l'affaire de transfert, côté écrans (option A du directeur, 30/11/2026) : un club rival en lice à la
// réponse du club (A2) et au contrat (A3) : bandeau rival (écusson cliquable, « RIVAL »), deux surenchères en clic direct
// (notre montant, estimation du staff), « Se retirer », actions de l'étape masquées, aucun « Confirmer » ; clic sur un palier
// → rival écarté (ligne du fil) ou perdu ; se retirer → état fermé « Perdu » avec l'écusson du rival ; liste : « Perdu ».
// Godot réel + worker réel, carrière Monde jetable préparée par le vrai moteur (période ouverte et surprise forcées le temps
// de la préparation), vitesse maximale. Captures : CD_TRANSFERTS_CAPTURES=<dossier> (CD_TRANSFERTS_RESOLUTIONS=1920,2560).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_TRANSFERTS_CAPTURES || '';
const tailles = captures ? (process.env.CD_TRANSFERTS_RESOLUTIONS || '1920').split(',') : ['1280'];
const HAUTEURS = { 1280: 720, 1920: 1080, 2560: 1440 };

// Deux affaires d'achat avec un rival en lice : A à la réponse du club (étape 2), B au contrat (étape 3).
function preparer(profil) {
  const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const run = s => jeu.bridge.vm.run(s);
    const lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    const concurrence = o => run('Object.assign(nativeAffairesReglages.concurrence,' + JSON.stringify(o) + ')');
    // Période des mutations ouverte pendant la préparation seulement ; club à l'aise pour acheter (écrit dans la carrière).
    run(`calInterclub=()=>({ouverte:true,reouverture:null,raison:'',note:''});S.budgetTransferts.enveloppe=8e6;club().cash=3e7`);
    // Au club 102, les joueurs à 300 000 € et plus refusent de venir depuis l'écart de refus de 5 points (#1947) : XV relevé de
    // 6 points (comme godot-transferts-ecrans.cjs avant cet écart) pour qu'il reste des joueurs convoités qui acceptent.
    run('for(const p of club().players){p.rating=Math.min(95,p.rating+6);if(p.dev.potential<p.rating)p.dev.potential=p.rating;}');
    const cibles = lire(`(()=>{const m=nativeSystems.domain('interclubMarket');return m.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee>=300000&&c.fee<=2e6)
      .map(c=>{const dv=m.devisVendeur(c.id,c.clubId),r=m.rivauxDetail(dv);return {id:c.id,sellerId:c.clubId,plancher:dv.plancher,n:r.length};}).filter(c=>c.n>0&&careerContractYears(S.clubs[c.sellerId].players.find(p=>p.id===c.id))>=1).slice(0,2);})()`);
    assert.equal(cibles.length, 2, 'deux joueurs convoités par des clubs gérés');
    const offre = c => Math.ceil(c.plancher / 5000) * 5000;
    concurrence({ probaBase: { club: 1, contrat: 0 }, probaMax: 1 });
    let a = jeu.call('affaire_offre', { playerId: cibles[0].id, sellerId: cibles[0].sellerId, fee: offre(cibles[0]) }).meta.affaire;
    assert.equal(a.rival?.statut, 'en_lice', 'A : rival en lice à la réponse du club');
    assert.equal(a.etape, 2);
    const A = { id: a.id, rival: a.rival.clubId, nom: a.rival.nom };
    concurrence({ probaBase: { club: 0, contrat: 1 }, probaParRival: 0, probaParBesoin: 0 });
    let b = jeu.call('affaire_offre', { playerId: cibles[1].id, sellerId: cibles[1].sellerId, fee: offre(cibles[1]) }).meta.affaire;
    assert.equal(b.etape, 3, 'B : offre acceptée, contrat à négocier');
    let demande = jeu.call('affaire_devis_contrat', { id: b.id }).meta.devis.agent.demande;
    for (let k = 0; k < 3 && b.rival?.statut !== 'en_lice' && b.statut === 'a_traiter' && b.etape === 3; k++) {
      b = jeu.call('affaire_contrat', { id: b.id, salaire: Math.max(1000, Math.min(100000, demande.salaire)), saisons: demande.saisons }).meta.affaire;
      if (b.agent?.demande) demande = b.agent.demande;
    }
    assert.equal(b.rival?.statut, 'en_lice', 'B : rival en lice au contrat');
    jeu.call('save');
    return { club: A, contrat: { id: b.id, rival: b.rival.clubId, nom: b.rival.nom } };
  } finally { jeu.fermer(); }
}

for (const taille of tailles) {
  test('Écrans de transfert : rival en lice, surenchère, se retirer, perdu · ' + taille, { skip: !godot && 'SDK Godot requis' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-transferts-rival-'));
    try {
      const attendu = preparer(profil);
      const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', `${taille}x${HAUTEURS[taille] || 1080}`] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-transferts-rival.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_TRANSFERTS_CAPTURES: captures ? path.resolve(captures) : '', CD_TRANSFERTS_RESOLUTION: taille, CD_TRANSFERTS_ATTENDU: JSON.stringify(attendu) },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('TRANSFERTS_RIVAL '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('TRANSFERTS_RIVAL '.length));
      console.log('Rival dans l’affaire (Godot) : ' + rapport.checks + ' contrôles, issue de la surenchère : ' + rapport.issue);
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.ok(rapport.checks >= 40, 'contrôles : ' + rapport.checks);
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
