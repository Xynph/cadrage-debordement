'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const journal = require('../native/engine/action-journal.cjs');
const systems = require('../native/engine/native-systems.cjs');

const options = { hebdomadaire: true, journal: true, testVm: true, leanModel: true };
const colomiers = 17;
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
const emploi = "nativeSystems.domain('staffEmployment').project()";

function ouvrirAvantRealignement(dataDir) {
  // Seul le classement des rôles change. Le moteur écrit lui-même le profil et les actions avec leurs graines.
  const bootstrap = systems.bootstrap;
  systems.bootstrap = () => {
    const source = bootstrap();
    const classement = 'const referenceRole=(s,title)=>completion.careerRole(title,originalRole(s,title));';
    assert.ok(source.includes(classement), 'classement des rôles à simuler');
    return source.replace(classement, 'const referenceRole=originalRole;');
  };
  try { return ouvrir({ ...options, dataDir }); }
  finally { systems.bootstrap = bootstrap; }
}

test('Monde : une signature ordinaire à Brive refuse le salaire du rôle historique', () => {
  const jeu = ouvrir({ ...options, leanModel: false });
  try {
    creer(jeu, 16); // Brive
    assert.equal(jeu.bridge.vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const { context, own } = lire(jeu, emploi);
    const membre = own.find(p => p.sourceKind === 'reference' && p.roleLabel === 'Avants');
    // Barème du staff (#1519) : le devis suit le rôle réel ; le tarif du rôle historique est refusé à la signature.
    const historique = lire(jeu, `(() => {
      const p = S.staffCareer.people.flat().find(x => x.id === ${JSON.stringify(membre?.id)});
      const role = CDStaffCareer.previousReferenceRole(S, p), b = nativeStaffWageBudget;
      const tarif = Math.round(b.salaireStaffCategorie(b.categorieStaff({ ...p, role }), CDWorldCareer.leagueId(S, S.club), p.level) * (1 + b.COTISATIONS) / wageForecastWeeks(S));
      return { role, tarif };
    })()`);
    assert.ok(historique.role && historique.role !== membre.role, 'rôle historique distinct du rôle réel');
    assert.ok(Number.isSafeInteger(membre.salary) && membre.salary > 0 && membre.salary !== historique.tarif, `devis ${membre.salary} € au barème du rôle réel, distinct du tarif historique ${historique.tarif} €`);
    const signer = { confirmed: true, context };
    jeu.call('staff_employment_enable', signer);
    const avant = jeu.bridge.vm.run('JSON.stringify(S)');
    const caisse = lire(jeu, 'club().cash');

    for (const salary of [200, historique.tarif]) {
      const refus = jeu.brut('staff_employment_adopt', { ...signer, staffId: membre.id, salary });
      assert.equal(refus.ok, false, `devis Avants à ${salary} € accepté malgré le tarif de ${membre.salary} €`);
      assert.equal(refus.error, 'Emploi rémunéré du staff : salaire du devis modifié.');
    }
    const refus = jeu.brut('staff_employment_adopt', { ...signer, staffId: membre.id, salary: historique.tarif });
    assert.equal(refus.error, 'Emploi rémunéré du staff : salaire du devis modifié.');
    assert.equal(lire(jeu, 'club().cash'), caisse);
    assert.ok(jeu.bridge.vm.run('JSON.stringify(S)') === avant, 'état de la carrière inchangé');
    console.log(`Avants : ${refus.error} État et caisse inchangés (${caisse} €).`);
  } finally { jeu.fermer(); }
});

test('Monde : le journal reprend les signatures au rôle historique et les décisions suivantes', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-rejeu-'));
  const partie = path.join(racine, 'partie');
  const coupure = path.join(racine, 'coupure');
  const dossier = dir => path.join(dir, 'PrototypeGodot');
  const profil = dir => fs.readFileSync(path.join(dossier(dir), 'donnees.json'));
  const commandes = ['staff_employment_adopt', 'staff_employment_renew', 'staff_employment_release', 'staff_employment_hire'];
  try {
    let attendu, staffId;
    const jeu = ouvrirAvantRealignement(partie);
    try {
      creer(jeu, colomiers);
      assert.equal(jeu.bridge.vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
      jeu.call('set_delegation', { key: 'contracts', enabled: false });
      const { context, own } = lire(jeu, emploi);
      const membre = own.find(p => p.sourceKind === 'reference' && /^directeur sportif$/i.test(p.roleLabel));
      assert.equal(membre?.role, 'coach');
      const { id, salary } = membre;
      staffId = id;
      const signer = (commande, payload = {}) => jeu.call(commande, { confirmed: true, context, ...payload });
      signer('staff_employment_enable');
      jeu.call('save');
      assert.equal(lire(jeu, 'S.staffEmployment.contracts.length'), 0);
      const avant = profil(partie);
      const caisse = lire(jeu, 'club().cash');

      signer(commandes[0], { staffId, salary });
      signer(commandes[1], { staffId, years: 3, salary });
      const devis = lire(jeu, emploi).own.find(p => p.id === staffId);
      assert.equal(devis.severance, 2 * salary);
      signer(commandes[2], { staffId, severance: devis.severance });
      signer(commandes[3], { candidateId: staffId, years: 1, salary });

      assert.ok(profil(partie).equals(avant), 'les actes figurent uniquement dans le journal');
      fs.cpSync(partie, coupure, { recursive: true });
      fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
      const note = journal.createJournal(dossier(coupure)).read(journal.sha256(profil(coupure)));
      assert.equal(note.status, 'rejouer');
      assert.deepEqual(note.actions.map(a => a.c), commandes);
      assert.equal(note.actions[0].p.salary, salary);

      jeu.call('save');
      attendu = lire(jeu, '({ contrats: S.staffEmployment.contracts, caisse: club().cash })');
      assert.equal(attendu.contrats.length, 1);
      assert.equal(attendu.contrats[0].role, 'coach');
      assert.equal(attendu.contrats[0].salary, salary);
      assert.equal(attendu.caisse, caisse - devis.severance);
    } finally { jeu.bridge.close(); }

    const repris = ouvrir({ ...options, dataDir: coupure });
    try {
      const notice = repris.call('snapshot').meta.autosave.notice;
      console.log(notice.text);
      assert.equal(notice.alert, false, notice.text);
      assert.equal(notice.total, commandes.length);
      assert.equal(notice.replayed, commandes.length);
      const membre = lire(repris, emploi).own.find(p => p.id === staffId);
      assert.equal(membre?.role, 'scout');
      assert.equal(membre.paidSalary, attendu.contrats[0].salary);
      assert.deepEqual(lire(repris, '({ contrats: S.staffEmployment.contracts, caisse: club().cash })'), attendu);
      console.log(`Contrat ${attendu.contrats[0].role} à ${membre.paidSalary} €, caisse identique (${attendu.caisse} €).`);
    } finally { repris.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
