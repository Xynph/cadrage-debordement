'use strict';
// Identité du manager (écran « Qui es-tu ? », 07/12/2026) : champ facultatif `manager` de new_career, contrôlé
// strictement, écrit dans S.identiteManager, projeté dans meta.identiteManager, conservé à la reprise et à l'export ;
// carrière sans identité : aucune clé, et la même carrière au bit près avec ou sans identité (aucun tirage du hasard).
// Atelier du visage : réglages contrôlés (version 2), tout ce que propose un calque est accepté, aucun effet de jeu.
// Personnage : champ facultatif `personnage` à listes fermées, absent = rien d'écrit, présent = aucun effet de jeu.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createBridge } = require('../native/engine/worker.cjs');
const identite = require('../native/engine/identite-manager.cjs');

const catalogueVisages = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'native', 'godot', 'art', 'managers', 'catalogue.json'), 'utf8'));
// Banque : 64 visages, 8 par genre et par tranche, chaque fichier présent.
{
  const parCase = new Map();
  for (const v of catalogueVisages.visages) {
    assert.match(v.id, /^manager-[fh](0[1-9]|[12][0-9]|3[0-2])$/);
    assert.equal(v.id[8], v.genre);
    assert.ok(fs.existsSync(path.join(__dirname, '..', 'native', 'godot', 'art', 'managers', v.id + '.webp')), v.id);
    const cle = v.genre + v.tranche;
    parCase.set(cle, (parCase.get(cle) || 0) + 1);
  }
  assert.deepEqual([...parCase.entries()].sort(), ['f30', 'f40', 'f50', 'f60', 'h30', 'h40', 'h50', 'h60'].map(k => [k, 8]));
}

const base = {
  genre: 'f', prenom: 'Camille', nom: 'Arrabet', naissance: '1981-03-14', nation: 'FRA',
  visage: { type: 'banque', id: 'manager-f15' }, passe: 'pro', poste: 9, diplome: 'avance', rugby: 'large',
  caractere: 'methodique', clubCoeur: null,
};
// Contrôle strict hors moteur.
{
  assert.equal(identite.age('1981-03-14', '2026-07-13'), 45);
  assert.equal(identite.age('1996-07-14', '2026-07-13'), 29);
  const ok = identite.valider(base, identite.DEBUT_CARRIERE);
  assert.equal(ok.version, 1);
  const refus = (modif, motif) => assert.throws(() => identite.valider({ ...base, ...modif }, identite.DEBUT_CARRIERE), motif);
  refus({ genre: 'x' }, /genre/);
  refus({ prenom: '' }, /prenom/);
  refus({ nom: 'A'.repeat(25) }, /nom/);
  refus({ nom: '<b>' }, /nom/);
  refus({ naissance: '1981-02-30' }, /naissance/);
  refus({ naissance: '1997-01-01' }, /âge/);
  refus({ naissance: '1956-07-13' }, /âge/);
  refus({ visage: { type: 'banque', id: 'manager-h15' } }, /visage/);
  refus({ visage: { type: 'banque', id: 'manager-f33' } }, /visage/);
  refus({ visage: { type: 'photo', id: 'manager-f15', fichier: '../x.webp' } }, /visage/);
  refus({ passe: 'formateur', poste: 9 }, /poste/);
  refus({ passe: 'pro', poste: null }, /poste/);
  refus({ caractere: 'colerique' }, /caractère/);
  refus({ clubCoeur: 99999 }, /club/);
  assert.throws(() => identite.valider({ ...base, extra: 1 }, identite.DEBUT_CARRIERE), /extra/);
  const photo = identite.valider({ ...base, visage: { type: 'photo', id: 'manager-f15', fichier: 'a'.repeat(64) + '.webp' } }, identite.DEBUT_CARRIERE);
  assert.equal(photo.visage.fichier, 'a'.repeat(64) + '.webp');
  // Ancien joueur 60-69 ans, homme.
  identite.valider({ ...base, genre: 'h', naissance: '1957-07-13', visage: { type: 'banque', id: 'manager-h30' }, passe: 'international', poste: 1 }, identite.DEBUT_CARRIERE);
}

