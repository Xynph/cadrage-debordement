'use strict';
// Visages jeunes pour les moins de 20 ans (visages-jeunes.cjs, décision de Léo du 02/01/2027) : carrière neuve sans portrait
// « adulte » avant 20 ans, centre compris, génération suivante comprise ; visage gardé ensuite ; même carrière hors visages ;
// carrière d'avant inchangée, même pour ses futurs jeunes ; règle portée par le journal.
const assert = require('node:assert/strict'), { test } = require('node:test');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const V = require('../native/engine/visages-jeunes.cjs'), { assurer: assurerClubs } = require('../native/engine/visages-clubs.cjs');
const { createLooks, AGES, TONES, LOOKS, far, postScore } = require('../native/engine/portrait-looks.cjs'), portraits = require('../native/engine/portraits.cjs');
const M = require('./helpers/carriere-monde.cjs');
const cellule = p => portraits.hash(p.appearanceId) % 160;
const faux = nation => createLooks({ project: () => ({}), origin: () => nation });
const POSTES = ['Pilier gauche', 'Talonneur', 'Pilier droit', 'Deuxième ligne', 'Deuxième ligne', 'Troisième ligne', 'Troisième ligne', 'Numéro 8', 'Demi de mêlée', 'Demi d’ouverture', 'Ailier', 'Centre', 'Centre', 'Ailier', 'Arrière'];
const jeunes = (n, prefixe, age = 17) => Array.from({ length: n }, (_, i) => ({ id: `youth-${prefixe}-1-${i}`, name: 'Jeune ' + i, pos: POSTES[i % 15], age, appearanceBankVersion: 2 }));
const monde = (academie, effectif = []) => ({ visagesJeunes: 1, visagesClub: 1, club: 0, clubs: [{ id: 0, players: effectif }], development: { academy: academie } });

test('L’âge apparent des 160 portraits est dans les données, le même dans le catalogue et la copie du moteur', () => {
  const catalogue = require('../native/godot/art/regen-bank-v2/catalogue.json').bases.filter(b => b.kind === 'player');
  const code = { jeune: 'J', 'jeune-adulte': 'P', adulte: 'A' };
  assert.equal(AGES.length, 160);
  assert.equal(AGES.join(''), catalogue.map(b => code[b.apparentAge]).join(''));
  // Un portrait donné à un jeune n'a ni barbe courte ou longue, ni (classe « jeune ») crâne dégarni.
  for (const b of catalogue) {
    const t = b.observedTraits, a = code[b.apparentAge];
    if (a !== 'A' && t.beardCategory) assert.ok(a === 'J' ? t.beardCategory === 'none' || t.beardCategory === 'stubble' : t.beardCategory !== 'long', b.id + ' ' + t.beardCategory);
  }
});

test('Un centre français : aucun portrait adulte, aucun doublon tant que la banque suffit, puis doublons répartis', () => {
  const utiles = AGES.filter((a, c) => a !== 'A' && LOOKS.FRA.some(([t]) => t === TONES[c])).length;
  for (const n of [15, 30, utiles, 75]) {
    const s = monde(jeunes(n, 0)), looks = faux('FRA');
    assert.equal(V.assurer(s, looks), n);
    const vus = new Map(); for (const p of s.development.academy) vus.set(cellule(p), (vus.get(cellule(p)) || 0) + 1);
    assert.ok([...vus.keys()].every(c => AGES[c] !== 'A'));
    assert.equal(Math.max(...vus.values()), Math.ceil(n / utiles), n + ' jeunes');
    for (const p of s.development.academy) assert.equal(looks.resolve(p, true).appearanceId, p.appearanceId, 'visage jamais redirigé');
    if (n === 15) assert.ok(s.development.academy.every(p => !far(postScore(p.pos), cellule(p))), 'carrure du poste');
  }
});

test('Teinte : celle du portrait déjà orienté, sinon une teinte courante du pays', () => {
  const s = monde(jeunes(20, 1)); V.assurer(s, faux('JPN'));
  assert.ok(s.development.academy.every(p => 'LT'.includes(TONES[cellule(p)])));
  const t = monde(jeunes(4, 2)); for (const p of t.development.academy) { let k = 1; while (TONES[portraits.hash(p.id + ':look' + k) % 160] !== 'B') k++; p.appearanceId = p.id + ':look' + k; }
  V.assurer(t, faux('FRA'));
  assert.ok(t.development.academy.every(p => TONES[cellule(p)] === 'B'), t.development.academy.map(p => TONES[cellule(p)]).join());
});

