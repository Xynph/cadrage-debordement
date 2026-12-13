'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

function continuer(jeu, modele) {
  const depart = jeu.regler(modele).meta.calendarToday;
  const suite = jeu.call('advance_until_event', { fromDate: depart, maxDays: 1 });
  assert.equal(suite.meta.advanceUntilEvent.days, 1);
  assert.notEqual(suite.meta.advanceUntilEvent.stop.kind, 'blocage');
  assert.ok(suite.meta.calendarToday > depart, 'Continuer a avancé la date');
  return suite;
}

test('Continuer reçoit le courrier de signature d’un joueur libre et valide la journée', () => {
  const jeu = ouvrir({ testVm: true, deferredCommits: true });
  try {
    let modele = creer(jeu);
    // Joueurs libres chers : au club 102 ils refusent tous de venir (vedettes-petits-clubs.cjs) ; hors sujet ici, neutralisé.
    jeu.bridge.vm.run("vedetteRefus=()=>''");
    modele = jeu.regler(jeu.call('preseason_advance', { fromDate: modele.meta.calendarToday, until: 'saison' }));
    assert.equal(jeu.bridge.vm.run('S.clubMail?.last'), modele.meta.calendarToday, 'la réception est déjà ouverte');
    jeu.bridge.vm.run('club().cash=3e7;budgetTransfertsEtat(true).enveloppe=8e6');
    const cible = jeu.call('snapshot').market.find(p => p.available && p.agent && p.salary >= 3000);
    assert.ok(cible, 'joueur libre disponible');
    const devis = jeu.call('affaire_devis_contrat', { playerId: cible.id }).meta.devis;
    const { salaire, saisons } = devis.agent.demande;
    const offre = jeu.call('affaire_contrat', { playerId: cible.id, salaire: Math.max(salaire, devis.paliers[0].salaire), saisons }).meta.affaire;
    assert.equal(offre.etape, 4);
    const affaire = jeu.call('affaire_signer', { id: offre.id }).meta.affaire;
    assert.equal(affaire.statut, 'conclu');
    const lireCourrier = () => JSON.parse(jeu.bridge.vm.run(
      `JSON.stringify(S.clubMail.mails.find(m => m.type === 'affaire_signature_libre' && m.affaire === ${JSON.stringify(affaire.id)}) ?? null)`));
    assert.equal(lireCourrier(), null, 'le courrier attend la prochaine réception');
    let courrier = null;
    for (let jour = 0; jour < 7 && !courrier; jour++) {
      modele = continuer(jeu, modele);
      courrier = lireCourrier();
    }
    assert.ok(courrier, 'signature libre reçue pendant une vraie avance de journée');
    assert.equal(courrier.date, modele.meta.calendarToday);
    jeu.call('save');
    assert.equal(Object.hasOwn(courrier, 'club'), false);
  } finally { jeu.fermer(); }
});

test('Une carrière enregistrée avec un courrier libre club -1 se recharge puis continue', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-continuer-lettre-libre-'));
  const demarrer = () => ouvrir({ dataDir, testVm: true });
  let jeu = demarrer();
  try {
    creer(jeu);
    jeu.bridge.vm.run("nativeSystems.domain('clubMail').recevoir(S, CDWorldCareer.calendarToday(S))");
    jeu.call('save');
    jeu.fermer();
    const fichier = path.join(dataDir, 'PrototypeGodot', 'donnees.json');
    const profil = JSON.parse(fs.readFileSync(fichier, 'utf8'));
    const carriere = JSON.parse(profil.store['bdt-v1']);
    const boite = carriere.clubMail;
    const p = carriere.clubs[carriere.club].players[0];
    const lettre = { id: 'mail-' + ++boite.seq, type: 'affaire_signature_libre', f: 0,
      date: boite.last, vars: { joueur: p.name, montant: '5 000 €' },
      player: p.id, affaire: 'a1', status: 'info', choice: null };
    boite.mails.push({ ...lettre, club: -1 });
    profil.store['bdt-v1'] = JSON.stringify(carriere);
    fs.writeFileSync(fichier, JSON.stringify(profil));
    jeu = demarrer();
    const modele = jeu.call('snapshot');
    assert.equal(modele.meta.recoveryRequired, false, modele.meta.profileError);
    const lireCourrier = () => JSON.parse(jeu.bridge.vm.run(
      `JSON.stringify(S.clubMail.mails.find(m => m.id === ${JSON.stringify(lettre.id)}) ?? null)`));
    assert.deepEqual(lireCourrier(), lettre);
    continuer(jeu, modele);
    jeu.call('save');
    assert.deepEqual(lireCourrier(), lettre, 'le courrier survit à la reprise puis à l’avance');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