// Atelier du visage : réglages du visage de la banque.
{
  const h = { ...base, genre: 'h', visage: { type: 'banque', id: 'manager-h15' } };
  const avec = (m, reglages) => identite.valider({ ...m, visage: { ...m.visage, reglages } }, identite.DEBUT_CARRIERE);
  const refus = (m, reglages, motif) => assert.throws(() => avec(m, reglages), motif);
  assert.equal(identite.valider(h, identite.DEBUT_CARRIERE).version, 1, 'sans réglages : écrit comme avant');
  const ok = avec(h, { micro: true, barbe: 'bouc', cheveux: 'courte', barbeGrise: true });
  assert.equal(ok.version, 2);
  assert.deepEqual(Object.keys(ok.visage.reglages), ['cheveux', 'barbe', 'barbeGrise', 'micro'], 'ordre d’écriture stable');
  assert.equal(avec(base, { cheveux: 'carre', teinte: 'gris', yeux: 'verts', lunettes: true, tenue: 'noir' }).version, 2);
  refus(h, {}, /réglages/);
  refus(h, null, /réglages/);
  refus(h, { nez: 'long' }, /réglage nez/);
  refus(h, { tenue: 'jaune' }, /réglage tenue/);
  refus(h, { casquette: false }, /réglage casquette/);
  refus(h, { cheveux: 'carre' }, /cheveux/);
  refus(base, { cheveux: 'courte' }, /cheveux/);
  refus(base, { barbe: 'bouc' }, /barbe/);
  refus(base, { barbeGrise: true }, /barbe/);
  refus(h, { teinte: 'gris', casquette: true }, /teinte/);
  refus(h, { teinte: 'gris', cheveux: 'tondu' }, /teinte/);
  refus(h, { barbe: 'rase', barbeGrise: true }, /barbeGrise/);
  assert.throws(() => identite.valider({ ...base, visage: { type: 'photo', id: 'manager-f15', fichier: 'a'.repeat(64) + '.webp', reglages: { micro: true } } }, identite.DEBUT_CARRIERE), /visage/);
  // Chaque visage a ses calques, et le moteur accepte tout ce qu'ils permettent de choisir.
  for (const v of catalogueVisages.visages) {
    const octets = fs.readFileSync(path.join(__dirname, '..', 'native', 'godot', 'art', 'managers', 'atelier', v.id + '.atelier'));
    assert.equal(octets.subarray(0, 4).toString('latin1'), 'RLVA', v.id);
    const { calques, teintes } = JSON.parse(octets.subarray(8, 8 + octets.readUInt32LE(4)).toString('utf8'));
    const m = { ...base, genre: v.genre, visage: { type: 'banque', id: v.id } };
    const proposes = [];
    if (calques.coupe) proposes.push({ cheveux: v.genre === 'f' ? 'carre' : 'courte' });
    if (calques.tondu) proposes.push({ cheveux: 'tondu' });
    for (const t of ['blonds', 'gris']) if (calques[t]) proposes.push({ teinte: t });
    for (const b of ['rase', 'moustache', 'bouc']) if (calques[b]) proposes.push({ barbe: b });
    if (calques.barbe_grise) proposes.push({ barbeGrise: true });
    for (const y of ['bleus', 'verts']) if (calques['yeux_' + y]) proposes.push({ yeux: y });
    for (const c of Object.keys(teintes.tenue?.tables || {})) proposes.push({ tenue: c });
    for (const a of ['lunettes', 'casquette', 'micro']) if (calques[a]) proposes.push({ [a]: true });
    assert.ok(calques.casquette && calques.micro, v.id + ' : accessoires');
    for (const r of proposes) assert.equal(avec(m, r).version, 2, v.id + ' ' + JSON.stringify(r));
    if (v.genre === 'f') assert.ok(!proposes.some(r => r.barbe || r.barbeGrise || r.cheveux === 'courte'), v.id);
  }
}

