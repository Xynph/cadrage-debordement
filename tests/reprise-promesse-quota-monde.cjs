'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { test } = require('node:test');
const { gunzipSync } = require('node:zlib');
const M = require('./helpers/carriere-monde.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');
const { options, installer, fixture } = require('./helpers/profil-journal-prolongations.cjs');
const J = require('../native/engine/action-journal.cjs');
const { createStore, LIMITS } = require('../native/engine/profile-safety.cjs');

test('Monde : promesse de la base, sauvegarde et rentrée avec les copies de sécurité pleines', t => {
  const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-quota-promesse-'));
  t.after(() => fs.rmSync(dataDir, { recursive: true, force: true }));
  const origine = fixture.force;
  installer(dataDir, 'force', origine);
  const dossier = path.join(dataDir, 'PrototypeGodot');
  const fichier = path.join(dossier, 'donnees.json');
  const profil = JSON.parse(fs.readFileSync(fichier, 'utf8'));
  const saison = JSON.parse(profil.store['bdt-v1']);
  // Différence entre les deux profils complets publiés par 0e3c3a408 avant et après « Garder ».
  const delta = JSON.parse(gunzipSync(fs.readFileSync(path.join(__dirname, 'fixtures/profil-promesse-base.json.gz'))));
  for (const [chemin, valeur] of delta.modifications) {
    const objet = chemin.slice(0, -1).reduce((s, cle) => s[cle], saison);
    objet[chemin.at(-1)] = valeur;
  }
  profil.store['bdt-v1'] = JSON.stringify(saison);
  const texte = JSON.stringify(profil);
  assert.equal(J.sha256(texte), delta.profil, 'profil complet identique, octet pour octet, à la sauvegarde de la base');
  const decision = saison.manager.contractDesk.decisions.find(e => e.id === origine.id);
  assert.equal(decision.salary, 101000);

  // Le quota compte aussi les préparations interrompues à préserver. Elles remplissent les huit
  // emplacements sans imposer des centaines de Mo de sauvegardes à cette reproduction.
  const copies = path.join(dossier, 'Copies-securite');
  fs.mkdirSync(copies, { recursive: true });
  for (let i = 0; i < LIMITS.entries; i++) {
    const id = '00000000-0000-4000-8000-' + String(i).padStart(12, '0');
    fs.mkdirSync(path.join(copies, '.preparation-' + id));
  }
  const securite = createStore(dossier);
  const entrees = securite.project().entries.map(e => e.id);
  assert.equal(entrees.length, LIMITS.entries);
  const refus = [];
  for (const commande of ['save', 'next_season']) {
    fs.writeFileSync(fichier, texte);
    fs.writeFileSync(path.join(dossier, J.FILE), JSON.stringify({ journal: 1, base: delta.profil }) + '\n');
    const jeu = M.ouvrir({ ...options, dataDir });
    try {
      jeu.call('snapshot');
      const { run } = jeu.bridge.vm;
      if (commande === 'next_season') cloreSaison(run);
      const resultat = jeu.brut(commande, commande === 'next_season' ? { confirmed: true } : {});
      if (!resultat.ok) {
        refus.push(commande + ' : ' + resultat.error);
        continue;
      }
      const publie = JSON.parse(JSON.parse(fs.readFileSync(fichier, 'utf8')).store['bdt-v1']);
      assert.deepEqual(publie.manager.contractDesk.decisions.find(e => e.id === origine.id), decision);
      if (commande === 'next_season') {
        assert.equal(publie.season, saison.season + 1);
        assert.equal(publie.clubs[publie.club].players.find(p => p.id === origine.id).salary, 100000);
      }
      assert.deepEqual(securite.project().entries.map(e => e.id), entrees);
    } finally { jeu.fermer(); }
  }
  assert.deepEqual(refus, [], 'la sauvegarde et la rentrée réussissent chacune depuis la copie originale');
});
