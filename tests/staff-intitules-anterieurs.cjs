'use strict';
// Fonctions génériques du staff (data/names/fonctions-staffs-v1.json) : les registres publiés les portent, et une
// carrière créée avec les registres d'avant se charge, garde ses intitulés enregistrés et se rejoue à l'identique.
// Les intitulés d'avant ne sont écrits nulle part : ils sont lus dans l'historique git quand il est là (empreintes
// réelles vérifiées) ; sinon (copie sans historique) le même parcours est joué avec des intitulés fictifs.

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const staff = require('../native/engine/staff.cjs');
const systems = require('../native/engine/native-systems.cjs');
const baseNames = require('../scripts/base-names.cjs');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

const racine = path.resolve(__dirname, '..');
// Dernière version de main dont les registres portaient les intitulés d'avant.
const AVANT = 'f3b4fee3a';
const FICHIERS = ['world-staff-registry.json', 'world-pacific-staff-extension.json'];
const EDITIONS = ['rugby-common-2026-10-31-v1', 'rugby-world-2026-11-08-v1', 'rugby-world-2026-11-09-pacific-v2',
  'rugby-world-2026-11-09-japan-v3', 'rugby-world-2026-11-09-nationale-v4', 'rugby-world-2026-11-09-champ-v5'];
const fonctions = baseNames.staffRoles();
const options = { hebdomadaire: true, testVm: true, leanModel: true, seed: 4242 };
// Même nettoyage et même empreinte que la carrière du staff (staff-career.cjs).
const enregistre = x => x.replace(/&/g, ' et ').slice(0, 160);
const fnv = x => { let n = 2166136261; for (let i = 0; i < x.length; i++) n = Math.imul(n ^ x.charCodeAt(i), 16777619); return n >>> 0; };

function anciensDeLHistorique() {
  const anciens = new Map();
  try {
    for (const fichier of FICHIERS) {
      const texte = execFileSync(process.env.CD_GIT || 'git', ['-C', racine, 'show', AVANT + ':native/engine/' + fichier],
        { maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] }).toString();
      for (const p of JSON.parse(texte).clubs.flatMap(c => c.members)) if (fonctions.has(p.id)) anciens.set(p.id, p.role);
    }
  } catch { return null; }
  return anciens;
}

// Les membres concernés dans les registres tels que le moteur les compose (objets modifiables en mémoire).
const membres = () => EDITIONS.flatMap(id => staff.forDatabase(id).registry.clubs.flatMap(c => c.members)).filter(p => fonctions.has(p.id));

test('Les registres publiés portent les fonctions génériques', () => {
  const vus = new Set();
  for (const p of membres()) { assert.equal(p.role, fonctions.get(p.id), p.id); vus.add(p.id); }
  assert.equal(vus.size, fonctions.size, 'chaque identifiant de la table existe');
});

test('Une carrière créée avec les registres d’avant se charge et se rejoue à l’identique', () => {
  const historique = anciensDeLHistorique();
  const anciens = historique ?? new Map([...fonctions].map(([id, role], i) => [id, 'Ancienne fonction ' + i + ' ' + role]));
  console.log('Intitulés d’avant : ' + (historique ? 'lus dans l’historique git' : 'historique absent, intitulés fictifs'));
  assert.equal(anciens.size, fonctions.size);

  // Sans historique, le moteur reçoit les empreintes des intitulés fictifs ; avec, il garde les siennes.
  const bootstrap = systems.bootstrap;
  if (!historique) systems.bootstrap = () => {
    const source = bootstrap(), table = /INTITULES_ANTERIEURS=\{[^}]*\}/;
    assert.match(source, table);
    return source.replace(table, 'INTITULES_ANTERIEURS=' + JSON.stringify(Object.fromEntries([...anciens].map(([id, r]) => [id, fnv(enregistre(r))]))));
  };

  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staffint-test-'));
  const [partie, copie] = ['partie', 'copie'].map(n => path.join(dossier, n));
  const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
  const concernes = jeu => lire(jeu, 'S.staffCareer.people.flat()').filter(p => fonctions.has(p.sourceStaffId));
  const avecAnciens = action => {
    const lignes = membres();
    for (const p of lignes) p.role = anciens.get(p.id);
    try { return action(); }
    finally { for (const p of lignes) p.role = fonctions.get(p.id); }
  };
  // Reprend la sauvegarde, joue deux matchs et rend l'état complet.
  const reprendre = dataDir => {
    const jeu = ouvrir({ ...options, dataDir });
    try {
      jouer(jeu, jeu.regler(jeu.call('snapshot')), 2);
      assert.equal(jeu.bridge.vm.run('CDStaffCareer.validate(S)'), true);
      const gardes = concernes(jeu);
      assert.ok(gardes.length > 0);
      for (const p of gardes) assert.equal(p.roleLabel, enregistre(anciens.get(p.sourceStaffId)), 'intitulé enregistré conservé');
      if (historique) {
        const affiches = lire(jeu, 'CDStaffCareer.project().teams').flatMap(t => t.members).filter(p => fonctions.has(p.sourceStaffId));
        const model = staff.applyCareerPresentation({ clubLife: { staffCareer: { active: true, teams: [{ members: affiches }] } } });
        for (const p of model.clubLife.staffCareer.teams[0].members)
          assert.equal(p.roleLabel, enregistre(fonctions.get(p.sourceStaffId)).replace('  et  ', ' & '), 'libellé affiché générique');
      }
      return jeu.bridge.vm.run('JSON.stringify(S)');
    } finally { jeu.fermer(); }
  };
  try {
    avecAnciens(() => {
      const jeu = ouvrir({ ...options, dataDir: partie });
      try {
        creer(jeu, 8);
        assert.equal(concernes(jeu).length, fonctions.size, 'les carrières neuves recopient les intitulés');
        jeu.call('save');
      } finally { jeu.fermer(); }
    });
    fs.cpSync(partie, copie, { recursive: true });
    const avant = avecAnciens(() => reprendre(partie));
    const apres = reprendre(copie);
    assert.ok(avant === apres, 'état complet identique avec les registres d’avant et les registres actuels');
  } finally {
    systems.bootstrap = bootstrap;
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});