test('Le visage reste : 20 ans passés, promotion, nouvelles arrivées ; les pros ne prennent pas le visage d’un jeune du centre', () => {
  const pros = Array.from({ length: 40 }, (_, i) => ({ id: 'pro' + i, name: 'Pro ' + i, pos: POSTES[i % 15], age: 26, appearanceBankVersion: 2 }));
  const s = monde(jeunes(30, 3), pros), looks = faux('FRA');
  V.assurer(s, looks); assurerClubs(s, looks);
  const centre = new Set(s.development.academy.map(cellule));
  assert.ok(pros.every(p => !centre.has(looks.resolve(p, true).cell)));
  const avant = [...s.development.academy, ...pros].map(p => p.id + p.appearanceId).sort();
  for (const p of s.development.academy) p.age = 31;
  pros.push(...s.development.academy.splice(0, 5));
  assert.equal(V.assurer(s, looks) + assurerClubs(s, looks), 0);
  assert.deepEqual([...s.development.academy, ...pros].map(p => p.id + p.appearanceId).sort(), avant);
  s.development.academy.push(...jeunes(3, 4, 16));
  assert.equal(V.assurer(s, looks), 3);
  assert.deepEqual([...s.development.academy.slice(0, -3), ...pros].map(p => p.id + p.appearanceId).sort(), avant);
});

test('Photo réelle d’un pack et carrière sans la règle : rien n’est écrit', () => {
  const s = monde(jeunes(3, 5)); s.development.academy[0].portraitPath = '/photo.png';
  assert.equal(V.assurer(s, faux('FRA')), 2); assert.equal(s.development.academy[0].appearanceId, undefined);
  const t = monde(jeunes(3, 5)); delete t.visagesJeunes; const avant = JSON.stringify(t);
  assert.equal(V.assurer(t, faux('FRA')), 0); assert.equal(JSON.stringify(t), avant);
});

// Carrières réelles. Tout objet de l'état qui est un joueur de moins de 20 ans, où qu'il soit rangé.
const moinsDe20 = S => { const out = [], vus = new Set(); const aller = (o, ou) => { if (!o || typeof o !== 'object' || vus.has(o)) return; vus.add(o);
  if (typeof o.id === 'string' && typeof o.name === 'string' && typeof o.pos === 'string' && o.age < 20 && o.skills) out.push({ p: o, ou });
  for (const [k, v] of Object.entries(o)) aller(v, Array.isArray(o) ? ou : ou + '.' + k); }; aller(S, 'S'); return out; };
const verifier = (S, titre) => {
  const tous = moinsDe20(S), mauvais = tous.filter(({ p }) => !V.CHOISI.test(p.appearanceId || '') || AGES[cellule(p)] === 'A');
  assert.ok(tous.length > 500, titre + ' : ' + tous.length);
  assert.deepEqual(mauvais.slice(0, 5).map(({ p, ou }) => [ou, p.id, p.age, p.appearanceId]), [], titre + ' : ' + mauvais.length + ' moins de 20 ans sans visage jeune sur ' + tous.length);
  return tous.length;
};
// La mémoire des joueurs (memoire-joueurs.cjs) range l'apparence dans un tableau : [nom, poste, âge, apparence, banque, nation].
const sansVisages = S => { const o = JSON.parse(JSON.stringify(S, (k, v) => ['appearanceId', 'appearanceBankVersion', 'visagesJeunes'].includes(k) ? undefined : v));
  for (const f of Object.values(o.memoireJoueurs?.fiches || {})) f[3] = f[4] = null; return o; };
const ecart = (a, b, ou = 'S') => { if (a === b) return null; if (!a || !b || typeof a !== 'object' || typeof b !== 'object') return ou + ' : ' + JSON.stringify(a)?.slice(0, 80) + ' ≠ ' + JSON.stringify(b)?.slice(0, 80);
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) { const e = ecart(a[k], b[k], ou + '.' + k); if (e) return e; } return null; };
const memeCarriere = (S, T, titre) => assert.equal(ecart(sansVisages(S), sansVisages(T)), null, titre + ' : même carrière hors visages');
const generation = jeu => { jeu.bridge.vm.run('CDNativeAcademyGroups.afterSeason(S,S.club)'); jeu.call('save'); return jeu.bridge.vm.run('S'); };

