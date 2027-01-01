'use strict';

// Feuille incomplète (décision de Léo du 31/12/2026) : les jeunes du centre d'abord (montée le temps du match), les
// renforts payants en second choix et seulement s'ils sont nettement meilleurs. Le devis montre les jeunes que le coup
// d'envoi ferait monter.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

const lire = (jeu, e) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + e + ')'));
const masse = jeu => lire(jeu, 'budgetMasse(club())');
const trie = liste => [...liste].sort();

// Une seule carrière créée et menée jusqu'au match ; chaque scénario la réimporte. Vingt et un joueurs disponibles,
// première ligne doublée : les places 22 et 23 restent vides.
let depart = null;
function ouvrirCourt(feuille) {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  if (!depart) {
    jusquAuMatch(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff' })));
    lire(jeu, `(() => {
      const par = [...club().players].sort((a, b) => b.rating - a.rating), garder = new Set();
      for (const i of [0, 1, 2]) par.filter(p => p.pos === POS[i]).slice(0, 2).forEach(p => garder.add(p.id));
      for (const p of par) if (garder.size < 21) garder.add(p.id);
      for (const p of club().players) { p.injury = 0; p.suspension = garder.has(p.id) ? 0 : 3; }
      return 1;
    })()`);
    depart = jeu.call('export').meta.exportText;
  } else jeu.call('import', { text: depart });
  if (feuille !== 'staff') jeu.regler(jeu.call('set_delegation', { key: 'feuille', mode: feuille }));
  return { jeu, m: jeu.regler(jeu.call('auto_lineup')) };
}
// Aucun joueur libre ne dépasse les jeunes, sauf celui que la suite désigne.
const libres = (jeu, niveau) => lire(jeu, `(() => { for (const p of [...S.economy.freeAgents, ...S.market]) p.rating = Math.min(p.rating, ${niveau}); return 1; })()`);
const feuilleJouee = jeu => lire(jeu, '[...S.live.sheets[S.live.userSide].on, ...S.live.sheets[S.live.userSide].bench]');
// Poste de la place (maillot couvert) et critère « joue à ce poste » de la Composition (mêmes rôles : ailiers, centres…).
const ROLES = [1, 2, 3, 4, 4, 6, 6, 8, 9, 10, 11, 12, 12, 11, 15];
const joue = place => `(x => { const a = nativePositionAptitudes.project(x), role = ${JSON.stringify(ROLES)}[nativePositionAptitudes.positionNumber(${place}) - 1];
  return [a.primaryPosition, ...a.primaryPositions, ...a.secondaryPositions].some(n => ${JSON.stringify(ROLES)}[n - 1] === role); })`;
// Un libre désigné (au poste de la place, ou surtout pas) reçoit la note voulue ; rend son identifiant.
const designer = (jeu, place, niveau, auPoste = true) => lire(jeu, `(() => {
  const p = S.economy.freeAgents.find(x => ${joue(place)}(x) === ${auPoste} && ${auPoste ? 'true' : "x.pos === POS[0]"} && !x.injury && !(x.suspension > 0) && !CDWorldCareer.clubReleaseOn(S, x.id) && x.age < 30);
  for (const x of [p, ...S.market.filter(q => q.id === p.id)]) { x.rating = ${niveau}; x.salary = 900; }
  return p.id;
})()`);

test('Devis : les jeunes du coup d’envoi, sans toucher à la carrière ; « Faire monter » les place sans contrat', () => {
  const { jeu } = ouvrirCourt('staff');
  try {
    libres(jeu, 40);
    const avant = lire(jeu, '[S, nativeRandomPreview(() => Math.random())]');
    const devis = jeu.call('snapshot').selection.coverage;
    assert.deepEqual(lire(jeu, '[S, nativeRandomPreview(() => Math.random())]'), avant, 'le devis ne change rien');
    assert.equal(devis.jeunes?.length, 2, 'un jeune par place vide');
    for (const j of devis.jeunes) assert.ok(j.name && j.age >= 18 && j.rating > 0 && j.label && j.number, JSON.stringify(j));
    assert.deepEqual(devis.complement, { contracts: [], totalWeeklySalary: 0 }, 'aucun renfort meilleur : aucun proposé');
    const ids = devis.jeunes.map(j => j.id), effectif = lire(jeu, 'club().players.length');
    assert.throws(() => jeu.call('espoirs_monter', { confirmed: true, expectedIds: ['autre'] }), /feuille a changé/);
    const m = jeu.call('espoirs_monter', { confirmed: true, expectedIds: ids });
    assert.equal(m.selection.valid, true, m.selection.errors.join(' '));
    assert.deepEqual(devis.jeunes.map(j => m.selection.slots[j.slot].playerId), ids, 'aux places annoncées');
    assert.equal(lire(jeu, 'club().players.length'), effectif + 2);
    assert.ok(lire(jeu, `club().players.filter(p => ${JSON.stringify(ids)}.includes(p.id)).every(p => p.espoirLoan)`), 'prêtés pour ce match');
    jeu.call('begin_match');
    assert.ok(ids.every(id => feuilleJouee(jeu).includes(id)), 'les jeunes jouent');
  } finally { jeu.fermer(); }
});

test('Sans rien choisir, le coup d’envoi fait monter les jeunes du devis', () => {
  const { jeu, m } = ouvrirCourt('staff');
  try {
    const ids = m.selection.coverage.jeunes.map(j => j.id);
    jeu.call('begin_match');
    const feuille = feuilleJouee(jeu);
    assert.ok(ids.every(id => feuille.includes(id)), 'mêmes jeunes : ' + ids.join(', '));
  } finally { jeu.fermer(); }
});

test('Renfort nettement meilleur : proposé avec son coût ; l’autre place reste au jeune', () => {
  const { jeu, m } = ouvrirCourt('staff');
  try {
    libres(jeu, 40);
    const [premier, second] = m.selection.coverage.jeunes;
    const libre = designer(jeu, premier.slot, premier.niveau + 2);
    assert.deepEqual(jeu.call('snapshot').selection.coverage.complement.contracts, [], 'deux points de plus : pas nettement meilleur');
    lire(jeu, `(() => { for (const x of [...S.economy.freeAgents, ...S.market]) if (x.id === ${JSON.stringify(libre)}) x.rating = ${premier.niveau} + 12; return 1; })()`);
    const devis = jeu.call('snapshot').selection.coverage;
    const [renfort] = devis.complement.contracts;
    assert.equal(devis.complement.contracts.length, 1, JSON.stringify(devis.complement));
    assert.equal(renfort.id, libre);
    assert.equal(renfort.slot, premier.slot + 1);
    assert.ok(renfort.name && renfort.salary > 0);
    assert.equal(devis.complement.totalWeeklySalary, renfort.salary);
    // La ligne dit qui il remplace, à quelle place, avec son poste et son niveau.
    assert.deepEqual([renfort.remplaceId, renfort.remplaceNom], [premier.id, premier.name], 'à la place du jeune nommé');
    assert.ok(renfort.poste && renfort.niveau >= premier.niveau + 5, 'écart mesuré au poste de la place ' + JSON.stringify(renfort));
    const effectif = lire(jeu, 'club().players.length');
    const signe = jeu.call('promote_cover', { confirmed: true, complement: true, expectedSlots: devis.slots,
      expectedTotalWeeklySalary: devis.complement.totalWeeklySalary, expectedContracts: devis.complement.contracts });
    assert.equal(signe.selection.valid, true, signe.selection.errors.join(' '));
    assert.equal(signe.selection.slots[premier.slot].playerId, libre, 'le renfort à la place annoncée');
    assert.equal(signe.selection.slots[second.slot].playerId, second.id, 'le jeune garde l’autre place');
    assert.ok(!signe.squad.some(p => p.id === renfort.remplaceId), 'le jeune remplacé est rentré au centre');
    assert.equal(lire(jeu, 'club().players.length'), effectif + 2, 'un contrat et un jeune, aucun espoir payé en plus');
    assert.equal(signe.meta.coverage.totalWeeklySalary, renfort.salary);
  } finally { jeu.fermer(); }
});

test('Renfort au poste de la place seulement : un pilier, même bien plus fort, ne remplace pas un demi d’ouverture', () => {
  const { jeu, m } = ouvrirCourt('staff');
  try {
    libres(jeu, 40);
    const [premier] = m.selection.coverage.jeunes;
    designer(jeu, premier.slot, premier.niveau + 12, false);
    assert.deepEqual(jeu.call('snapshot').selection.coverage.complement.contracts, [], 'pas de renfort hors poste');
    const bon = designer(jeu, premier.slot, premier.niveau + 12);
    assert.deepEqual(jeu.call('snapshot').selection.coverage.complement.contracts.map(c => c.id), [bon], 'au bon poste : proposé, pas le pilier');
  } finally { jeu.fermer(); }
});

test('« Je fais moi-même » : le renfort signé laisse la feuille ; les jeunes ne prennent que les places vides', () => {
  const { jeu, m } = ouvrirCourt('manuel');
  try {
    libres(jeu, 40);
    const [premier] = m.selection.coverage.jeunes;
    designer(jeu, premier.slot, premier.niveau + 12);
    const feuille = lire(jeu, '[S.lineup, S.reserves]');
    const devis = jeu.call('snapshot').selection.coverage, effectif = lire(jeu, 'club().players.length');
    assert.equal(devis.complement.contracts.length, 1, JSON.stringify(devis.complement));
    jeu.call('promote_cover', { confirmed: true, complement: true, expectedSlots: devis.slots,
      expectedTotalWeeklySalary: devis.complement.totalWeeklySalary, expectedContracts: devis.complement.contracts });
    assert.deepEqual(lire(jeu, '[S.lineup, S.reserves]'), feuille, 'feuille du manager intacte');
    assert.equal(lire(jeu, 'club().players.length'), effectif + devis.complement.contracts.length, 'aucun jeune resté au groupe');
    const jeunes = jeu.call('snapshot').selection.coverage?.jeunes ?? [];
    if (jeunes.length) {
      const apres = jeu.call('espoirs_monter', { confirmed: true, expectedIds: jeunes.map(j => j.id) });
      const places = apres.selection.slots.map(s => s.playerId || null), initiales = feuille.flat();
      initiales.forEach((id, slot) => { if (id) assert.equal(places[slot], id, 'place ' + (slot + 1) + ' inchangée'); });
    }
  } finally { jeu.fermer(); }
});

test('Ni salaire ni contrat : la masse ne bouge pas ; retour au centre après le match', () => {
  const { jeu, m } = ouvrirCourt('staff');
  try {
    const ids = m.selection.coverage.jeunes.map(j => j.id), avant = masse(jeu), affichee = m.finance.wage;
    jeu.call('espoirs_monter', { confirmed: true, expectedIds: ids });
    assert.equal(masse(jeu), avant, 'masse hebdomadaire inchangée');
    assert.equal(jeu.call('snapshot').finance.wage, affichee, 'masse affichée inchangée');
    jeu.call('begin_match');
    jeu.call('delegate');
    jeu.call('finish_round');
    assert.deepEqual(trie(lire(jeu, `S.development.academy.filter(p => ${JSON.stringify(ids)}.includes(p.id)).map(p => p.id)`)), trie(ids), 'rendus au centre');
    assert.ok(lire(jeu, `club().players.every(p => !p.espoirLoan)`));
  } finally { jeu.fermer(); }
});
