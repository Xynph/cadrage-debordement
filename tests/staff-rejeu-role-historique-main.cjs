'use strict';
// Journal écrit par main d'avant le barème du staff (#1519) : une signature faite avant le réalignement des rôles
// se rejoue au montant d'origine (ancien tarif du rôle historique). La remise au barème ne vient qu'ensuite, à la paie.
// Le journal « main » est fabriqué par le moteur lui-même : ancien barème et ancienne paie le temps des décisions,
// puis les trois repères de paie du staff retirés des lignes, comme dans un journal écrit avant cette version.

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
const REPERES = ['paieStaffMonde', 'staffWage', 'staffForfait'];
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
const emploi = "nativeSystems.domain('staffEmployment').project()";

function ouvrirAvantRealignement(dataDir) {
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

test('Monde : journal de main, signature d’avant le réalignement rejouée au montant d’origine', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-rejeu-main-'));
  const partie = path.join(racine, 'partie');
  const coupure = path.join(racine, 'coupure');
  const dossier = dir => path.join(dir, 'PrototypeGodot');
  const profil = dir => fs.readFileSync(path.join(dossier(dir), 'donnees.json'));
  try {
    let attendu, staffId, salary;
    const jeu = ouvrirAvantRealignement(partie);
    try {
      creer(jeu, colomiers);
      assert.equal(jeu.bridge.vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
      jeu.call('set_delegation', { key: 'contracts', enabled: false });
      const { context } = lire(jeu, emploi);
      jeu.call('staff_employment_enable', { confirmed: true, context });
      jeu.call('save');
      // Moteur de main : ancien barème du staff, ancienne paie Monde, pas de forfait de renfort.
      jeu.bridge.vm.run('nativeLegacyStaffWage=true;nativeAnciennePaieStaffMonde=true;nativeAncienForfaitStaff=true;');
      const membre = lire(jeu, emploi).own.find(p => p.sourceKind === 'reference' && /^directeur sportif$/i.test(p.roleLabel));
      assert.equal(membre?.role, 'coach');
      ({ id: staffId, salary } = membre);
      assert.equal(salary, 500, 'ancien tarif du rôle historique (coach)');
      const avant = profil(partie);
      const caisse = lire(jeu, 'club().cash');
      jeu.call('staff_employment_adopt', { confirmed: true, context: lire(jeu, emploi).context, staffId, salary });
      assert.ok(profil(partie).equals(avant), 'la signature figure uniquement dans le journal');
      attendu = lire(jeu, '({ contrats: S.staffEmployment.contracts, caisse: club().cash })');
      assert.equal(attendu.contrats.length, 1);
      assert.equal(attendu.contrats[0].salary, salary, 'signature à l’ancien tarif');
      assert.equal(attendu.contrats[0].wageBasis, undefined, 'contrat de main, sans barème');
      assert.equal(attendu.caisse, caisse);

      fs.cpSync(partie, coupure, { recursive: true });
      fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
      const fichier = path.join(dossier(coupure), 'journal-actions.jsonl');
      const lignes = fs.readFileSync(fichier, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
      const decisions = lignes.filter(l => typeof l.c === 'string');
      assert.deepEqual(decisions.map(l => l.c), ['staff_employment_adopt']);
      assert.ok(decisions.every(l => REPERES.every(r => r in l)), 'repères posés par cette version');
      for (const l of decisions) for (const r of REPERES) delete l[r];
      fs.writeFileSync(fichier, lignes.map(l => JSON.stringify(l) + '\n').join(''));
      assert.equal(journal.createJournal(dossier(coupure)).read(journal.sha256(profil(coupure))).status, 'rejouer');
    } finally { jeu.bridge.close(); }

    const repris = ouvrir({ ...options, dataDir: coupure });
    try {
      const notice = repris.call('snapshot').meta.autosave.notice;
      console.log(notice.text);
      assert.equal(notice.alert, false, notice.text);
      assert.equal(notice.replayed, 1);
      assert.deepEqual(lire(repris, '({ contrats: S.staffEmployment.contracts, caisse: club().cash })'), attendu, 'rejeu au montant d’origine');
      const membre = lire(repris, emploi).own.find(p => p.id === staffId);
      assert.equal(membre.role, 'scout', 'rôle réaligné après le rejeu');
      assert.ok(membre.paidSalary > salary, `remise au barème ensuite : ${salary} € signés, ${membre.paidSalary} € à la prochaine paie`);
      console.log(`Signé ${salary} €, rejoué ${attendu.contrats[0].salary} €, payé ${membre.paidSalary} € à la prochaine paie.`);
    } finally { repris.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
