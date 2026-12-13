'use strict';
// Composition « comme FM » (03/12/2026), partie 6/12 : suites tests/feuille-fm*.cjs, aides dans helpers/feuille-fm-commun.cjs.
const { test } = require('node:test');
const { assert, createHash, M, skipMatchTalk, ventes, mutations, VIDE, run, lire, feuille, jeunes, creer, monde, JOUR_DU_MATCH, SANS_PILIER_GAUCHE, TEMOIN_MESSAGES } = require('./helpers/feuille-fm-commun.cjs');

test('Staff : impasse née de la séance d’avant-match, le staff appelle un jeune et le match part', () => monde({ hebdomadaire: true }, jeu => {
  M.jusquAuMatch(jeu, creer(jeu, 'staff', 0));
  run(jeu, `{
    const seance=trainWeek;
    trainWeek=function(){
      const deja=S.trained;
      const result=seance();
      if(!deja){${SANS_PILIER_GAUCHE}}
      return result;
    };
  }`);
  const r = jeu.brut('begin_match');
  assert.equal(r.ok, true, r.error);
  assert.ok(r.model.live, 'le staff complète : coup d’envoi');
  assert.equal(r.model.meta.feuilleMessage, undefined, 'pas de « Complète la feuille » au manager qui ne compose pas');
  assert.ok(jeunes(jeu).length > 0, 'un jeune du centre couvre le poste');
  assert.equal(lire(jeu, 'S.manager.inbox.some(m=>m.title==="Renfort du centre")'), true, 'le staff le dit');
}));

test('Vides : le moteur utilise le comblement dès qu’il est disponible', () => monde({ hebdomadaire: true }, jeu => {
  let model = creer(jeu, 'vides');
  assert.equal(model.meta.feuilleMode, 'vides');
  assert.equal(model.decisions.delegation.lineup, false);
  if (!run(jeu, 'typeof nativePositionAptitudes.comblerFeuille==="function"')) {
    assert.deepEqual(feuille(jeu), VIDE, 'le lot moteur attend le comblement');
    jeu.call('train', { mode: 'repos' });
    assert.deepEqual(feuille(jeu), VIDE);
    return;
  }
  assert.equal(model.selection.valid, true);
  const avant = feuille(jeu);
  const couverture = lire(jeu, 'S.reserves.find(id=>slotEligible(player(id),0))');
  // Titulaire blessé et retiré : sinon, resté apte hors des 23, il revient légitimement compléter le banc.
  run(jeu, 'player(S.lineup[0]).injury=4;S.lineup[0]=null;');
  model = jeu.call('train', { mode: 'repos' });
  assert.equal(model.selection.valid, true);
  const apres = feuille(jeu), banc = avant.indexOf(couverture);
  assert.equal(apres[0], couverture);
  assert.ok(!avant.includes(apres[banc]));
  assert.ok(avant.every((id, i) => i === 0 || i === banc || id === apres[i]));
}));

test('Partie reprise par le joueur : sans réglage, elle passe en manuel, feuille intacte', () => {
  const dossier = require('node:fs').mkdtempSync(require('node:path').join(require('node:os').tmpdir(), 'rl27-compofm-reprise-'));
  try {
    let avant, avantStaff;
    monde({ hebdomadaire: true, dataDir: dossier }, jeu => {
      creer(jeu);
      run(jeu, 'S.lineup[3]=null;');
      jeu.call('save'); // commande du jeu : écriture réelle (save() de la VM est différé en simulation)
      avant = feuille(jeu);
      assert.equal(run(jeu, 'S.manager.delegation.feuille'), undefined);
    });
    // Carrière de test rouverte sans partieJoueur : reste historique (sur une copie : sa réparation du chargement
    // comble la feuille et l'enregistre, comme avant la composition « comme FM »).
    const copie = dossier + '-historique';
    require('node:fs').cpSync(dossier, copie, { recursive: true });
    try {
      monde({ hebdomadaire: true, dataDir: copie }, jeu => {
        assert.equal(jeu.call('snapshot').meta.feuilleMode, 'historique');
      });
    } finally { require('node:fs').rmSync(copie, { recursive: true, force: true }); }
    monde({ hebdomadaire: true, dataDir: dossier, partieJoueur: true }, jeu => {
      const model = jeu.call('snapshot');
      assert.equal(model.meta.feuilleMode, 'manuel');
      assert.deepEqual(feuille(jeu), avant, 'feuille ni vidée ni modifiée');
      assert.equal(run(jeu, '!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
      run(jeu, 'S.manager.delegation.lineup=true;delete S.manager.delegation.feuille;');
      jeu.call('save');
      avantStaff = feuille(jeu);
    });
    monde({ hebdomadaire: true, dataDir: dossier, partieJoueur: true }, jeu => {
      assert.equal(jeu.call('snapshot').meta.feuilleMode, 'staff', 'composition déjà confiée au staff : gardée');
      assert.deepEqual(feuille(jeu), avantStaff);
    });
  } finally { require('node:fs').rmSync(dossier, { recursive: true, force: true }); }
});
