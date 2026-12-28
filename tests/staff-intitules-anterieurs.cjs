'use strict';
// Fonctions génériques du staff (data/names/fonctions-staffs-v1.json) : les registres publiés les portent, et une
// carrière créée avec les registres d'avant se charge, garde ses intitulés enregistrés et se rejoue à l'identique.
// Les intitulés d'avant ne sont écrits nulle part : ils sont lus dans l'historique git quand il est là (empreintes
// réelles vérifiées) ; sinon (copie sans historique) le même parcours est joué avec des intitulés fictifs.

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const { execFileSync } = require('node:child_process');
const path = require('node:path');
const { test } = require('node:test');
const staff = require('../native/engine/staff.cjs');
const systems = require('../native/engine/native-systems.cjs');
const modelDelta = require('../native/engine/model-delta.cjs');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

const { historique, anciens, fonctions, enregistre, restes, cite } = require('./helpers/intitules-anterieurs.cjs');

const EDITIONS = ['rugby-common-2026-10-31-v1', 'rugby-world-2026-11-08-v1', 'rugby-world-2026-11-09-pacific-v2',
  'rugby-world-2026-11-09-japan-v3', 'rugby-world-2026-11-09-nationale-v4', 'rugby-world-2026-11-09-champ-v5'];
const options = { hebdomadaire: true, testVm: true, leanModel: true, seed: 4242 };
// Même empreinte que la carrière du staff (staff-career.cjs).
const fnv = x => { let n = 2166136261; for (let i = 0; i < x.length; i++) n = Math.imul(n ^ x.charCodeAt(i), 16777619); return n >>> 0; };

// Les membres concernés dans les registres tels que le moteur les compose (objets modifiables en mémoire).
const membres = () => EDITIONS.flatMap(id => staff.forDatabase(id).registry.clubs.flatMap(c => c.members)).filter(p => fonctions.has(p.id));

const avecAnciens = action => {
  const lignes = membres();
  for (const p of lignes) p.role = anciens.get(p.id);
  try { return action(); }
  finally { for (const p of lignes) p.role = fonctions.get(p.id); }
};
// Sans historique, le moteur reçoit aussi les empreintes des intitulés fictifs ; avec, il garde les siennes.
function empreintesDuTest() {
  if (historique) return () => {};
  const bootstrap = systems.bootstrap;
  systems.bootstrap = () => {
    const source = bootstrap(), table = /INTITULES_ANTERIEURS=\{[^}]*\}/;
    assert.match(source, table);
    return source.replace(table, 'INTITULES_ANTERIEURS=' + JSON.stringify(Object.fromEntries([...anciens].map(([id, r]) => [id, fnv(enregistre(r))]))));
  };
  return () => { systems.bootstrap = bootstrap; };
}

test('Les registres publiés portent les fonctions génériques', () => {
  const vus = new Set();
  for (const p of membres()) { assert.equal(p.role, fonctions.get(p.id), p.id); vus.add(p.id); }
  assert.equal(vus.size, fonctions.size, 'chaque identifiant de la table existe');
});

