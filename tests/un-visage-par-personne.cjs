'use strict';
// Un visage par personne (visages-personnes.cjs, 02/01/2027) : le choix du club montre les visages de la carrière qui en sort,
// dirigeants et staff d'un club n'ont pas de sosie et gardent leur visage ; même carrière hors visages ; carrières d'avant
// inchangées ; règle portée par le journal. Les écrans : tests/godot-un-visage-par-personne.cjs.
const assert = require('node:assert/strict'), { test } = require('node:test');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const P = require('../native/engine/visages-personnes.cjs'), { createLooks, AGES } = require('../native/engine/portrait-looks.cjs');
const portraits = require('../native/engine/portraits.cjs'), staff = require('../native/engine/staff.cjs');
const M = require('./helpers/carriere-monde.cjs');
const CLUB = 29, UNIS = { visagesJeunes: true, visagesUnis: true };
const looks = createLooks({ project: () => ({}), origin: () => 'FRA' });
const dessin = p => { const d = portraits.describe(p); return [d.bankVersion || 1, d.origin, d.cell, d.appearanceId].join('|'); };
const POSTES = ['Pilier gauche', 'Talonneur', 'Deuxième ligne', 'Demi de mêlée', 'Ailier', 'Centre', 'Arrière'];

test('Effectif de départ : même résultat quel que soit l’ordre, aucun doublon, portraits jeunes laissés au centre', () => {
  const liste = Array.from({ length: 61 }, (_, i) => ({ id: 'x:' + i, name: 'N' + i, pos: POSTES[i % 7], age: 18 + i % 17 }));
  const a = liste.map(p => ({ ...p })), b = liste.map(p => ({ ...p })).reverse();
  P.effectif(a, looks); P.effectif(b, looks);
  const ids = l => l.map(p => p.id + '=' + p.appearanceId).sort();
  assert.deepEqual(ids(a), ids(b));
  const cellule = p => looks.resolve(p, true).cell;
  assert.equal(new Set(a.map(cellule)).size, a.length);
  assert.ok(a.every(p => (AGES[cellule(p)] === 'A') === (p.age >= 20)));
});

// Petit monde : trois clubs, leur staff et des candidats libres.
const equipe = (c, n) => Array.from({ length: n }, (_, i) => ({ id: `staff:${c}:${i}`, clubId: c, role: 'coach', appearanceId: `staff:${c}:${i}`, age: 38 + i * 7 % 30, appearanceAge: 38 + i * 7 % 30 }));
const monde = () => ({ visagesUnis: 1, club: 0, clubs: [0, 1, 2].map(id => ({ id, players: [] })), staffCareer: { people: [[...equipe(0, 20), ...equipe(1, 15), ...equipe(2, 15), ...equipe(null, 60)]] }, clubDirections: { clubs: {} } });
const CONSEIL = ['tres', 'com', 'pres', 'ds', 'form'].map((key, i) => ({ key, id: key + '-0', age: 50 + i * 3 }));
const gens = (s, c) => [...P.direction(s, c), ...(c === s.club ? CONSEIL.filter(p => !['pres', 'ds'].includes(p.key)).map(P.siege) : []), ...s.staffCareer.people.flat().filter(p => p.clubId === c).map(P.membre)];
const images = (s, c) => gens(s, c).map(p => P.cle(P.vu(p, P.registre(s).get(p.id))));

test('Dirigeants et staff : pas de sosie dans un club ; celui qui arrive s’adapte, personne d’autre ne change', () => {
  const s = monde();
  assert.ok(new Set(gens(s, 0).map(P.cle)).size < 25, 'le jeu d’essai contient des sosies');
  P.assurer(s, () => CONSEIL);
  for (const c of [0, 1, 2]) assert.equal(new Set(images(s, c)).size, images(s, c).length, 'club ' + c);
  assert.equal(P.registre(s).get('pres-0'), 0, 'le président garde le visage de l’aperçu');
  const avant = P.registre(s);
  assert.equal(P.assurer(s, () => CONSEIL), 0);
  // Départ, recrue créée, nouveau président.
  const page = s.staffCareer.people[0];
  page.splice(0, 3); page.push({ ...equipe(0, 1)[0], id: 'staff:neuf', appearanceId: 'staff:neuf' });
  s.clubDirections.clubs[0] = { president: { id: 'pres-0-s3' }, director: { id: 'ds-0' } };
  assert.equal(P.assurer(s, () => CONSEIL), 2);
  const partis = new Set(['staff:0:0', 'staff:0:1', 'staff:0:2']);
  for (const [id, k] of avant) assert.equal(P.registre(s).get(id), partis.has(id) ? undefined : k, id);
  assert.equal(new Set(images(s, 0)).size, images(s, 0).length);
  // Un ancien joueur garde son visage de joueur ; une carrière d'avant n'écrit rien.
  page.push({ ...equipe(0, 1)[0], id: 'staff-career:player:j1', sourcePlayerId: 'j1', appearanceId: 'j1' });
  P.assurer(s, () => CONSEIL); assert.equal(P.registre(s).get('staff-career:player:j1'), 0);
  const vieux = monde(); delete vieux.visagesUnis; const texte = JSON.stringify(vieux);
  assert.equal(P.assurer(vieux, () => CONSEIL), 0); assert.equal(JSON.stringify(vieux), texte);
});

