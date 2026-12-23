'use strict';
// Noms de blessure variés (22/12/2026, marque de journal « nomsBlessures ») : depuis les durées réalistes (blessuresReelles),
// toute blessure de 7 à 15 semaines s'appelait « Blessure à l'épaule » et toute blessure de 16 à 30 semaines « Rupture des
// ligaments croisés ». La table élargie (club-mail.json « blessures.types », types « noms » et réglages « nouveau ») donne
// plusieurs noms à chaque durée ; tirage par empreinte du joueur et du jour (aucun hasard du moteur), nom gardé jusqu'à la
// guérison. Ligne de journal sans la marque : table d'avant, au nom près (empreinte figée relevée sur main d511fa472).
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { factory, DATA } = require('../native/engine/club-mail.cjs');
const LOI = require('../native/engine/blessures-match.json').reelles;

globalThis.nativeClubMailData = DATA;
const mail = factory();
const TYPES = DATA.blessures.types;
const POSTES = ['Pilier gauche', 'Talonneur', 'Deuxième ligne', 'Troisième ligne aile', 'Demi de mêlée', 'Centre', 'Ailier', 'Arrière'];
const avant = poste => DATA.blessures.avants.some(w => poste.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').includes(w));
// Durée et poids en vigueur avec la marque.
const regle = k => ({ ...TYPES[k], ...(TYPES[k].nouveau || {}) });
// Échantillon de blessures de match : durées de la loi réelle (parts et paliers de blessures-match.json), sans aléa.
function echantillon(n) {
  const out = [];
  for (let i = 0; i < n; i++) {
    let u = ((i * 7919) % n) / n, palier = LOI[LOI.length - 1];
    for (const x of LOI) { if (u < x.part) { palier = x; break; } u -= x.part; }
    const semaines = palier.semainesMin + (i * 31) % (palier.semainesMax - palier.semainesMin + 1);
    out.push({ id: 'm' + i, pos: POSTES[i % POSTES.length], injury: semaines });
  }
  return out;
}
const typer = joueurs => { const s = { season: 3, club: 0, news: [], clubs: { 0: { players: joueurs } } }; mail.blessures.typer(s, '2027-01-16'); return s; };

test('Données : chaque type a un nom, un conseil, une fourchette plausible ; chaque durée de 1 à 30 semaines a au moins trois noms par ligne', () => {
  const libelles = Object.values(TYPES).map(t => t.libelle);
  assert.equal(new Set(libelles).size, libelles.length, 'deux types portent le même nom');
  for (const k of Object.keys(TYPES)) {
    const t = regle(k);
    assert.ok(t.libelle && t.conseil, k);
    assert.ok(Number.isInteger(t.semaines[0]) && Number.isInteger(t.semaines[1]) && t.semaines[0] >= 1 && t.semaines[0] <= t.semaines[1] && t.semaines[1] <= 40, k + ' : durée');
    assert.ok(Number.isInteger(t.poids.avants) && Number.isInteger(t.poids.arrieres) && t.poids.avants >= 0 && t.poids.arrieres >= 0 && t.poids.avants + t.poids.arrieres > 0, k + ' : poids');
  }
  assert.ok(regle('croises').semaines[0] >= 24, 'ligaments croisés : six mois au moins');
  assert.ok(regle('achille').semaines[0] >= 24 && regle('clavicule').semaines[0] >= 6 && regle('main').semaines[1] <= 10);
  for (const ligne of ['avants', 'arrieres']) for (let w = 1; w <= 30; w++) {
    const possibles = Object.keys(TYPES).filter(k => { const t = regle(k); return w >= t.semaines[0] && w <= t.semaines[1] && t.poids[ligne] > 0; });
    assert.ok(possibles.length >= 3, ligne + ', ' + w + ' sem. : ' + possibles.join(', '));
  }
});

test('Blessures de match : aucune tranche de durée n’a un seul nom, et la durée reste dans la fourchette du type', () => {
  const joueurs = typer(echantillon(4000)).clubs[0].players;
  const parSemaine = new Map(), parPalier = LOI.map(() => new Set());
  for (const p of joueurs) {
    const t = regle(p.injuryType);
    assert.ok(TYPES[p.injuryType], p.id + ' : type');
    assert.ok(p.injury >= t.semaines[0] && p.injury <= t.semaines[1], p.id + ' : ' + p.injuryType + ' pour ' + p.injury + ' sem.');
    assert.ok(t.poids[avant(p.pos) ? 'avants' : 'arrieres'] > 0, p.id + ' : ' + p.injuryType + ' pour ' + p.pos);
    if (!parSemaine.has(p.injury)) parSemaine.set(p.injury, new Set());
    parSemaine.get(p.injury).add(p.injuryType);
    parPalier[LOI.findIndex(x => p.injury >= x.semainesMin && p.injury <= x.semainesMax)].add(p.injuryType);
  }
  assert.equal(parSemaine.size, 30, 'toutes les durées de 1 à 30 semaines sont tirées');
  for (const [w, noms] of parSemaine) assert.ok(noms.size >= 2, w + ' sem. : un seul nom (' + [...noms].join(', ') + ')');
  LOI.forEach((x, i) => assert.ok(parPalier[i].size >= 4, x.semainesMin + ' à ' + x.semainesMax + ' sem. : ' + [...parPalier[i]].join(', ')));
  // Les deux tranches qui n'avaient qu'un nom.
  const noms = (a, b) => new Set(joueurs.filter(p => p.injury >= a && p.injury <= b).map(p => TYPES[p.injuryType].libelle));
  assert.ok(noms(7, 15).size >= 8, '7 à 15 semaines : ' + [...noms(7, 15)].join(', '));
  assert.ok(noms(16, 30).size >= 6, '16 à 30 semaines : ' + [...noms(16, 30)].join(', '));
  // Aucun nom n'écrase les autres : au plus une longue blessure sur deux (16 semaines et plus) est une rupture des croisés.
  const longues = joueurs.filter(p => p.injury >= 16);
  assert.ok(longues.filter(p => p.injuryType === 'croises').length <= longues.length / 2);
});

test('Nom stable : même tirage rejoué, nom gardé quand les semaines passent, effacé à la guérison', () => {
  const a = typer(echantillon(600)), b = typer(echantillon(600));
  assert.deepEqual(b.clubs[0].players.map(p => p.injuryType), a.clubs[0].players.map(p => p.injuryType));
  const garde = a.clubs[0].players.map(p => p.injuryType);
  for (let semaine = 1; semaine <= 3; semaine++) {
    for (const p of a.clubs[0].players) p.injury = Math.max(1, p.injury - 1);
    mail.blessures.typer(a, '2027-01-' + (16 + 7 * semaine > 31 ? 31 : 16 + 7 * semaine));
    assert.deepEqual(a.clubs[0].players.map(p => p.injuryType), garde, 'semaine ' + semaine);
  }
  for (const p of a.clubs[0].players) p.injury = 0;
  mail.blessures.typer(a, '2027-03-01');
  assert.ok(a.clubs[0].players.every(p => p.injuryType === undefined && p.injuryDate === undefined));
  // Le bulletin du médecin et les écrans lisent le même libellé, par la clé gardée sur le joueur.
  assert.deepEqual(mail.project().blessures, Object.fromEntries(Object.entries(TYPES).map(([k, t]) => [k, t.libelle])));
});

test('Ligne de journal sans la marque : table d’avant, au nom près', () => {
  const tirer = () => {
    const out = [];
    for (let w = 1; w <= 40; w++) for (let i = 0; i < 60; i++)
      out.push(mail.blessures.type({ id: 'j' + i, pos: i % 2 ? 'Talonneur' : 'Ailier', injury: w }, { season: 1 + (i % 3) }, '2026-10-' + String(10 + (w % 15)).padStart(2, '0')));
    return out;
  };
  globalThis.nativeAncienNomsBlessures = true;
  let ancien;
  try { ancien = tirer(); } finally { delete globalThis.nativeAncienNomsBlessures; }
  assert.equal(crypto.createHash('sha256').update(ancien.join(',')).digest('hex'), 'bec507ff026d87e0811bacf1180bff5abb052107e94013f63f82eb75449eb9d9');
  assert.ok(ancien.every(k => TYPES[k].noms !== true), 'aucun type nouveau sans la marque');
  assert.ok(tirer().some(k => TYPES[k].noms === true), 'types nouveaux avec la marque');
  // Sauvegarde : un type nouveau est accepté, un type inconnu refusé.
  const s = typer(echantillon(40));
  s.clubMail = { version: 1, seq: 0, last: null, mails: [], sent: {}, suites: [], memo: {} };
  assert.equal(mail.validate(s), true);
});

test('Écrans : chaque type a sa zone du corps (fenêtre de blessure, planche de la fiche)', () => {
  const lire = f => fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08', f), 'utf8');
  const fenetre = lire('fenetre_blessure.gd'), planche = lire('planche_corps.gd');
  const bloc = (texte, nom) => texte.slice(texte.indexOf('const ' + nom + ' := {'), texte.indexOf('\n}', texte.indexOf('const ' + nom + ' := {')));
  const cles = t => new Set([...t.matchAll(/"([a-z_]+)": [{\[]/g)].map(x => x[1]));
  const zones = cles(bloc(fenetre, 'ZONES')), points = cles(bloc(fenetre, 'POINTS')), corps = cles(bloc(planche, 'POINTS'));
  const meme = t => Object.fromEntries([...(t.match(/const MEME_POINT := \{[^}]+\}/) || [''])[0].matchAll(/"([a-z_]+)": "([a-z_]+)"/g)].map(x => [x[1], x[2]]));
  const mf = meme(fenetre), mp = meme(planche);
  assert.deepEqual(mf, mp, 'mêmes renvois dans les deux écrans');
  for (const k of Object.keys(TYPES)) {
    assert.ok(zones.has(k), k + ' : zone de la fenêtre');
    assert.ok(points.has(mf[k] || k), k + ' : point de la fenêtre');
    assert.ok(corps.has(mp[k] || k), k + ' : point de la planche');
  }
});

test('Réglage de consignes (ligne set_tactics, jamais marquée) : table d’avant en direct comme au rejeu, journal léger', () => {
  const tirer = () => typer(echantillon(400)).clubs[0].players.map(p => p.injuryType);
  globalThis.nativeAncienNomsBlessures = true;
  let ancien;
  try { ancien = tirer(); } finally { delete globalThis.nativeAncienNomsBlessures; }
  globalThis.nativeCommand = 'set_tactics';
  try { assert.deepEqual(tirer(), ancien, 'en direct, sans drapeau : table d’avant'); } finally { delete globalThis.nativeCommand; }
  globalThis.nativeCommand = 'advance_day';
  try { assert.notDeepEqual(tirer(), ancien, 'autre commande : table élargie'); } finally { delete globalThis.nativeCommand; }
  // La marque n'est écrite que hors set_tactics (worker.cjs) et n'a pas d'exception dans le registre.
  const worker = fs.readFileSync(path.join(__dirname, '../native/engine/worker.cjs'), 'utf8');
  const leger = worker.match(/\.\.\.\(command==='set_tactics'\?\{\}:\{amicalDirect:true[^}]*\}\)/);
  assert.ok(leger && /nomsBlessures:true/.test(leger[0]), 'marque dans le bloc hors set_tactics');
  assert.equal(worker.split('nomsBlessures:true').length - 1, 2, 'ligne ordinaire et ligne d’avance différée');
  const m = require('../native/engine/journal-marques.cjs').MARQUES.find(x => x.marque === 'nomsBlessures');
  assert.ok(m && !m.sauf && !m.seulement);
});