// Écran « Personnage » : champ facultatif, listes fermées, contrôle strict.
const perso = {
  surnom: 'La Stratège', ville: 'Oloron', pays: 'FRA', specialites: ['melee', 'video'], appel: 'surnom',
  tenue: 'survetement', teinte: 'club', accessoire: 'casquette',
};
{
  const avec = modif => identite.valider({ ...base, personnage: { ...perso, ...modif } }, identite.DEBUT_CARRIERE);
  const refus = (modif, motif) => assert.throws(() => avec(modif), motif);
  assert.equal('personnage' in identite.valider(base, identite.DEBUT_CARRIERE), false, 'sans personnage : écrit comme avant');
  assert.deepEqual(avec({}).personnage, { ...perso, specialites: ['video', 'melee'] }, 'ordre d’écriture stable');
  assert.equal(avec({}).version, 1);
  assert.deepEqual(avec({ surnom: '', ville: '', appel: 'coach', specialites: [] }).personnage.specialites, []);
  for (const [cle, liste] of [['appel', identite.APPELS], ['tenue', identite.TENUES], ['teinte', identite.TEINTES], ['accessoire', identite.ACCESSOIRES], ['pays', identite.NATIONS]]) {
    for (const v of liste) assert.equal(avec({ [cle]: v }).personnage[cle], v, cle + ' ' + v);
    refus({ [cle]: 'autre' }, /invalide/);
  }
  assert.deepEqual(avec({ specialites: [...identite.SPECIALITES].reverse() }).personnage.specialites, [...identite.SPECIALITES]);
  refus({ surnom: '<b>' }, /surnom/);
  refus({ surnom: 'A'.repeat(25) }, /surnom/);
  refus({ surnom: 12 }, /surnom/);
  refus({ surnom: '' }, /appel/);
  refus({ ville: ' Oloron' }, /ville/);
  refus({ specialites: ['melee', 'melee'] }, /spécialités/);
  refus({ specialites: ['sieste'] }, /spécialités/);
  refus({ specialites: 'melee' }, /spécialités/);
  refus({ extra: 1 }, /extra/);
  const sansVille = { ...perso };
  delete sansVille.ville;
  assert.throws(() => identite.valider({ ...base, personnage: sansVille }, identite.DEBUT_CARRIERE), /ville manquant/);
  for (const p of [null, undefined, [], 'x']) assert.throws(() => identite.valider({ ...base, personnage: p }, identite.DEBUT_CARRIERE), /personnage/);
}