test('Lecture répétée : le visage gardé se pose une fois, sans s’empiler', () => {
  const s = monde(); P.assurer(s, () => CONSEIL);
  const lignes = s.staffCareer.people.flat().map(p => ({ ...p }));
  P.projeter(s, [lignes]); const une = JSON.stringify(lignes);
  P.projeter(s, [lignes]); assert.equal(JSON.stringify(lignes), une);
});

const VISAGES = ['appearanceId', 'appearanceBankVersion', 'visagesJeunes', 'visagesUnis', 'visagesPersonnes'];
const sansVisages = S => { const o = JSON.parse(JSON.stringify(S, (k, v) => VISAGES.includes(k) ? undefined : v));
  for (const f of Object.values(o.memoireJoueurs?.fiches || {})) f[3] = f[4] = null; return o; };
const parId = (model, id) => model.staff.teams.find(t => t.id === model.club.id).members.find(p => p.id === id);

test('Choix du club : président et joueurs ont les visages de la carrière créée, dans tous les clubs ; aucun sosie parmi dirigeants et staff', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true, ...UNIS });
  try {
    // Ce que l'écran montre avant, ce que la carrière montre ensuite.
    const apercu = jeu.call('club_preview', { club: CLUB }).meta.clubPreview;
    const m = jeu.call('new_career', { mode: 'world-champ', club: CLUB }), effectif = new Map(m.squad.map(p => [p.id, p]));
    for (const role of ['leader', 'best', 'prospect']) assert.equal(dessin(apercu.faces[role]), dessin(effectif.get(apercu.faces[role].id)), role);
    const direction = m.clubLife.visagesDirection;
    assert.equal(dessin(apercu.president), dessin(direction['pres-' + CLUB]), 'président');
    assert.deepEqual(Object.values(direction).map(p => p.cle).filter(Boolean).sort(), ['com', 'ds', 'form', 'pres', 'tres']);
    // Membres du club et dirigeants : aucun sosie, et la même apparence dans chaque liste du modèle.
    const equipeMontree = m.staff.teams.find(t => t.id === CLUB).members, cles = [...Object.values(direction).filter(p => p.cle), ...equipeMontree].map(P.cle);
    assert.equal(new Set(cles).size, cles.length, 'aucun sosie parmi ' + cles.length + ' dirigeants et membres du staff');
    for (const p of m.clubLife.staffCareer.teams.find(t => t.id === CLUB).members) assert.equal(dessin(p), dessin(parId(m, p.id)), p.name);
    // Les autres clubs : les trois joueurs montrés avant la création ont aussi le visage posé dans la carrière.
    const S = jeu.bridge.vm.run('S'), look = jeu.bridge.vm.run('nativePortraitLook'), visage = p => look(p, true).appearanceId;
    for (const c of S.clubs) assert.equal(new Set(c.players.map(p => portraits.hash(visage(p)) % 160)).size, c.players.length, 'effectif sans doublon : ' + c.name);
    let compares = 0;
    for (const c of S.clubs.filter((x, i) => i % 9 === 0)) {
      const { faces } = jeu.call('club_preview', { club: c.id }).meta.clubPreview, joueurs = new Map(c.players.map(p => [p.id, p]));
      for (const role of ['leader', 'best', 'prospect']) { assert.equal(faces[role].appearanceId, visage(joueurs.get(faces[role].id)), c.name + ' ' + role); compares++; }
    }
    assert.ok(compares >= 30, compares + ' visages comparés');
  } finally { jeu.fermer(); }
});

