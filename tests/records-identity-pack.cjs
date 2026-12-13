'use strict';
// Rubrique facultative `records` des packs d'identités : noms des records et légendes d'avant carrière.
// Noms d'essai visiblement inventés. Sans la rubrique, la sortie reste identique au bit près.
const assert = require('node:assert/strict');
const fs = require('node:fs'), path = require('node:path'), os = require('node:os');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const media = require('../native/engine/media-packs.cjs');
const records = require('../native/engine/records-identities.cjs');
const hist = require('../native/engine/records-historiques.json');

const mode = 'world-champ', club = 0;
const recordman = hist.clubs[club].records.matchs.nom;
const legende = hist.clubs[club].legendes.find(l => l.nom !== recordman).nom;
const rubrique = { noms: [{ de: recordman, vers: 'Alpha TESTEUR' }, { de: legende, vers: 'Bravo TESTEUR' }] };

// Validation pure.
{
  const ok = records.ingest(rubrique);
  assert.equal(ok.counts.records, 2);
  assert.ok(records.validateInstalled(ok.records));
  assert.deepEqual(records.replacements(ok.records), [[recordman, 'Alpha TESTEUR'], [legende, 'Bravo TESTEUR']]);
  assert.deepEqual(records.replacements(undefined), []);
  const base = { de: recordman, vers: 'Alpha TESTEUR' };
  for (const [label, raw] of [
    ['nom de départ inconnu', { noms: [{ de: 'Nom Inconnu', vers: 'X TESTEUR' }] }],
    ['doublon', { noms: [base, { ...base, vers: 'Autre TESTEUR' }] }],
    ['champ en plus (entrée)', { noms: [{ ...base, poste: 'Ailier' }] }],
    ['champ en plus (rubrique)', { noms: [base], autre: 1 }],
    ['liste vide', { noms: [] }],
    ['pas une liste', { noms: { [recordman]: 'X TESTEUR' } }],
    ['trop d’entrées', { noms: Array.from({ length: records.MAX_ENTRIES + 1 }, () => base) }],
    ['arrivée vide', { noms: [{ de: recordman, vers: '' }] }],
    ['arrivée trop longue', { noms: [{ de: recordman, vers: 'x'.repeat(records.MAX_NAME + 1) }] }],
    ['balise', { noms: [{ de: recordman, vers: '<b>X</b>' }] }],
    ['lien', { noms: [{ de: recordman, vers: 'https://exemple.test' }] }],
  ]) assert.throws(() => records.ingest(raw), /Fichier refusé/, label);
  assert.throws(() => records.validateInstalled({ noms: [{ de: recordman, vers: 'A', x: 1 }] }), /Fichier refusé/);
}

const jeu = ouvrir({ testVm: true, simulation: true, hebdomadaire: true });
try {
  const monde = jeu.call('new_career', { mode, club });
  const dbId = monde.meta.database.id;
  const manifeste = extra => ({
    schema: 'cd-identity-pack-v2', id: 'records-test', name: 'Records de réception', version: '1', databaseId: dbId,
    rightsStatus: 'test-local', clubs: [], players: [], staff: [], assets: [], ...extra,
  });
  const inspecter = (nom, manifest) => jeu.call('pack_inspect', { path: archivePack(path.join(jeu.dataDir, nom + '.zip'), manifest), mode }).packs.preview;
  const texte = () => JSON.stringify(jeu.call('snapshot').recordsClub);
  const avantTout = texte();
  assert.ok(avantTout.includes(recordman), 'le jeu de base présente le nom d’origine');

  // (d) l’empreinte dépend de la rubrique ; (a) sans rubrique, métadonnées inchangées.
  const sans = inspecter('sans', manifeste({}));
  assert.ok(!('recordsIdentityVersion' in sans) && !('records' in (sans.counts || {})));
  const avec = inspecter('avec', manifeste({ records: rubrique }));
  assert.equal(avec.counts.records, 2);
  const autre = inspecter('autre', manifeste({ records: { noms: [rubrique.noms[0]] } }));
  assert.notEqual(avec.digest, autre.digest);
  assert.notEqual(avec.digest, sans.digest);

  // (a) pack sans rubrique : sortie identique à celle du jeu de base.
  jeu.call('pack_install', { path: path.join(jeu.dataDir, 'sans.zip'), mode, digest: sans.digest });
  const etat = () => jeu.bridge.vm.run('JSON.stringify(S)'), graine = jeu.bridge.vm.seed();
  const avantEtat = etat();
  jeu.call('pack_select', { mode, scope: 'career', id: sans.id });
  assert.equal(texte(), avantTout, 'pack sans rubrique : sortie identique');
  // (b) pack avec rubrique : noms remplacés, sauvegarde et graine inchangées.
  jeu.call('pack_install', { path: path.join(jeu.dataDir, 'avec.zip'), mode, digest: avec.digest });
  jeu.call('pack_select', { mode, scope: 'career', id: avec.id });
  const apres = texte();
  assert.ok(!apres.includes(recordman) && !apres.includes(legende), 'noms d’origine absents');
  assert.ok(apres.includes('Alpha TESTEUR'), 'record remplacé');
  const cles = () => JSON.parse(etat());
  const a = JSON.parse(avantEtat), b = cles();
  const diff = Object.keys({ ...a, ...b }).filter(k => JSON.stringify(a[k]) !== JSON.stringify(b[k]));
  assert.deepEqual(diff.filter(k => !/pack/i.test(k)), [], 'état de la partie inchangé hors choix du pack');
  assert.equal(jeu.bridge.vm.seed(), graine);
  jeu.call('pack_select', { mode, scope: 'career', id: 'base' });
  assert.equal(texte(), avantTout, 'retour au jeu de base : sortie identique');
  console.log('PASS rubrique records : validation, empreinte, sans rubrique identique, noms remplacés');
} finally {
  jeu.fermer();
}
