'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./monde-harness.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');

test('Fidji : quatre réponses honnêtes publient un seul bilan de +9 pour deux interventions', () => {
  const h = Monde.context(4242, { club: 62, bridge: { mandatoryPress: true } });
  try {
    // Déclenche le courrier d'arrivée dès la création, sans simuler les 25 semaines avant le premier match.
    h.run(`{const press=nativeSystems.domain('press'); press.observeInvitation({...press.context(S),club:0});}`);
    const p = JSON.parse(h.run('JSON.stringify(nativeSystems.domain("press").project())'));
    const questions = p.conference.questions;
    assert.ok(p.conference.required);
    assert.equal(questions.length, 4);
    const answers = questions.map(q => ({
      questionId: q.id, answerId: q.answers.find(a => a.tone === 'honest').id
    }));
    const ids = questions.map(q => q.journalist.id);
    const repeated = ids.find((id, i) => ids.indexOf(id) !== i);
    assert.equal(ids.filter(id => id === repeated).length, 2);
    assert.throws(() => h.run('nativeSystems.domain("press").guardProgress()'), /Réception/);
    const model = h.command('press_conference', { context: p.context, invitationId: p.conference.invitationId, answers });
    const { exchanges } = model.clubLife.press.lastOutcome;
    assert.equal(exchanges.length, new Set(ids).size);
    assert.deepEqual(exchanges.filter(e => e.journalistId === repeated).map(e => e.delta), [9]);
    h.run('nativeSystems.domain("press").guardProgress()');

    // Les extrémités restent cohérentes. Seule la borne de deux réponses (±12) est dépassée.
    const state = h.run('({...S,pressConference:JSON.parse(JSON.stringify(S.pressConference))})');
    const press = h.run('nativeSystems.domain("press")');
    const exchange = state.pressConference.lastOutcome.exchanges.find(e => e.journalistId === repeated);
    for (const delta of [-13, 13]) {
      exchange.delta = delta;
      exchange.after = exchange.before + delta;
      assert.throws(() => press.validate(state), /Retour de relation journaliste invalide/);
    }
  } finally { h.close(); }
});


const questionsArchive = require('../dist/press-question-bank.js').questions;

function archivesDeGabi() {
  const contexte = { season: 1, week: 0, club: 0 };
  const avant = { ...contexte, auto: true };
  const apres = { ...avant, slot: 'apres' };
  const ligne = (club, week, i, slot) => ({
    season: 1, week, club, ...(slot ? { slot } : {}), id: questionsArchive[i].id, answerId: 'r3'
  });
  const history = [ligne(0, 0, 0)];
  for (let i = 0; i < 4; i++) history.push(ligne(0, 0, i, 'apres'));
  // Remplit la fenêtre avec des contextes valides distincts, sans simuler 125 conférences.
  for (let club = 0; history.length < 500; club++) {
    for (const slot of [undefined, 'apres']) {
      for (let i = 0; i < 4 && history.length < 500; i++) history.push(ligne(club, 1, i, slot));
    }
  }
  return { history, avant, apres, nouvelle: ligne(98, 1, 1) };
}

test('Monde : le seuil de 500 conserve la délégation encore archivée et répare le profil ancien', async t => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-presse-gabi-'));
  const ouvrir = () => M.ouvrir({ testVm: true, dataDir, deferredCommits: true });
  const { history, avant, apres, nouvelle } = archivesDeGabi();
  let jeu = ouvrir();
  try {
    const m = jeu.reglerSaufPresse(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    assert.ok(m.clubLife.press.conference.required && m.clubLife.press.context.week > 1);
    jeu.bridge.vm.run('S.pressConference=' + JSON.stringify({ version: 1, history }) +
      '; S.pressDelegation=' + JSON.stringify({ version: 1, ordinary: 'adjoint', delegated: [avant, apres] }) +
      '; nativeSystems.domain("press").validate(S)');
    jeu.call('save');
    const fichier = path.join(dataDir, 'PrototypeGodot', 'donnees.json');
    const profil = JSON.parse(fs.readFileSync(fichier, 'utf8'));
    const verifierPublication = attendues => {
      const press = JSON.parse(jeu.bridge.vm.run('JSON.stringify(nativeSystems.domain("press").project())'));
      assert.ok(press.conference.required);
      const answers = press.conference.questions.map(q => ({
        questionId: q.id, answerId: q.answers.find(a => a.tone === 'cautious').id
      }));
      const resultat = jeu.call('press_conference', { context: press.context, invitationId: press.conference.invitationId, answers });
      assert.equal(resultat.clubLife.press.conference.required, false);
      assert.equal(jeu.bridge.vm.run('S.pressConference.history.length'), 500);
      assert.deepEqual(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.pressDelegation.delegated)')), attendues);
    };
    await t.test('éviction de la dernière réponse du créneau', () => {
      verifierPublication([apres]);
      assert.equal(jeu.bridge.vm.run("S.pressConference.history.filter(h => h.week === 0 && h.slot === 'apres').length"), 1);
    });
    jeu.bridge.close();

    await t.test('réouverture du profil déjà atteint', () => {
      // Reprend un profil réel juste avant la conférence, avec l'éviction déjà survenue sur l'ancien moteur.
      const etat = JSON.parse(profil.store['bdt-v1']);
      etat.pressConference.history = [...etat.pressConference.history.slice(1), nouvelle];
      profil.store['bdt-v1'] = JSON.stringify(etat);
      fs.writeFileSync(fichier, JSON.stringify(profil));
      jeu = ouvrir();
      assert.ok(jeu.call('snapshot').clubLife?.press, 'la carrière ancienne se rouvre');
      assert.deepEqual(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.pressDelegation.delegated)')), [apres]);
      // Référence récente ou inexistante à l'intérieur de la fenêtre conservée : la validation refuse toujours.
      assert.throws(() => jeu.bridge.vm.run(`{
        const s = { ...S, pressDelegation: { ...S.pressDelegation, delegated: [...S.pressDelegation.delegated,
          { season: 1, week: 2, club: S.club, auto: true }] } };
        nativeSystems.domain('press').validate(s);
      }`), /Conférence déléguée invalide/);
      // Un export signé de l'ancienne partie suit la même réparation après contrôle de son empreinte.
      const doc = JSON.parse(jeu.call('export').meta.exportText);
      doc.state.pressDelegation.delegated.unshift(avant);
      jeu.call('import', { text: signerExport(doc, jeu.bridge.vm) });
      assert.deepEqual(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.pressDelegation.delegated)')), [apres]);
      verifierPublication([]);
    });
  } finally { jeu.bridge.close(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});
