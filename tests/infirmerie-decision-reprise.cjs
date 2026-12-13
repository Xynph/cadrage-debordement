'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {createBridge} = require('../native/engine/worker.cjs');
const {settleClubMeetings} = require('./helpers/club-meetings.cjs');

const seed = 827381;
const rendezVous = model => model.clubLife.clubMeetings.scene;
const support = model => model.clubLife.clubSupport;

function ouvrir(dataDir, options = {}) {
  const bridge = createBridge({dataDir, seed, now: 1700000000000, testVm: true, ...options});
  let sequence = 0;
  const envoyer = (command, payload = {}) => bridge.handle({id: ++sequence, command, payload});
  function commande(command, payload) {
    const r = envoyer(command, payload);
    assert.equal(r.ok, true, command + ' : ' + r.error);
    return r.model;
  }
  return {bridge, vm: bridge.vm, commande, envoyer};
}

function preparer(jeu) {
  const {commande, vm} = jeu;
  settleClubMeetings(commande('new_career', {mode: 'world-champ', club: 0, detailedLeagues: []}), commande);
  assert.equal(vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
  // Deux cas voisins dans le même effectif. Le moteur ouvre lui-même les rendez-vous.
  const [blesse, reprise] = JSON.parse(vm.run(`JSON.stringify((() => {
    const [blesse, reprise] = S.clubs[S.club].players.filter(p => !p.injury && !p.medicalV68);
    blesse.injury = 2;
    reprise.condition = 70;
    reprise.physicalLoad = {version: 1, fatigue: 40, plan: 'normal'};
    reprise.medicalV68 = {version: 1, protocol: 'standard', stage: 'reprise'};
    return [blesse.id, reprise.id];
  })())`));
  const model = commande('auto_lineup');
  assert.equal(rendezVous(model)?.playerId, blesse, 'Le joueur blessé passe en premier');
  assert.ok(model.clubLife.clubMeetings.queue.some(e => e.kind === 'medical' && e.playerId === reprise));
  return {model, reprise};
}

function etat(vm, id) {
  return JSON.parse(vm.run(`JSON.stringify((() => {
    const {injury, condition, physicalLoad, medicalV68} = S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(id)});
    return {injury, condition, physicalLoad, medicalV68};
  })())`));
}

function verifier(dataDir) {
  let jeu = ouvrir(dataDir);
  try {
    const {commande, vm} = jeu;
    const {model, reprise: id} = preparer(jeu);
    const blessure = rendezVous(model);
    commande('medical_protocol', {context: blessure.context, id: blessure.playerId, protocol: 'standard'});
    const debut = commande('club_meeting_continue', {meetingId: blessure.id});
    const scene = rendezVous(debut);
    assert.equal(scene.kind, 'medical');
    assert.equal(scene.playerId, id);
    assert.equal(scene.completed, false);
    assert.ok(support(debut).medical.players.some(p => p.id === id && p.stage === 'reprise'));
    const avant = vm.run('JSON.stringify(S)'), graine = vm.seed();
    function restaurer() {
      vm.ctx.infRepriseAvant = avant;
      vm.run('S = JSON.parse(infRepriseAvant); delete globalThis.infRepriseAvant');
      vm.setSeed(graine);
    }

    for (const [choice, stage] of [['complet', 'termine'], ['progressif', 'progressif']]) {
      restaurer();
      commande('club_meeting_ack', {meetingId: scene.id});
      const travail = commande('club_meeting_continue', {meetingId: scene.id});
      assert.equal(rendezVous(travail), null);
      assert.equal(etat(vm, id).medicalV68.stage, 'reprise', 'Continuer laisse le joueur en reprise');
      commande('medical_return', {context: support(travail).context, id, choice});
      const temoin = etat(vm, id), graineApres = vm.seed();

      restaurer();
      const resultat = commande('medical_return', {context: scene.context, id: scene.playerId, choice});
      assert.equal(rendezVous(resultat)?.id, scene.id);
      assert.equal(rendezVous(resultat).completed, true);
      assert.deepEqual(rendezVous(resultat).decision, {command: 'medical_return', value: choice, stage, protocol: 'standard'});
      assert.ok(!support(resultat).medical.players.some(p => p.id === id && p.stage === 'reprise'));
      assert.deepEqual(etat(vm, id), temoin, 'Mêmes effets et même rechute éventuelle que dans Travail du club');
      assert.equal(vm.seed(), graineApres, 'Même état de la graine après la décision');
      const suite = commande('club_meeting_continue', {meetingId: scene.id});
      assert.notEqual(rendezVous(suite)?.id, scene.id);
      assert.deepEqual(suite.clubLife.clubMeetings.receipts.find(r => r.id === scene.id)?.decision, rendezVous(resultat).decision);
      console.log(`Monde · ${choice} : ${stage}, mêmes effets et graine, rendez-vous archivé`);
    }

    const joueurSauve = etat(vm, id);
    commande('save');
    const texte = commande('export').meta.exportText;
    commande('shutdown');
    jeu = ouvrir(dataDir);
    const verifierReprise = model => {
      assert.deepEqual(etat(jeu.vm, id), joueurSauve);
      assert.equal(rendezVous(model), null);
      assert.equal(model.clubLife.clubMeetings.receipts.find(r => r.id === scene.id)?.decision.value, 'progressif');
    };
    verifierReprise(jeu.commande('snapshot'));
    jeu.vm.run(`S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(id)}).condition = 42`);
    verifierReprise(jeu.commande('import', {text: texte}));
    console.log('Monde · save/reload et export/import : état et reçu conservés');

    assert.equal(jeu.vm.run(`(() => {
      const p = S.clubs[S.club].players.find(p => p.id === ${JSON.stringify(id)});
      const aujourdHui = CDWorldCareer.calendarToday(S);
      const match = CDWorldCareer.userFixture(S)?.date;
      p.medicalV68.stage = 'reprise';
      return nativeSystems.domain('clubSupport').commotion.diagnose(
        S, S.club, p, match > aujourdHui ? match : aujourdHui, 1, 'test-infirmerie');
    })()`), true);
    // Publier le cas de test avant les refus, qui restaurent le dernier état validé.
    const avecCommotion = jeu.commande('import', {text: jeu.commande('export').meta.exportText});
    assert.equal(rendezVous(avecCommotion), null);
    const medical = support(avecCommotion);
    assert.ok(medical.medical.commotions.some(p => p.id === id));
    assert.ok(!medical.medical.players.some(p => p.id === id));
    const avantRefus = etat(jeu.vm, id);
    for (const choice of ['progressif', 'complet']) {
      const refus = jeu.envoyer('medical_return', {context: medical.context, id, choice});
      assert.equal(refus.ok, false);
      assert.match(refus.error, /Protocole commotion/);
      assert.deepEqual(etat(jeu.vm, id), avantRefus);
    }
    console.log('Monde · commotion : les deux décisions sont refusées');
  } finally {
    jeu.bridge.close();
  }
}

if (process.argv[2] === '--prepare-godot') {
  const jeu = ouvrir(process.argv[3], {dailyCalendar: true, mandatoryPress: true, internationalCareer: true});
  try {
    preparer(jeu);
    jeu.commande('save');
  } finally {
    jeu.bridge.close();
  }
} else {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-infirmerie-reprise-'));
  try {
    verifier(dataDir);
    // Le moteur couvre déjà la décision. Ce contrôle rend visible le raccord manquant
    // sans démarrer Godot ; le scénario .gd vérifie les vrais clics.
    const vue = fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual/medical_room_view.gd'), 'utf8');
    assert.ok(/\bdirector\.command\(\s*"medical_return"/.test(vue), 'Infirmerie : aucun envoi de medical_return depuis la salle');
    console.log('Infirmerie · raccord medical_return présent');
  } finally {
    fs.rmSync(dataDir, {recursive: true, force: true});
  }
}
