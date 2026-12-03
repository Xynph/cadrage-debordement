'use strict';

const assert = require('node:assert/strict');
const { fixture, installer, options } = require('./helpers/profil-journal-prolongations.cjs');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { before, after, test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

let racine;
before(() => {
  racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-journal-prolongations-'));
});

after(() => {
  if (racine) fs.rmSync(racine, { recursive: true, force: true });
});

function verifierJournal(dataDir, commandes, graine) {
  const dossier = path.join(dataDir, 'PrototypeGodot');
  const [entete, ...lignes] = fs.readFileSync(path.join(dossier, J.FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
  assert.equal(entete.base, J.sha256(fs.readFileSync(path.join(dossier, 'donnees.json'))));
  assert.deepEqual(lignes.map(l => l.c).filter(c => commandes.includes(c)), commandes, 'les actions réussies par la base sont encore sur disque');
  assert.equal(lignes.at(-1).e, graine);
  return lignes.length;
}

function reprendre(jeu, total, graine) {
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.equal(notice.alert, false, notice.text);
  assert.equal(notice.total, total);
  assert.equal(notice.replayed, total, notice.text);
  assert.equal(jeu.bridge.vm.seed(), graine, 'même graine après la dernière action');
  assert.doesNotThrow(() => jeu.bridge.vm.run('validateCareer(S)'));
}

test('Ancien journal Monde : contre-offre à 112 000 € et toutes les décisions suivantes', () => {
  const aReprendre = path.join(racine, 'contre-offre');
  const { id, journal } = fixture.contre;
  assert.deepEqual(fixture.contre.contreOffre, { status: 'counter', salary: 112000 });
  const graine = journal.at(-1).e, hebdomadaire = true;
  installer(aReprendre, 'contre', fixture.contre);
  verifierJournal(aReprendre, ['extend_contract', 'set_delegation', 'set_delegation'], graine);

  const apres = M.ouvrir({ ...options, dataDir: aReprendre, hebdomadaire });
  try {
    reprendre(apres, 3, graine);
    const { run } = apres.bridge.vm;
    const joueur = JSON.stringify(id);
    const offre = JSON.parse(run(`JSON.stringify(S.economy.talks[talkKey(${joueur}, 'renew')])`));
    assert.equal(offre.status, 'counter');
    assert.equal(offre.acceptedSalary, 100000);
    assert.equal(offre.salaireHistorique, fixture.contre.contreOffre.salary);
    assert.match(offre.message, /112\D000/u);
    assert.equal(run(`nativeModel().squad.find(p => p.id === ${joueur}).renewal.negotiation.salary`), fixture.contre.contreOffre.salary);
    assert.equal(run(`S.economy.relationLog.find(e => e.playerId === ${joueur} && e.kind === 'offer').salaireHistorique`), fixture.contre.contreOffre.salary);
    assert.equal(run(`S.economy.relationLog.find(e => e.playerId === ${joueur} && e.kind === 'offer').minimum`), 100000);
    assert.equal(run('S.manager.delegation.contracts'), true);
    assert.equal(run('S.manager.delegation.training'), false);
  } finally { apres.fermer(); }
});

test('Ancien journal Monde : le courrier de mars permet encore de prolonger le cadre laissé partir', () => {
  const aReprendre = path.join(racine, 'directeur');
  const { id, mail, journal, salaireCourant, decision: origine } = fixture.force;
  assert.deepEqual(fixture.force.decisionInitiale, { d: 'libere', raison: 'budget' });
  assert.equal(origine.salary, fixture.force.demande);
  const graine = journal.at(-1).e, fin = origine.end, prime = origine.fee;
  installer(aReprendre, 'force', fixture.force);
  const total = verifierJournal(aReprendre, ['set_delegation', 'advance_day', 'club_mail_reply'], graine);

  const apres = M.ouvrir({ ...options, dataDir: aReprendre });
  try {
    reprendre(apres, total, graine);
    const { run } = apres.bridge.vm;
    const joueur = JSON.stringify(id);
    const decision = JSON.parse(run(`JSON.stringify(S.manager.contractDesk.decisions.find(e => e.id === ${joueur}))`));
    assert.deepEqual([decision.d, decision.etat, decision.salary, decision.end, decision.fee], ['libere', 'force', origine.salary, fin, prime]);
    assert.equal(run(`club().players.find(p => p.id === ${joueur}).salary`), salaireCourant);
    assert.equal(run(`club().players.find(p => p.id === ${joueur}).contractEnd`), fin);
    const lettre = JSON.parse(run(`JSON.stringify(S.clubMail.mails.find(m => m.id === ${JSON.stringify(mail.id)}))`));
    assert.equal(run('club().cash'), fixture.force.cash);
    const titre = JSON.stringify('Prolongation : ' + origine.name);
    assert.deepEqual(JSON.parse(run(`JSON.stringify(S.ledger.filter(l => l.title === ${titre}))`)), fixture.force.ecritures);
    assert.deepEqual([lettre.type, lettre.status, lettre.choice, lettre.player], ['ds_depart', 'repondu', 'garder', id]);
  } finally { apres.fermer(); }
});