test('Une carrière créée avec les registres d’avant se charge et se rejoue à l’identique', () => {
  console.log('Intitulés d’avant : ' + (historique ? 'lus dans l’historique git' : 'historique absent, intitulés fictifs'));
  assert.equal(anciens.size, fonctions.size);

  const retablir = empreintesDuTest();
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staffint-test-'));
  const [partie, copie] = ['partie', 'copie'].map(n => path.join(dossier, n));
  const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
  const concernes = jeu => lire(jeu, 'S.staffCareer.people.flat()').filter(p => fonctions.has(p.sourceStaffId));
  // Reprend la sauvegarde, joue deux matchs et rend l'état complet.
  const reprendre = dataDir => {
    const jeu = ouvrir({ ...options, dataDir });
    try {
      jouer(jeu, jeu.regler(jeu.call('snapshot')), 2);
      assert.equal(jeu.bridge.vm.run('CDStaffCareer.validate(S)'), true);
      const gardes = concernes(jeu);
      assert.ok(gardes.length > 0);
      for (const p of gardes) assert.equal(p.roleLabel, enregistre(anciens.get(p.sourceStaffId)), 'intitulé enregistré conservé');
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
    retablir();
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});

// La ligne envoyée à l'interface, comme la boucle du moteur : réponse différentielle puis remplacement d'affichage.
const ligne = (jeu, encodeur, r) => (jeu.bridge.handle.afficher ?? (x => x))(encodeur.encode(r, encodeur.revision()));

test('Une carrière d’avant n’affiche plus aucun ancien intitulé, dans tout ce que le moteur envoie à l’écran', () => {
  const retablir = empreintesDuTest();
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staffint-ecran-'));
  try {
    for (const [club, matchs] of [[8, 1], [34, 16]]) {
      const dataDir = path.join(dossier, String(club));
      avecAnciens(() => {
        const jeu = ouvrir({ ...options, dataDir });
        try { creer(jeu, club); jeu.call('save'); } finally { jeu.fermer(); }
      });
      // Modèle complet, comme le jeu.
      const jeu = ouvrir({ ...options, leanModel: false, dataDir });
      try {
        const vus = new Set(), brut = jeu.bridge.handle, encodeur = modelDelta.createEncoder();
        let reponses = 0, conseils = 0;
        // Chaque valeur affichée est partie dans une ligne : balayer les lignes suffit.
        const espion = demande => {
          const r = brut(demande), envoyee = ligne(jeu, encodeur, r);
          reponses++;
          if (cite(envoyee)) vus.add(demande.command + ' ' + restes(JSON.parse(envoyee)).map(c => c.replace(/[.][0-9]+(?=[.]|$)/g, '.n')).join(' '));
          if (r.model?.selection?.staffAdvice?.conseils?.some(c => c.texte.startsWith('Ton '))) conseils++;
          return r;
        };
        jeu.bridge.handle = Object.assign(espion, brut);
        jouer(jeu, jeu.regler(jeu.call('snapshot')), matchs);
        assert.ok(reponses > 3, 'parcours joué');
        assert.deepEqual([...vus], [], 'club ' + club);
        if (club === 34) assert.ok(conseils > 0, 'le conseil du staff a bien cité une fonction');
        const enregistres = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.staffCareer.people.flat())'));
        assert.ok(restes(enregistres).length > 0, 'la carrière garde ses intitulés enregistrés');
        // L'export de la carrière part tel quel.
        const r = brut({ id: 999999, command: 'export', payload: {} });
        assert.equal(r.ok, true, r.error);
        const texte = r.model.meta.exportText;
        assert.ok(restes([texte]).length > 0);
        assert.equal(JSON.parse(ligne(jeu, modelDelta.createEncoder(), r)).patch.sub.meta.set.exportText, texte, 'export intact');
      } finally { jeu.fermer(); }
    }
    // La vraie boucle du moteur (programme lancé par le jeu).
    const sortie = execFileSync(process.execPath, [path.resolve(__dirname, '../native/engine/worker.cjs'), '--data-dir', path.join(dossier, '8')],
      { input: ['snapshot', 'shutdown'].map((command, id) => JSON.stringify({ id, command, payload: {} }) + '\n').join(''), maxBuffer: 1 << 28 }).toString().trim().split('\n').map(l => JSON.parse(l));
    assert.equal(sortie[0].ok, true, sortie[0].error);
    assert.deepEqual(restes(sortie), [], 'sortie du programme');
  } finally {
    retablir();
    fs.rmSync(dossier, { recursive: true, force: true });
  }
});

test('Une carrière neuve ne paie aucun balayage des réponses', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staffint-neuve-'));
  const jeu = ouvrir({ ...options, leanModel: false, dataDir });
  try {
    creer(jeu, 34);
    const texte = JSON.stringify([...anciens.values()]);
    jeu.call('snapshot');
    // Seule la règle « Gabi seul adjoint » (28/12) touche encore la ligne : aucun remplacement d'intitulés n'est préparé.
    assert.equal(jeu.bridge.handle.afficher(texte), staff.titresAdjoint(texte), 'aucun remplacement préparé');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
