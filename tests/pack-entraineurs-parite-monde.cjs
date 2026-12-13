'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { createHash } = require('node:crypto');
const { mock } = require('node:test');
const media = require('../native/engine/media-packs.cjs');
const { forDatabase } = require('../native/engine/staff.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');

const mode = 'world-champ';

function nouvelleCarriere(pack) {
  // La commande club_sheet appelle ces deux projections. Relire les 116 fiches par lot
  // évite de reconstruire aussi le Bureau, l'effectif et les calendriers à chaque fiche.
  let magasin;
  const creerMagasin = media.createStore;
  const capture = mock.method(media, 'createStore', (...args) => (magasin = creerMagasin(...args)));
  const jeu = ouvrir({ hebdomadaire: true, simulation: true, testVm: true });
  capture.mock.restore();
  try {
    if (pack) {
      const archive = archivePack(path.join(jeu.dataDir, 'parite.zip'), pack);
      const preview = jeu.call('pack_inspect', { path: archive, mode }).packs.preview;
      jeu.call('pack_install', { path: archive, mode, digest: preview.digest });
      jeu.call('pack_select', { scope: 'creation', mode, id: preview.id });
    }
    const model = jeu.call('new_career', { mode, club: 102 });
    const donnees = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.clubs.map(c => {
      const { id, coach, coachId } = nativeSystems.domain('clubSheet').sheet(c.id);
      return { id, coach, coachId };
    }))`));
    const fiches = donnees.map(fiche => magasin.projectExtra(fiche));
    const ouverte = jeu.call('club_sheet', { club: 102 }).clubSheet;
    assert.deepEqual(fiches[102], { id: ouverte.id, coach: ouverte.coach, coachId: ouverte.coachId });
    assert.equal(fiches.length, 116);
    const employes = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(S.staffCareer.people.flat()
      .filter(p => p.sourceStaffId && p.clubId !== null)
      .map(({ clubId, sourceStaffId, id, level }) => ({ clubId, sourceStaffId, id, level })))`));
    return { databaseId: model.meta.database.id, fiches, donnees, employes };
  } finally { jeu.fermer(); }
}

function packDeTest(base) {
  const { referenceRegistry } = forDatabase(base.databaseId);
  const titres = ['Head Coach', 'Coach', 'Responsable des avants', 'Assistant Head Coach', 'Academy Head Coach'];
  const noms = new Map(), staff = [];
  let anciens = 0, egalites = 0, echanges = 0;
  for (const club of referenceRegistry.clubs) {
    const membres = base.employes.filter(p => p.clubId === club.id);
    const titulaire = membres.find(p => p.id === base.fiches[club.id].coachId);
    const autres = membres.filter(p => p !== titulaire);
    const premier = autres.find((p, i) => autres.slice(i + 1).some(q => p.level === q.level));
    const seconds = premier && autres.filter(p => p.level === premier.level);
    if (premier) egalites++;
    if (titulaire && autres.length) echanges++;
    for (const [i, p] of club.members.entries()) {
      // Même pseudonyme pour deux homonymes, comme dans la table des remplacements de main.
      if (!noms.has(p.name)) noms.set(p.name, 'Brumeterre ' + club.id + '-' + i);
      let role = titres[i % titres.length];
      if (p.historical) { role = 'Manager général'; anciens++; }
      if (titulaire?.sourceStaffId === p.id) role = 'Directeur Sportif';
      if (autres[0]?.sourceStaffId === p.id || seconds?.some(q => q.sourceStaffId === p.id)) role = 'Head Coach';
      staff.push({ id: p.id, name: noms.get(p.name), role });
    }
  }
  assert.ok(anciens && egalites && echanges, 'anciens, concurrents à égalité et titulaires renommés');
  return { noms, pack: { schema: 'cd-identity-pack-v2', id: 'parite-brumeterre', name: 'Brumeterre',
    version: '1', databaseId: base.databaseId, rightsStatus: 'test-local', clubs: [], players: [], assets: [], staff } };
}

function comparer(libelle, attendu, obtenu) {
  const ecarts = obtenu.filter((f, i) => f.id !== attendu[i].id || f.coachId !== attendu[i].coachId || f.coach !== attendu[i].coach);
  const empreinte = createHash('sha256').update(JSON.stringify(obtenu)).digest('hex');
  console.log(libelle + ' : ' + (obtenu.length - ecarts.length) + '/' + obtenu.length + ' identiques ; SHA-256 ' + empreinte);
  assert.deepEqual(ecarts.map(f => f.id), [], 'clubs dont le titulaire ou le nom affiché a changé');
}

const base = nouvelleCarriere();
comparer('Sans pack', base.donnees, base.fiches);
const { noms, pack } = packDeTest(base);
const attendu = base.fiches.map(fiche => ({ ...fiche, coach: noms.get(fiche.coach) ?? fiche.coach }));
comparer('Avec pack, sans désignation', attendu, nouvelleCarriere(pack).fiches);
