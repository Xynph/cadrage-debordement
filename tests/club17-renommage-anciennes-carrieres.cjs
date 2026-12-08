'use strict';
// Club 17 renommé le 07/12/2026 (« Colomiers Aussonnelle XV », CAX). Les carrières Monde créées avant (code de main)
// se chargent, gardent l'ancien nom et se rejouent à l'identique ; seules les nouvelles carrières prennent le nouveau nom.
// Un pack d'identités (ici factice) qui renomme le club 17 le présente partout, ancien nom compris.
// Fixtures : monde-champ-17-main-43c8ab14b (club 17, veille de saison) et monde-champ-102-main-690a7ced4 (autre club).
// L'ancien nom n'est lu que dans les fixtures (aucun nom en clair ici).
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), zlib = require('node:zlib');
const { test } = require('node:test');
const media = require('../native/engine/media-packs.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const NOUVEAU = { name: 'Colomiers Aussonnelle XV', abbr: 'CAX' };
const racine = fs.mkdtempSync(path.join(process.env.CD_TEST_ROOT || os.tmpdir(), 'rl27-club17-test-'));
let seq = 0;
process.on('exit', () => fs.rmSync(racine, { recursive: true, force: true }));

const lireFixture = nom => JSON.parse(zlib.gunzipSync(fs.readFileSync(path.join(__dirname, 'fixtures', nom))).toString());
const etat = doc => JSON.parse(doc.store['bdt-v1']);
function poser(doc) {
  const dataDir = path.join(racine, 'c' + (++seq));
  fs.mkdirSync(path.join(dataDir, 'PrototypeGodot'), { recursive: true });
  fs.writeFileSync(path.join(dataDir, 'PrototypeGodot', 'donnees.json'), JSON.stringify(doc));
  return dataDir;
}
function archive(manifest) {
  const items = [['pack.json', Buffer.from(JSON.stringify(manifest))]]; let offset = 0; const blocks = [], central = [];
  for (const [name, data] of items) {
    const n = Buffer.from(name), l = Buffer.alloc(30), c = Buffer.alloc(46), crc = media.crc32(data);
    l.writeUInt32LE(0x04034b50); l.writeUInt16LE(20, 4); l.writeUInt16LE(0x800, 6); l.writeUInt32LE(crc, 14); l.writeUInt32LE(data.length, 18); l.writeUInt32LE(data.length, 22); l.writeUInt16LE(n.length, 26);
    c.writeUInt32LE(0x02014b50); c.writeUInt16LE(20, 4); c.writeUInt16LE(20, 6); c.writeUInt16LE(0x800, 8); c.writeUInt32LE(crc, 16); c.writeUInt32LE(data.length, 20); c.writeUInt32LE(data.length, 24); c.writeUInt16LE(n.length, 28); c.writeUInt32LE(offset, 42);
    blocks.push(l, n, data); central.push(c, n); offset += l.length + n.length + data.length;
  }
  const cd = Buffer.concat(central), end = Buffer.alloc(22); end.writeUInt32LE(0x06054b50); end.writeUInt16LE(items.length, 8); end.writeUInt16LE(items.length, 10); end.writeUInt32LE(cd.length, 12); end.writeUInt32LE(offset, 16);
  const file = path.join(racine, 'pack-' + (++seq) + '.zip'); fs.writeFileSync(file, Buffer.concat([...blocks, cd, end])); return file;
}
// Quelques jours de la préparation, mêmes gestes pour chaque carrière.
function avancer(jeu, jours = 3) {
  let m = jeu.regler(jeu.call('snapshot'));
  for (let i = 0; i < jours; i++) m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  return m;
}
const nomsClub17 = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify({name:S.clubs[17].name,abbr:S.clubs[17].abbr})'));
const PACK_NOM = 'Club Témoin Pack';
// Chemins du modèle dont un texte cite `nom` (clés comprises).
function chemins(v, nom, p = 'm', out = []) {
  if (typeof v === 'string') { if (v.includes(nom)) out.push(p); }
  else if (v && typeof v === 'object') for (const [k, x] of Object.entries(v)) { if (k.includes(nom)) out.push(p + '[clé]'); chemins(x, nom, p + '.' + k, out); }
  return out.slice(0, 20);
}
function avecPack(jeu, model) {
  const manifest = { schema: 'cd-identity-pack-v2', id: 'club17-temoin', name: 'Pack témoin', version: '1', databaseId: model.meta.champDatabase.id,
    rightsStatus: 'test-local', clubs: [{ id: 17, name: PACK_NOM }], players: [], staff: [], assets: [] };
  const brut = (command, payload) => jeu.call(command, { mode: 'world-champ', ...payload });
  const preview = brut('pack_inspect', { path: archive(manifest) }).packs.preview;
  brut('pack_install', { path: archive(manifest), digest: preview.digest });
  return jeu.regler(brut('pack_select', { id: preview.id, scope: 'career' }));
}

for (const [fixture, club] of [['monde-champ-17-main-43c8ab14b.json.gz', 17], ['monde-champ-102-main-690a7ced4.json.gz', 102]]) {
  test(`Ancienne carrière Monde (club ${club}) : se charge, garde l'ancien nom du club 17 et se rejoue à l'identique`, () => {
    const doc = lireFixture(fixture), ancien = etat(doc).clubs[17];
    assert.notEqual(ancien.name, NOUVEAU.name, 'la fixture porte l’identité d’avant le renommage');
    // Même carrière, identité du club 17 déjà au nouveau nom : le nom ne doit rien changer à la simulation.
    const doc2 = structuredClone(doc), s2 = etat(doc2);
    Object.assign(s2.clubs[17], NOUVEAU); doc2.store['bdt-v1'] = JSON.stringify(s2);
    const dirA = poser(doc);
    let a = ouvrir({ testVm: true, dataDir: dirA }), b = ouvrir({ testVm: true, dataDir: poser(doc2) });
    try {
      // Sans pack : chargement, ancien nom gardé et affiché.
      let m = a.regler(a.call('snapshot'));
      assert.equal(m.meta.mode, 'world');
      assert.equal(m.club.id, club, 'club de la sauvegarde');
      assert.deepEqual(nomsClub17(a), { name: ancien.name, abbr: ancien.abbr }, 'ancien nom gardé au chargement');
      if (club === 17) assert.equal(m.club.name, ancien.name, 'ancien nom affiché');
      // Hors catalogues de création (nouvelles carrières), le nouveau nom n'apparaît pas dans l'ancienne carrière.
      const affiche = structuredClone(m);
      for (const k of ['legacyCatalogue', 'worldCatalogue', 'pacificCatalogue', 'japanCatalogue', 'nationaleCatalogue', 'champCatalogue']) delete affiche.meta[k];
      assert.ok(!JSON.stringify(affiche).includes(NOUVEAU.name), 'le nouveau nom n’apparaît pas dans l’ancienne carrière');
      // Rejeu : mêmes gestes, même carrière qu'avec le nouveau nom (au nom près).
      avancer(a); avancer(b);
      assert.deepEqual(nomsClub17(a), { name: ancien.name, abbr: ancien.abbr }, 'ancien nom gardé après quelques jours');
      const sa = a.bridge.vm.run('JSON.stringify(S)'), sb = b.bridge.vm.run('JSON.stringify(S)');
      assert.ok(sa.includes(ancien.name));
      const ja = JSON.parse(sa.split(ancien.name).join(NOUVEAU.name));
      assert.equal(ja.clubs[17].abbr, ancien.abbr); ja.clubs[17].abbr = NOUVEAU.abbr;
      assert.deepEqual(ja, JSON.parse(sb), 'même carrière, au nom près');
      // Sauvegarde puis rechargement : toujours l'ancien nom (aucune réécriture).
      a.call('save'); a.call('shutdown'); a.fermer();
      a = ouvrir({ testVm: true, dataDir: dirA });
      m = a.regler(a.call('snapshot'));
      assert.deepEqual(nomsClub17(a), { name: ancien.name, abbr: ancien.abbr }, 'ancien nom gardé au rechargement');
      const avant = a.bridge.vm.run('JSON.stringify(S)');
      // Pack factice : le club 17 porte le nom du pack, l'ancien nom n'apparaît plus dans les textes ; carrière intacte.
      m = avecPack(a, m);
      const texte = JSON.stringify(m);
      assert.deepEqual(chemins(m, ancien.name), [], 'pack : aucun ancien nom dans le modèle affiché');
      assert.ok(texte.includes(PACK_NOM), 'pack : nom du pack affiché');
      if (club === 17) assert.equal(m.club.name, PACK_NOM);
      const apres = JSON.parse(a.bridge.vm.run('JSON.stringify(S)')), ref = JSON.parse(avant);
      delete apres.identityPack; delete ref.identityPack;
      assert.deepEqual(apres, ref, 'le pack ne modifie pas la carrière');
    } finally { a.fermer(); b.fermer(); }
  });
}

test('Nouvelle carrière au club 17 : nouveau nom, bonus de formation conservé', () => {
  const jeu = ouvrir({ testVm: true, dataDir: path.join(racine, 'nouvelle') });
  try {
    let m = creer(jeu, 17);
    assert.equal(m.club.name, NOUVEAU.name);
    assert.deepEqual(nomsClub17(jeu), NOUVEAU);
    assert.equal(jeu.bridge.vm.run('ACADEMY_TRAINING_WEIGHT[S.clubs[17].abbr]'), 2, 'bonus de formation du club 17');
    assert.equal(jeu.bridge.vm.run('ACADEMY_TRAINING_WEIGHT.CCX'), 2, 'ancien sigle (anciennes carrières, autre club) gardé');
    assert.equal(jeu.bridge.vm.run('S.clubs.filter(c=>c.abbr==="CAX").length'), 1, 'sigle unique');
    jeu.call('save'); jeu.call('shutdown'); jeu.fermer();
    const re = ouvrir({ testVm: true, dataDir: path.join(racine, 'nouvelle') });
    try { m = re.regler(re.call('snapshot')); assert.equal(m.club.name, NOUVEAU.name, 'nouvelle carrière rechargée'); } finally { re.fermer(); }
  } finally { jeu.fermer(); }
});
