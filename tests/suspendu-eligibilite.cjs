'use strict';

const assert = require('node:assert/strict');
const { before, after, beforeEach, test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, internationalCareer: false });
const vm = jeu.bridge.vm;
const run = source => vm.run(source);
const quot = JSON.stringify;
const groupe = model => [...model.lineup, ...model.reserves];
const aptes = ids => ids.filter(Boolean);
let base, seed, titulaire, adversaire, slot;

before(() => {
  const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  M.jusquAuMatch(jeu, model);
  const ready = jeu.call('auto_lineup');
  assert.equal(ready.meta.mode, 'world');
  assert.equal(ready.meta.calendarCadence.matchReady, true);
  assert.equal(ready.selection.valid, true);
  slot = 0;
  titulaire = ready.lineup[slot];
  assert.equal(run(`player(${quot(titulaire)}).injury`), 0);
  adversaire = run(`(() => {
    const c = S.clubs[nextMatch().find(i => i !== S.club)];
    return managerSheet(c, club(), 'Sec', difficultyLevel()).lineup[0];
  })()`);
  assert.ok(adversaire);
  base = run('JSON.stringify(S)');
  seed = vm.seed();
});

beforeEach(() => {
  vm.ctx.suspenduBase = base;
  run('S=JSON.parse(suspenduBase);delete globalThis.suspenduBase');
  vm.setSeed(seed);
});

after(() => jeu.fermer());

function suspendre(id, matchs = 1) {
  run(`(() => {
    const p = S.clubs.flatMap(c => c.players).find(p => p.id === ${quot(id)});
    if (p.injury) throw Error('Titulaire blessé dans la fixture');
    p.suspension = ${matchs};
  })()`);
}

function verifierProjection(model, matchs) {
  const ligne = model.squad.find(p => p.id === titulaire);
  assert.equal(ligne.injury, 0);
  assert.equal(ligne.suspension, matchs, 'Effectif : compteur de suspension visible');
  assert.equal(ligne.status, 'Suspendu', 'Effectif : statut suspendu');
  assert.equal(ligne.shirtNumber, null, 'Effectif : aucun maillot affiché pour le suspendu');
  assert.ok(model.selection.slots.every(s => !s.eligibleIds.includes(titulaire)), 'Composition : suspendu absent des candidats éligibles');
}

test('Effectif et Composition : projection suspendue, ancienne feuille signalée', () => {
  suspendre(titulaire);
  const model = jeu.call('snapshot');
  verifierProjection(model, 1);
  assert.equal(model.selection.valid, false, 'la feuille contient encore un joueur indisponible');
});

test('Composition : affectation manuelle refusée et feuille conservée', () => {
  suspendre(titulaire);
  const avant = run('JSON.stringify([S.lineup,S.reserves])');
  const r = jeu.brut('set_lineup', { slot, playerId: titulaire });
  assert.equal(r.ok, false, 'le poste naturel ne rend pas le joueur disponible');
  assert.match(r.error, /Joueur absent, blessé ou non qualifié\./u);
  assert.equal(run('JSON.stringify([S.lineup,S.reserves])'), avant);
});

test('Composition automatique et feuille déléguée au staff : 23 joueurs éligibles', () => {
  suspendre(titulaire);
  const auto = groupe(jeu.call('auto_lineup'));
  const staff = jeu.call('begin_match', { delegated: true, composition: true });
  const deleguee = run('(()=>{const s=S.live.sheets[S.live.userSide];return [...s.on,...s.bench]})()');
  assert.ok(staff.live);
  for (const [voie, ids] of [['auto', auto], ['staff', deleguee]]) {
    assert.equal(new Set(aptes(ids)).size, 23, voie);
    assert.ok(!ids.includes(titulaire), `le suspendu est écarté par la voie ${voie}`);
  }
});

test('Match complet : l’adversaire IA écarte son titulaire suspendu', () => {
  suspendre(adversaire, 2);
  assert.ok(jeu.call('begin_match', { delegated: true, composition: false }).live);
  const ids = run('(()=>{const s=S.live.sheets[1-S.live.userSide];return [...s.on,...s.bench]})()');
  assert.equal(new Set(aptes(ids)).size, 23);
  assert.ok(!ids.includes(adversaire), 'le suspendu adverse ne figure ni dans le XV ni sur le banc');
});

