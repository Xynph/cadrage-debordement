'use strict';
// Club créé côté moteur (« Créer mon club », club-cree.cjs) : champ facultatif `clubCree` de new_career contrôlé
// strictement ; identité posée dans la carrière et dans la présentation ; histoire et palmarès vides ; division,
// budget, effectif, rival, capacité et président conservés ; aucun fichier de personnalisation ne l'écrase ; ancien
// nom, sigle, stade et ville absents de ce que le moteur rend ; sauvegarde relue à l'identique ; descente, montée et
// changement de club du manager : le club créé reste créé. La saison entière jouée : tests/club-cree-saison.cjs.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const clubCree = require('../native/engine/club-cree.cjs');
const { ouvrir, jouer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');
const { fiche, fuites } = require('./helpers/club-cree.cjs');

// Contrôle strict hors moteur.
{
  const ok = clubCree.valider(fiche(0));
  assert.equal(ok.version, 1);
  assert.equal(ok.sigle, 'MCX');
  assert.equal(clubCree.valider(fiche(0, { sigle: 'mcx' })).sigle, 'MCX');
  assert.equal(clubCree.valider(fiche(0, { surnom: '' })).surnom, '');
  assert.deepEqual(clubCree.verifier(ok, 116), ok);
  const refus = (plus, motif) => assert.throws(() => clubCree.valider(fiche(0, plus)), motif, JSON.stringify(plus));
  refus({ extra: 1 }, /champ extra/);
  refus({ clubId: -1 }, /club remplacé/);
  refus({ nom: 'XV' }, /nom/);
  refus({ nom: 'A'.repeat(33) }, /nom/);
  refus({ nom: '<b>Club</b>' }, /nom/);
  refus({ nom: 'Club  XV' }, /nom/);
  refus({ nom: 'Club XV ' }, /nom/);
  refus({ sigle: 'A' }, /sigle/);
  refus({ sigle: 'ABCDE' }, /sigle/);
  refus({ sigle: 'A1' }, /sigle/);
  refus({ ville: '' }, /ville/);
  refus({ stade: 'x\ny' }, /stade/);
  refus({ annee: '1907' }, /année/);
  refus({ annee: 2027 }, /année/);
  refus({ color: '#123456' }, /couleur/);
  refus({ color2: 'red' }, /seconde couleur/);
  const b = fiche(0).blason, m = fiche(0).maillots;
  refus({ blason: { ...b, forme: 'carre' } }, /forme/);
  refus({ blason: { ...b, etoiles: 4 } }, /etoiles/);
  refus({ blason: { ...b, image: 'x.png' } }, /champ image/);
  refus({ maillots: { ...m, domicile: { ...m.domicile, motif: 'pois' } } }, /motif/);
  refus({ maillots: { ...m, alternatif: { ...m.alternatif, sponsor: 'x' } } }, /champ sponsor/);
  refus({ maillots: { ...m, numero: 24 } }, /numéro/);
  const { surnom, ...sansSurnom } = fiche(0);
  assert.throws(() => clubCree.valider(sansSurnom), /surnom manquant/);
  assert.throws(() => clubCree.verifier({ ...ok, version: 2 }, 116), /version/);
  assert.throws(() => clubCree.verifier(ok, 0), /club remplacé/);
}

const mode = 'world-champ';
const CLUB = 0, RIVAL = 9;
const options = { testVm: true, hebdomadaire: true, mandatoryPress: true };
const dossiers = [];
const dossier = () => { const d = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-club-cree-')); dossiers.push(d); return d; };
const etat = jeu => jeu.bridge.vm.run('JSON.stringify(S)');
const lire = (jeu, source) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + source + ')'));