test('Même carrière hors visages, à la création et trois semaines plus tard', { timeout: 900000 }, () => {
  const ouvrir = visagesUnis => { const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, visagesJeunes: true, visagesUnis }); jeu.call('new_career', { mode: 'world-champ', club: CLUB }); return jeu; };
  const a = ouvrir(true), b = ouvrir(false), texte = jeu => JSON.stringify(sansVisages(jeu.bridge.vm.run('S')));
  try {
    assert.equal(texte(a) === texte(b), true, 'création');
    assert.equal(b.bridge.vm.run('S.visagesPersonnes'), undefined);
    for (let k = 0; k < 3; k++) for (const jeu of [a, b]) { const m = jeu.regler(jeu.call('snapshot')); if (m.next) M.jouerLeMatch(jeu, m); else jeu.regler(jeu.call('finish_round')); }
    assert.equal(texte(a) === texte(b), true, 'trois semaines');
  } finally { a.fermer(); b.fermer(); }
});

test('Trois clubs, avec et sans la règle des jeunes : les trois visages de l’aperçu sont ceux de l’effectif', { timeout: 1200000 }, () => {
  for (const [club, visagesJeunes] of [[0, true], [102, true], [70, false]]) {
    const jeu = M.ouvrir({ testVm: true, visagesUnis: true, visagesJeunes });
    try {
      const { faces } = jeu.call('club_preview', { club }).meta.clubPreview, effectif = new Map(jeu.call('new_career', { mode: 'world-champ', club }).squad.map(p => [p.id, p]));
      for (const role of ['leader', 'best', 'prospect']) assert.equal(dessin(faces[role]), dessin(effectif.get(faces[role].id)), club + ' ' + role);
    } finally { jeu.fermer(); }
  }
});

test('Le journal porte la règle ; une carrière d’avant garde les visages qu’elle montrait', { timeout: 1200000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-un-visage-')), copie = dir + '-copie'; let jeu;
  const ouvrir = (dataDir, visagesUnis) => M.ouvrir({ testVm: true, mandatoryPress: false, dataDir, deferredCommits: true, journal: true, savePolicy: 'mois', visagesJeunes: true, visagesUnis });
  const etat = () => jeu.bridge.vm.run('JSON.stringify({...S,calendarMail:null})');
  try {
    jeu = ouvrir(dir, true); jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB })); jeu.regler(jeu.call('train', { mode: 'normal' }));
    const fin = etat();
    fs.cpSync(dir, copie, { recursive: true }); fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu.bridge.close(); jeu = ouvrir(copie, false);
    assert.equal(jeu.bridge.vm.run('S.visagesUnis'), 1); assert.equal(etat() === fin, true, 'même carrière après réouverture');
    jeu.bridge.close(); fs.rmSync(copie, { recursive: true, force: true }); fs.mkdirSync(copie);
    jeu = ouvrir(copie, false); jeu.call('new_career', { mode: 'world-champ', club: CLUB }); const m0 = jeu.call('save'), ancienne = etat();
    jeu.bridge.close(); jeu = ouvrir(copie, true); const m = jeu.call('save');
    assert.equal(jeu.bridge.vm.run('S.visagesUnis'), undefined); assert.equal(etat() === ancienne, true, 'carrière d’avant inchangée');
    const avant = m.staff.teams.find(t => t.id === CLUB).members, attendu = jeu.bridge.vm.run('JSON.parse(JSON.stringify(S.staffCareer.people.flat()))').filter(p => p.clubId === CLUB);
    const ordre = new Map(avant.map((p, i) => [p.id, i])); attendu.sort((a, b) => ordre.get(a.id) - ordre.get(b.id)); staff.dedoublerVisages(attendu);
    assert.deepEqual(avant.map(dessin), attendu.map(dessin), 'staff : visages d’avant');
    assert.deepEqual(m.squad.map(dessin), m0.squad.map(dessin));
    assert.equal(dessin(m.clubLife.visagesDirection['pres-' + CLUB]), dessin({ id: 'pres-' + CLUB, age: 61, portraitRole: 'staff' }), 'président : visage d’avant');
  } finally { try { jeu?.bridge.close(); } catch (e) { /* déjà fermé */ } for (const d of [dir, copie]) fs.rmSync(d, { recursive: true, force: true }); }
});