test('JIFF : un qualifié suspendu ne peut pas servir à atteindre le quota', () => {
  const retenu = run(`(() => {
    const c = S.clubs[S.worldMode.leagues.elite.members[0]];
    const p = c.players.find(p => !p.injury && slotEligible(p, 0));
    const titulaire = c.players.find(q => q !== p && !q.injury && slotEligible(q, 0));
    const quota = CDJiff.qualifierFor(S, c.id);
    if (!p || !titulaire || !quota) throw Error('Fixture JIFF incomplète');
    for (const q of c.players) CDJiff.setStatus(S, q.id, q === p ? [1, 0, 5] : [0, 0, 0]);
    if (!quota.yes(p) || quota.yes(titulaire)) throw Error('Statuts JIFF de la fixture');
    const sheet = { lineup: [titulaire.id], bench: [] };
    if (CDJiff.comply(S, c, sheet).lineup[0] !== p.id) throw Error('Le quota doit choisir le joueur apte');
    p.suspension = 1;
    return CDJiff.comply(S, c, sheet).lineup[0] === p.id;
  })()`);
  assert.equal(retenu, false);
});

test('Feuille déjà composée : coup d’envoi, Continuer et reliquat de suspension', () => {
  suspendre(titulaire, 2);
  assert.equal(run(`S.lineup[${slot}]`), titulaire);
  let model = jeu.call('begin_match', { delegated: true, composition: false });
  assert.ok(model.live, 'coup d’envoi sans action supplémentaire en Composition');
  const ids = run('(()=>{const s=S.live.sheets[S.live.userSide];return [...s.on,...s.bench]})()');
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  model = jeu.regler(jeu.call('finish_round'));
  assert.equal(model.meta.calendarCadence.canAdvance, true, 'Continuer après le résultat');
  const date = model.meta.calendarToday;
  model = jeu.call('advance_day', { fromDate: date });
  assert.ok(model.meta.calendarToday > date);
  const reliquat = run(`player(${quot(titulaire)}).suspension`);
  console.log(`Carrière Monde après le match et Continuer : suspension 2 → ${reliquat}`);
  // Purge le jour du match (tests/suspendu-purge.cjs) : le titulaire apte, écarté de la feuille, purge ce match.
  assert.equal(reliquat, 1);
  assert.equal(new Set(aptes(ids)).size, 23);
  assert.ok(!ids.includes(titulaire), 'la feuille a été réparée et le suspendu n’a pas joué');
  run(`player(${quot(titulaire)}).suspension=0`);
  assert.ok(jeu.call('snapshot').selection.slots[slot].eligibleIds.includes(titulaire), 'joueur de nouveau éligible à zéro');
});

test('Effectif court : un espoir disponible complète la feuille avant le coup d’envoi', () => {
  run(`(() => {
    const disponibles = new Set([...S.lineup, ...S.reserves]);
    disponibles.delete(${quot(titulaire)});
    for (const p of club().players) if (!disponibles.has(p.id)) p.suspension = 1;
  })()`);
  const model = jeu.call('begin_match', { delegated: true, composition: false });
  assert.ok(model.live, 'coup d’envoi même sans autre pro');
  const feuille = run(`(() => {
    const s = S.live.sheets[S.live.userSide];
    return [...s.on, ...s.bench].filter(Boolean).map(id => ({ id, espoir: !!player(id).espoirLoan }));
  })()`);
  assert.equal(new Set(feuille.map(p => p.id)).size, 23);
  assert.ok(feuille.some(p => p.espoir), 'un espoir complète les 22 pros');
  assert.ok(feuille.every(p => p.id !== titulaire));
});

test('Sauvegarde/rechargement et export/import conservent une suspension', () => {
  suspendre(titulaire, 2);
  jeu.call('save');
  const document = jeu.call('export').meta.exportText;
  jeu.bridge.close();
  const recharge = M.ouvrir({ dataDir: jeu.dataDir, testVm: true, mandatoryPress: false, internationalCareer: false });
  try {
    const sauvegarde = recharge.call('snapshot');
    assert.equal(recharge.bridge.vm.run(`player(${quot(titulaire)}).suspension`), 2);
    recharge.bridge.vm.run(`delete player(${quot(titulaire)}).suspension`);
    const importe = recharge.call('import', { text: document });
    assert.equal(recharge.bridge.vm.run(`player(${quot(titulaire)}).suspension`), 2);
    verifierProjection(sauvegarde, 2);
    verifierProjection(importe, 2);
  } finally { recharge.fermer(); }
});
