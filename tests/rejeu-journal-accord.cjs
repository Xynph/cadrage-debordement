'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const journal = require('../native/engine/action-journal.cjs');
// Lignes écrites par les moteurs d'origine sur cette préparation déterministe.
// Seul l'en-tête (empreinte du profil recréé sur la machine de test) est recalculé.
const cas = require('./fixtures/journal-accord-libre.json');

const ouvrirPartie = dataDir => ouvrir({ dataDir, journal: true, savePolicy: 'mois',
  testVm: true, leanModel: true, hebdomadaire: true });
const racine = () => fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-rejeu-accord-'));
const retirer = dataDir => fs.rmSync(dataDir, { recursive: true, force: true });
let profil, base, fort;

before(() => {
  const dataDir = racine();
  const id = cas['0e3c3a408'].actions[0].p.playerId;
  const jeu = ouvrirPartie(dataDir);
  try {
    creer(jeu);
    jeu.bridge.vm.run(`club().cash = 30e6;
      budgetTransfertsEtat(true).enveloppe = 8e6;
      S.startingSalaries.calage[budgetLigue(S.club)] = 5;
      S.tonAgent = { version: 2, tons: {}, relations: { [agentJoueurId(${JSON.stringify(id)})]: -9 } };`);
    jeu.call('save');
    profil = fs.readFileSync(path.join(dataDir, 'PrototypeGodot', 'donnees.json'));
    base = journal.sha256(profil);
    // Nouvelle ligne de journal : le joueur visé refuse le club 102 tel quel (vedettes-petits-clubs.cjs). Même profil avec
    // un XV plus fort (+7 depuis l'écart de refus de 5 points, #1947 ; sa demande reste la même) pour qu'il vienne ; les journaux d'origine gardent leur profil.
    jeu.bridge.vm.run('for (const p of club().players.slice().sort((a, b) => b.rating - a.rating).slice(0, 15)) { p.rating += 7; if (p.dev) p.dev.potential = Math.max(p.dev.potential, p.rating); }');
    jeu.call('save');
    const renforce = fs.readFileSync(path.join(dataDir, 'PrototypeGodot', 'donnees.json'));
    fort = { profil: renforce, base: journal.sha256(renforce) };
  } finally {
    jeu.fermer();
    retirer(dataDir);
  }
});

function partie(t, depart = { profil, base }) {
  const dataDir = racine();
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier);
  const fichier = path.join(dossier, 'donnees.json');
  const disque = journal.createJournal(dossier);
  let jeu;
  const fermer = () => { jeu?.fermer(); jeu = undefined; };
  t.after(() => { fermer(); retirer(dataDir); });
  return {
    disque,
    ouvrir(actions = []) {
      fermer();
      fs.writeFileSync(fichier, depart.profil);
      disque.reset(depart.base, actions);
      jeu = ouvrirPartie(dataDir);
      return jeu;
    }
  };
}

for (const [origine, fixture] of Object.entries(cas)) {
  test(`Monde : accord, signature et consigne repris depuis ${origine}`, t => {
    const [offre, signature, consigne] = fixture.actions;
    const { playerId, salaire, saisons, prime } = offre.p;
    const support = partie(t);
    // Le moteur intermédiaire reste lisible quand son régime est explicite.
    const actions = origine === '1b502ecc1' ? fixture.actions.map(a => ({ ...a, contrats: -4 })) : fixture.actions;
    const jeu = support.ouvrir(actions);
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.alert, notice.replayed, notice.total], [false, 3, 3], notice.text);
    const { run } = jeu.bridge.vm;
    const a = JSON.parse(run(`JSON.stringify(S.affairesTransferts.affaires[${JSON.stringify(signature.p.id)}])`));
    assert.equal(a.statut, 'conclu');
    assert.deepEqual(a.accord, fixture.accord);
    assert.deepEqual(a.echanges, fixture.echanges);
    const signe = JSON.stringify(playerId);
    assert.equal(run(`player(${signe}).salary`), salaire);
    assert.equal(run(`player(${signe}).contractEnd`), saisons);
    assert.equal(run('club().cash'), 30e6 - prime);
    assert.equal(run('S.tactic'), consigne.p.attack);
    const apres = support.disque.read(base).actions;
    assert.deepEqual(apres.map(a => [a.s, a.e]), fixture.actions.map(a => [a.s, a.e]));
    assert.deepEqual(apres.map(a => a.contrats), actions.map(a => a.contrats));
  });
}

test('Monde : sans marque, le rejeu garde le calcul de main même si la prime est refusée', t => {
  const { actions } = cas['1b502ecc1'];
  const support = partie(t);
  const notice = support.ouvrir(actions).call('snapshot').meta.autosave.notice;
  assert.deepEqual([notice.alert, notice.replayed, notice.total], [true, 0, actions.length], notice.text);
  assert.match(notice.text, /Prime invalide.*journal conservé/u);
  assert.equal(support.disque.read(base).status, 'vide');
});

test('Monde : une nouvelle offre conserve son régime après reprise', t => {
  const support = partie(t, fort);
  const ouvert = support.ouvrir();
  // Piste B (21/12/2026) : ce libre serait titulaire chez nous et demande plus (surcoutTitulaire) ; le salaire de l'offre de
  // la base suit le même surcoût, pour rester au même écart de la demande (contre-offre de l'agent).
  const base0 = cas['0e3c3a408'].actions[0].p;
  const k = Number(ouvert.bridge.vm.run(`typeof surcoutTitulaire==='function'?surcoutTitulaire(S.market.find(p=>p.id===${JSON.stringify(base0.playerId)}),S):1`));
  const offre = { ...base0, salaire: Math.round(base0.salaire * k / 100) * 100 };
  const { affaire } = ouvert.call('affaire_contrat', offre).meta;
  assert.equal(affaire.etape, 3, 'les 52 semaines donnent une contre-offre pour ce salaire');
  assert.equal(affaire.echanges.at(-1).kind, 'contre');
  const actions = support.disque.read(fort.base).actions;
  assert.equal(actions[0].contrats, 3);
  const jeu = support.ouvrir(actions);
  const actuel = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.affairesTransferts.affaires[${JSON.stringify(affaire.id)}].echanges)`));
  assert.deepEqual(actuel, affaire.echanges);
});