const dataDir = dossier();
let jeu = ouvrir({ ...options, dataDir });
try {
  const catalogue = jeu.call('snapshot').meta.champCatalogue;
  const origine = catalogue[CLUB];
  const autre = catalogue[1];
  assert.ok(origine.history?.results?.length, 'le club remplacé du test a une histoire');
  const payload = { mode, club: CLUB, feuille: 'manuel' };

  // Refus : aucune carrière créée.
  const refus = (plus, motif) => {
    const r = jeu.brut('new_career', { ...payload, ...plus });
    assert.equal(r.ok, false, JSON.stringify(plus));
    assert.match(r.error, motif);
  };
  refus({ clubCree: fiche(CLUB), nationalRole: 'nation', nation: 'FRA' }, /sélectionneur seul/);
  const defi = jeu.call('start_challenges').meta.startChallenges[0];
  const vise = defi.clubs[0].club;
  refus({ club: vise, clubCree: fiche(vise), challenge: { id: defi.id, club: vise } }, /ni avec un défi/);
  refus({ clubCree: fiche(1) }, /club géré/);
  refus({ clubCree: fiche(CLUB, { nom: autre.name }) }, /nom déjà porté/);
  refus({ clubCree: fiche(CLUB, { stade: autre.stadium }) }, /stade déjà porté/);
  refus({ clubCree: fiche(CLUB, { logo: 'x' }) }, /champ logo/);
  refus({ clubCree: null }, /format/);
  assert.equal(jeu.call('snapshot').meta.hasCareer, false, 'refus : aucune carrière');

  // Création.
  const cree = clubCree.valider(fiche(CLUB));
  let model = jeu.call('new_career', { ...payload, clubCree: fiche(CLUB) });
  assert.deepEqual(lire(jeu, 'S.clubCree'), cree);
  assert.deepEqual(lire(jeu, '(({name,abbr,color,stadium})=>({name,abbr,color,stadium}))(S.clubs[0])'),
    { name: cree.nom, abbr: cree.sigle, color: cree.color, stadium: cree.stade });
  const controler = (m, quand) => {
    const p = m.meta.catalogue[CLUB];
    for (const [quoi, ident] of [['catalogue', p], ...(m.club.id === CLUB ? [['club', m.club.presentation]] : [])]) {
      assert.equal(ident.name, cree.nom, quand + ' ' + quoi);
      assert.equal(ident.abbr, cree.sigle);
      assert.equal(ident.city, cree.ville);
      assert.equal(ident.stadium, cree.stade);
      assert.equal(ident.color, cree.color);
      assert.equal(ident.color2, cree.color2);
      assert.deepEqual(ident.blason, cree.blason);
      assert.deepEqual(ident.maillots, cree.maillots);
      assert.equal(ident.slug, 'cree-0');
      for (const k of ['cityImage', 'stadiumImage', 'photos', 'logoPath']) assert.equal(ident[k], undefined, quand + ' ' + quoi + ' ' + k);
    }
    assert.deepEqual(p.history, { founded: 1907, bio: '', results: [] }, quand + ' : histoire vide');
    for (const row of m.league) if (row.id !== CLUB) assert.equal(row.presentation.blason, undefined, 'seul le club créé a un blason');
    assert.equal(m.meta.champCatalogue[CLUB].name, origine.name, 'la création d’une autre carrière garde le club d’origine');
    const trouve = fuites(m, origine);
    assert.deepEqual(trouve.slice(0, 12), [], quand + ' : ancienne identité encore rendue (' + trouve.length + ')');
  };
  controler(model, 'création');
  assert.equal(model.club.palmares.vide, true);
  assert.equal(model.club.palmares.founded, 1907);
  assert.equal(model.club.palmares.totalTitles, 0);
  assert.deepEqual(model.meta.clubCree, cree);

  // Conservés : même carrière sans `clubCree`, à l'identité près (aucun tirage du hasard, aucun effet de jeu).
  const jumeau = ouvrir({ ...options, dataDir: dossier() });
  const memeCarriere = quand => {
    const rendre = texte => texte.split(cree.nom).join(origine.name).split(cree.stade).join(origine.stadium);
    const avec = JSON.parse(rendre(etat(jeu))), sans = JSON.parse(rendre(etat(jumeau)));
    delete avec.clubCree;
    for (const k of ['abbr', 'color']) avec.clubs[CLUB][k] = sans.clubs[CLUB][k];
    const ecarts = [...new Set([...Object.keys(avec), ...Object.keys(sans)])].filter(k => JSON.stringify(avec[k]).split(cree.sigle).join(origine.abbr) !== JSON.stringify(sans[k]));
    assert.deepEqual(ecarts, [], quand + ' : sections différentes de la carrière sans club créé');
    assert.equal(jeu.bridge.vm.seed(), jumeau.bridge.vm.seed(), quand + ' : même hasard');
  };
  let temoin = jumeau.call('new_career', payload);
  assert.equal(temoin.meta.clubCree, undefined);
  assert.equal(temoin.club.presentation.blason, undefined);
  assert.ok(fuites(temoin, origine).length > 3, 'la recherche voit bien cette identité dans la carrière sans club créé');
  memeCarriere('création');

  // Deux matchs joués de part et d'autre.
  model = jouer(jeu, model, 2);
  temoin = jouer(jumeau, temoin, 2);
  memeCarriere('après deux matchs');
  jumeau.fermer();
  controler(model, 'après deux matchs');
  for (const club of [CLUB, RIVAL]) {
    const m = jeu.call('club_sheet', { club });
    assert.deepEqual(fuites(m.clubSheet, origine).slice(0, 12), [], 'fiche du club ' + club);
    if (club === CLUB) assert.equal(m.clubSheet.palmares.totalTitles, 0);
  }

  // Aucun fichier de personnalisation n'écrase le club créé ; il continue de s'appliquer aux autres clubs.
  const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAUAAAACgAQAAAABV2IgxAAAAHUlEQVR4nO3BMQEAAADCoPVPbQsvoAAAAAAAAHgaGaAAAccaauMAAAAASUVORK5CYII=', 'base64');
  const asset = { id: 'vue', path: 'vue.png', sha256: crypto.createHash('sha256').update(image).digest('hex'), bytes: image.length };
  const zip = path.join(dataDir, 'fichier.zip');
  archivePack(zip, {
    schema: 'cd-identity-pack-v3', id: 'club-cree-test', name: 'Fichier témoin', version: '1', databaseId: model.meta.champDatabase.id,
    rightsStatus: 'test-local', players: [], staff: [], assets: [asset],
    clubs: [{ id: CLUB, name: 'Nom du fichier', abbr: 'NDF', city: 'Ville du fichier', stadium: 'Stade du fichier', logo: 'vue' },
      { id: RIVAL, name: 'Rival du fichier' }],
  }, [[asset.path, image]]);
  const inspection = jeu.call('pack_inspect', { path: zip, mode });
  jeu.call('pack_install', { path: zip, digest: inspection.packs.preview.digest, mode });
  model = jeu.call('pack_select', { scope: 'career', id: inspection.packs.preview.id, mode });
  assert.equal(model.meta.catalogue[CLUB].name, cree.nom);
  assert.equal(model.club.presentation.name, cree.nom);
  assert.equal(model.club.presentation.logoPath, undefined);
  assert.equal(model.club.logoPath, undefined);
  assert.equal(model.meta.catalogue[CLUB].logoPath, undefined);
  assert.ok(JSON.stringify(model.league).includes('Rival du fichier'), 'le fichier s’applique aux autres clubs');
  assert.deepEqual(fuites(model, { name: 'Nom du fichier', abbr: 'NDF', stadium: 'Stade du fichier', city: 'Ville du fichier' },
    chemin => chemin.startsWith('packs')), []);
  model = jeu.call('pack_select', { scope: 'career', id: 'base', mode });
  controler(model, 'fichier retiré');

  // Sauvegarde puis rechargement à l'identique.
  jeu.call('save');
  const avantEtat = etat(jeu), avantClub = JSON.stringify([model.club.presentation, model.club.palmares, model.meta.catalogue[CLUB]]);
  jeu.fermer();
  jeu = ouvrir({ ...options, dataDir });
  model = jeu.call('snapshot');
  assert.equal(model.meta.profileError, '');
  assert.equal(etat(jeu), avantEtat, 'carrière relue à l’identique');
  assert.equal(JSON.stringify([model.club.presentation, model.club.palmares, model.meta.catalogue[CLUB]]), avantClub);

  // Une sauvegarde trafiquée est refusée.
  assert.throws(() => jeu.bridge.vm.run("validateCareer(Object.assign(JSON.parse(JSON.stringify(S)),{clubCree:{...S.clubCree,logo:'x'}}))"), /champ logo/);

  // Descente (le club créé perd tout), puis montée (il gagne tout) : il reste créé. Carrière neuve : la fixture de fin
  // de saison pose les résultats depuis la première journée.
  jeu.fermer();
  jeu = ouvrir({ testVm: true, hebdomadaire: true, dataDir: dossier() });
  jeu.regler(jeu.call('new_career', { ...payload, clubCree: fiche(CLUB) }));
  const division = () => lire(jeu, 'CDWorldCareer.leagueId(S,0)');
  assert.equal(division(), 'elite');
  preparerFin(jeu, { dernierClub: CLUB });
  model = jeu.call('snapshot');
  assert.deepEqual(fuites(model, origine).slice(0, 12), [], 'fin de saison (récapitulatif)');
  model = jeu.call('next_season', { confirmed: true });
  assert.equal(division(), 'accession', 'relégué');
  controler(model, 'après la descente');
  assert.equal(lire(jeu, 'S.clubs[0].stadium'), cree.stade);
  jeu.regler(model);
  preparerFin(jeu, { premierClub: CLUB });
  // Le manager part : le club créé reste créé.
  jeu.regler(jeu.call('snapshot'));
  const context = lire(jeu, '({season:S.season,week:S.worldMode.week,club:S.club})');
  jeu.regler(jeu.call('manager_career_activate', { context }));
  const cible = lire(jeu, "S.clubs.filter(c=>c.id!==S.club&&CDWorldCareer.leagueId(S,c.id)!=='guest').map(c=>c.id).find(id=>managerMobilityDecision(id)?.accepted)??null");
  assert.notEqual(cible, null, 'un club accepte la candidature');
  jeu.regler(jeu.call('manager_career_apply', { context, clubId: cible }));
  const offre = lire(jeu, 'S.managerMobility.applications.at(-1).id');
  jeu.regler(jeu.call('manager_career_accept', { context, offerId: offre, confirmed: true }));
  model = jeu.call('next_season', { confirmed: true });
  assert.equal(model.club.id, cible, 'le manager a changé de club');
  assert.equal(division(), 'elite', 'le club créé est remonté');
  assert.equal(model.club.presentation.blason, undefined);
  controler(model, 'après la montée et le départ du manager');
  assert.deepEqual(lire(jeu, 'S.clubCree'), cree);
  assert.equal(lire(jeu, 'S.clubs[0].name'), cree.nom);
  const feuille = jeu.call('club_sheet', { club: CLUB });
  assert.equal(feuille.clubSheet.name, cree.nom);
  assert.deepEqual(fuites(feuille.clubSheet, origine).slice(0, 12), []);
  assert.ok(feuille.clubSheet.palmares.titles.some(t => t.competition === 'accession'), 'le titre gagné en carrière est au palmarès');
  assert.equal(feuille.clubSheet.palmares.totalTitles, 1, 'aucun titre hérité');
  console.log('club-cree : ok');
} finally {
  jeu.fermer();
  for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true });
}
