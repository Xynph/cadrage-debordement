'use strict';
// Rubrique facultative `berceaux` d'un fichier d'identités (données externes remplaçables, berceaux-identites.cjs) :
// une table externe fictive, aux noms d'essai visiblement inventés, remplace TOUS les bassins et clubs amateurs du jeu de
// base. La fiche d'un jeune ne montre plus aucun nom du jeu de base ; la partie (sauvegarde, graine) ne bouge pas ; sans
// la rubrique, la sortie reste celle du jeu de base. Le garde « aucun nom réel » (jeu-base-sans-nom-reel.cjs) ne porte
// que sur les fichiers du dépôt, donc sur le jeu de base.
const assert = require('node:assert/strict');
const path = require('node:path');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const rubriques = require('../native/engine/berceaux-identites.cjs');

const mode = 'world-champ', club = 0;
const base = [...rubriques.baseNames()];
const rubrique = { noms: base.map((de, i) => ({ de, vers: (i % 2 ? 'Cercle TESTEUR ' : 'Val TESTEUR ') + i })) };

// Validation pure.
{
  const ok = rubriques.ingest(rubrique);
  assert.equal(ok.counts.berceaux, base.length);
  assert.ok(rubriques.validateInstalled(ok.berceaux));
  assert.equal(rubriques.replacements(ok.berceaux).length, base.length);
  assert.deepEqual(rubriques.replacements(undefined), []);
  const un = { de: base[0], vers: 'Val TESTEUR' };
  for (const [label, raw] of [
    ['nom de départ inconnu', { noms: [{ de: 'Nom Inconnu', vers: 'X TESTEUR' }] }],
    ['doublon', { noms: [un, { ...un, vers: 'Autre TESTEUR' }] }],
    ['champ en plus (entrée)', { noms: [{ ...un, poids: 3 }] }],
    ['champ en plus (rubrique)', { noms: [un], autre: 1 }],
    ['liste vide', { noms: [] }],
    ['arrivée trop longue', { noms: [{ de: base[0], vers: 'x'.repeat(rubriques.MAX_NAME + 1) }] }],
    ['balise', { noms: [{ de: base[0], vers: '<b>X</b>' }] }],
    ['lien', { noms: [{ de: base[0], vers: 'https://exemple.test' }] }],
  ]) assert.throws(() => rubriques.ingest(raw), /Fichier refusé/, label);
  // Projection ciblée : seulement les champs du berceau, à l'égalité exacte.
  const m = { a: { berceau: base[0], clubFormateur: base[1], clubFormateurArticle: 'au ' }, texte: base[0] + ' ailleurs' };
  rubriques.presenter(m, ok.berceaux);
  assert.ok(m.a.berceau.includes('TESTEUR') && m.a.clubFormateur.includes('TESTEUR'), 'champs du berceau remplacés');
  assert.equal(m.texte, base[0] + ' ailleurs', 'autres textes intacts');
}

const jeu = ouvrir({ testVm: true, simulation: true, hebdomadaire: true });
try {
  const monde = jeu.call('new_career', { mode, club });
  const manifeste = extra => ({
    schema: 'cd-identity-pack-v2', id: 'berceaux-test', name: 'Berceaux de réception', version: '1', databaseId: monde.meta.database.id,
    rightsStatus: 'test-local', clubs: [], players: [], staff: [], assets: [], ...extra,
  });
  const inspecter = (nom, manifest) => jeu.call('pack_inspect', { path: archivePack(path.join(jeu.dataDir, nom + '.zip'), manifest), mode }).packs.preview;
  const fiches = () => (jeu.call('snapshot').decisions?.development?.academy || []).map(p => p.playerFacts).filter(f => f?.berceau);
  const nomsVus = () => fiches().flatMap(f => [f.berceau, f.clubFormateur]);
  const avant = nomsVus();
  assert.ok(avant.length >= 20 && avant.every(n => base.includes(n)), 'jeu de base : noms de berceaux.json');

  const sans = inspecter('sans', manifeste({}));
  assert.ok(!('berceauxIdentityVersion' in sans) && !('berceaux' in (sans.counts || {})));
  const avec = inspecter('avec', manifeste({ berceaux: rubrique }));
  assert.equal(avec.counts.berceaux, base.length);
  assert.notEqual(avec.digest, sans.digest);

  jeu.call('pack_install', { path: path.join(jeu.dataDir, 'sans.zip'), mode, digest: sans.digest });
  const etat = () => jeu.bridge.vm.run('JSON.stringify(S)'), graine = jeu.bridge.vm.seed();
  const avantEtat = etat();
  jeu.call('pack_select', { mode, scope: 'career', id: sans.id });
  assert.deepEqual(nomsVus(), avant, 'sans rubrique : présentation du jeu de base');

  jeu.call('pack_install', { path: path.join(jeu.dataDir, 'avec.zip'), mode, digest: avec.digest });
  jeu.call('pack_select', { mode, scope: 'career', id: avec.id });
  const apres = nomsVus();
  assert.equal(apres.length, avant.length);
  assert.deepEqual(apres.filter(n => base.includes(n)), [], 'aucun nom du jeu de base sur les fiches');
  assert.ok(apres.every(n => n.includes('TESTEUR')), 'noms de la table externe');
  const a = JSON.parse(avantEtat), b = JSON.parse(etat());
  assert.deepEqual(Object.keys({ ...a, ...b }).filter(k => JSON.stringify(a[k]) !== JSON.stringify(b[k]) && !/pack/i.test(k)), [], 'partie inchangée');
  assert.equal(jeu.bridge.vm.seed(), graine);
  jeu.call('pack_select', { mode, scope: 'career', id: 'base' });
  assert.deepEqual(nomsVus(), avant, 'retour au jeu de base');
  console.log('PASS rubrique berceaux : validation, empreinte, table externe complète, jeu de base intact');
} finally {
  jeu.fermer();
}