test('Carrière neuve : moins de 20 ans au visage jeune partout, effectifs sans doublon, même carrière hors visages, génération suivante', { timeout: 900000 }, () => {
  const ouvrir = visagesJeunes => { const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, visagesJeunes }); jeu.call('new_career', { mode: 'world-champ', club: 29 }); return jeu; };
  const a = ouvrir(true), b = ouvrir(false);
  try {
    const S = a.bridge.vm.run('S'), T = b.bridge.vm.run('S'), look = a.bridge.vm.run('nativePortraitLook');
    assert.equal(S.visagesJeunes, 1); assert.equal(T.visagesJeunes, undefined);
    const n = verifier(S, 'création');
    assert.ok(moinsDe20(T).every(({ p }) => !V.CHOISI.test(p.appearanceId || '')));
    memeCarriere(S, T, 'création');
    for (const c of S.clubs) for (const p of c.players) if (S.memoireJoueurs?.fiches?.[p.id]?.[3]) assert.equal(S.memoireJoueurs.fiches[p.id][3], p.appearanceId, 'mémoire du club : même visage');
    const visages = c => c.players.map(p => portraits.hash(look(p, true).appearanceId) % 160);
    for (const c of S.clubs) assert.equal(new Set(visages(c)).size, c.players.length, 'effectif sans doublon : ' + c.name);
    const centre = S.development.academy, u20 = centre.filter(p => p.age < 20), pros = new Set(visages(S.clubs[S.club]));
    const faces = new Set(u20.map(cellule));
    console.log(`moins de 20 ans : ${n} ; centre du club : ${centre.length} jeunes, ${u20.length} de moins de 20 ans, ${faces.size} visages (${u20.filter(p => AGES[cellule(p)] === 'J').length} jeunes, ${u20.filter(p => AGES[cellule(p)] === 'P').length} jeunes adultes), ${u20.filter(p => pros.has(cellule(p))).length} partagés avec l’effectif`);
    for (let k = 0; k < 3; k++) for (const jeu of [a, b]) { const m = jeu.regler(jeu.call('snapshot')); if (m.next) M.jouerLeMatch(jeu, m); else jeu.regler(jeu.call('finish_round')); }
    verifier(a.bridge.vm.run('S'), 'trois semaines');
    memeCarriere(a.bridge.vm.run('S'), b.bridge.vm.run('S'), 'trois semaines');
    const avant = new Map(moinsDe20(a.bridge.vm.run('S')).map(({ p }) => [p.id, p.appearanceId]));
    const S2 = generation(a), T2 = generation(b);
    assert.ok(S2.academyIntake.players.length >= 12); verifier(S2, 'génération suivante');
    for (const { p } of moinsDe20(S2)) if (avant.has(p.id)) assert.equal(p.appearanceId, avant.get(p.id), 'visage gardé');
    assert.ok(T2.academyIntake.players.every(p => !V.CHOISI.test(p.appearanceId || '')), 'carrière d’avant : ses futurs jeunes non plus');
    memeCarriere(S2, T2, 'génération suivante');
  } finally { a.fermer(); b.fermer(); }
});

test('Un jeune a le même visage dans toutes les lectures ; la règle suit la carrière et son journal', { timeout: 900000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-visages-')), copie = dir + '-copie'; let jeu;
  const ouvrir = (dataDir, visagesJeunes) => M.ouvrir({ testVm: true, mandatoryPress: false, dataDir, deferredCommits: true, journal: true, savePolicy: 'mois', visagesJeunes });
  try {
    jeu = ouvrir(dir, true); jeu.call('new_career', { mode: 'world-champ', club: 29 });
    jeu.bridge.vm.run('CDNativeAcademyGroups.afterSeason(S,S.club)');
    const lu = jeu.call('save'), attendu = new Map(moinsDe20(jeu.bridge.vm.run('S')).map(({ p }) => [p.id, p.appearanceId])), chemins = new Set(), ecarts = [];
    const aller = (o, ou) => { if (!o || typeof o !== 'object') return; if (Array.isArray(o)) return o.forEach(x => aller(x, ou));
      if (attendu.has(o.id) && typeof o.name === 'string' && typeof o.pos === 'string' && !/coachNotebook|managerPlanning/.test(ou)) { chemins.add(ou); if (o.appearanceId !== attendu.get(o.id)) ecarts.push([ou, o.id, o.appearanceId]); }
      for (const [k, v] of Object.entries(o)) aller(v, ou + '.' + k); };
    aller(lu, 'modele'); aller(jeu.call('club_sheet', { club: 3 }).clubSheet, 'ficheClub');
    assert.ok([...chemins].some(c => /academy/i.test(c)), [...chemins].join()); assert.ok(chemins.has('ficheClub.squad') || [...chemins].some(c => c.startsWith('ficheClub')));
    assert.deepEqual(ecarts.slice(0, 5), [], ecarts.length + ' écarts');
    jeu.bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir);
    // Journal : carrière créée puis un jour joué, rouverte par un moteur dont l'option est éteinte.
    jeu = ouvrir(dir, true); jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 })); jeu.regler(jeu.call('train', { mode: 'normal' }));
    const etat = () => jeu.bridge.vm.run('JSON.stringify({...S,calendarMail:null})'), fin = etat();
    fs.cpSync(dir, copie, { recursive: true }); fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu.bridge.close(); jeu = ouvrir(copie, false);
    assert.equal(jeu.bridge.vm.run('S.visagesJeunes'), 1); assert.equal(etat() === fin, true, 'même carrière après réouverture');
    jeu.bridge.close(); fs.rmSync(copie, { recursive: true, force: true }); fs.mkdirSync(copie);
    // Carrière d'avant, rouverte aujourd'hui : jamais ajoutée.
    jeu = ouvrir(copie, false); jeu.call('new_career', { mode: 'world-champ', club: 29 }); jeu.call('save'); const ancienne = etat();
    jeu.bridge.close(); jeu = ouvrir(copie, true); jeu.call('save');
    assert.equal(jeu.bridge.vm.run('S.visagesJeunes'), undefined); assert.equal(etat() === ancienne, true, 'carrière d’avant inchangée');
  } finally { try { jeu?.bridge.close(); } catch (e) {} for (const d of [dir, copie]) fs.rmSync(d, { recursive: true, force: true }); }
});