const ouvrir = dataDir => createBridge({ dataDir, seed: 4242, now: 1794315600000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true });
const sansIdentite = m => JSON.parse(JSON.stringify(m));
const dossiers = [];
const carriere = (manager) => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-identite-'));
  dossiers.push(dataDir);
  const bridge = ouvrir(dataDir);
  let id = 0;
  const brut = (command, payload = {}) => bridge.handle({ id: ++id, command, payload });
  const call = (command, payload = {}) => { const r = brut(command, payload); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  return { bridge, brut, call, dataDir };
};
try {
  const a = carriere();
  const catalogue = a.call('snapshot').meta.champCatalogue;
  const club = catalogue.find(c => c.division === 'elite' && c.playable !== false);
  const coeur = catalogue.find(c => c.id !== club.id && c.playable !== false);
  const payload = { mode: 'world-champ', club: club.id, start: 'premiers-clubs', feuille: 'manuel' };
  // Identité refusée : aucune carrière créée.
  const refus = a.brut('new_career', { ...payload, manager: { ...base, genre: 'h' } });
  assert.equal(refus.ok, false); assert.match(refus.error, /Identité du manager invalide/);
  assert.equal(a.call('snapshot').meta.hasCareer, false, 'identité refusée : pas de carrière');

  const sans = a.call('new_career', payload);
  assert.equal(sans.meta.identiteManager, undefined, 'carrière sans identité : rien de projeté');

  const b = carriere();
  const manager = { ...base, clubCoeur: coeur.id };
  const avec = b.call('new_career', { ...payload, manager });
  assert.deepEqual(avec.meta.identiteManager, { version: 1, ...manager, visage: { type: 'banque', id: 'manager-f15' } });
  // Même carrière au bit près hors de l'identité : le modèle projeté, sans meta.identiteManager, est identique pour un
  // manager homme ; pour une manager, seuls des textes diffèrent (accords, tests/accord-manager.cjs).
  const egal = (x, y, quoi, textes = true) => {
    const nx = sansIdentite(x), ny = sansIdentite(y);
    delete ny.meta.identiteManager;
    for (const m of [nx, ny]) { delete m.meta.dataDir; }
    const texte = m => textes ? JSON.stringify(m) : JSON.stringify(m, (k, v) => typeof v === 'string' ? '' : v);
    assert.equal(texte(nx), texte(ny), quoi);
  };
  egal(sans, avec, 'création d\'une manager : même carrière, seuls des textes changent', false);
  const h = carriere();
  const homme = h.call('new_career', { ...payload, manager: { ...base, genre: 'h', prenom: 'Jules', visage: { type: 'banque', id: 'manager-h15' } } });
  assert.equal(homme.meta.identiteManager.genre, 'h');
  egal(sans, homme, 'création d\'un manager homme identique au caractère près à une carrière sans identité');
  h.bridge.close();
  // Réglages du visage : même carrière que sans eux, conservés à la reprise.
  const r = carriere();
  const reglages = { teinte: 'gris', barbe: 'bouc', tenue: 'rouge', lunettes: true };
  const regle = r.call('new_career', { ...payload, manager: { ...base, genre: 'h', prenom: 'Jules', visage: { type: 'banque', id: 'manager-h15', reglages } } });
  assert.deepEqual(regle.meta.identiteManager.visage, { type: 'banque', id: 'manager-h15', reglages });
  egal(sans, regle, 'réglages du visage : aucun effet sur la carrière');
  r.call('save');
  r.bridge.close();
  const rr = ouvrir(r.dataDir);
  assert.deepEqual(rr.handle({ id: 1, command: 'snapshot', payload: {} }).model.meta.identiteManager.visage.reglages, reglages, 'réglages conservés à la reprise');
  rr.close();
  // Personnage : même carrière que sans identité, projeté et conservé à la reprise ; refusé = pas de carrière.
  const q = carriere();
  const refusPerso = q.brut('new_career', { ...payload, manager: { ...base, personnage: { ...perso, tenue: 'cape' } } });
  assert.equal(refusPerso.ok, false); assert.match(refusPerso.error, /Identité du manager invalide/);
  assert.equal(q.call('snapshot').meta.hasCareer, false, 'personnage refusé : pas de carrière');
  const habille = q.call('new_career', { ...payload, manager: { ...base, genre: 'h', prenom: 'Jules', visage: { type: 'banque', id: 'manager-h15' }, personnage: perso } });
  assert.deepEqual(habille.meta.identiteManager.personnage, { ...perso, specialites: ['video', 'melee'] });
  assert.equal('personnage' in homme.meta.identiteManager, false, 'sans personnage : aucune clé');
  egal(sans, habille, 'personnage : aucun effet sur la carrière');
  q.call('save');
  q.bridge.close();
  const qq = ouvrir(q.dataDir);
  assert.deepEqual(qq.handle({ id: 1, command: 'snapshot', payload: {} }).model.meta.identiteManager.personnage.surnom, 'La Stratège', 'personnage conservé à la reprise');
  qq.close();
  // Reprise : l'identité est conservée.
  b.call('save');
  b.bridge.close();
  const c = ouvrir(b.dataDir);
  const repris = c.handle({ id: 1, command: 'snapshot', payload: {} }).model;
  assert.equal(repris.meta.identiteManager.prenom, 'Camille', 'identité conservée à la reprise');
  c.close();
  a.bridge.close();
  console.log('identite-manager : ok');
} finally {
  for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true });
}
