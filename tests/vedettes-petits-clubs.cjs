'use strict';
// Petits clubs (choix de Léo, 07/12/2026 : « les vedettes refusent les petits clubs, et un joueur non observé reste
// incertain »). Constat d'origine : au plus petit club, 41 des 90 joueurs libres s'affichaient S+ pour 2 à 5 k€ par semaine,
// qualités connues exactement sans les avoir vus (leurs qualités dépassaient leur niveau d'une douzaine de points).
const assert = require('node:assert/strict');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const knowledge = require('../native/engine/player-knowledge.cjs').factory();

const MOTIF = 'Il vise un club plus ambitieux.';
const jeu = ouvrir({ reglesOfficielles: true, testVm: true });
try {
  const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 90 }));
  const vm = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));

  // 1. Joueurs libres des petits clubs : qualités au niveau du joueur.
  const bassin = vm("S.economy.freeAgents.filter(p=>String(p.id).startsWith('small-')).map(p=>[p.rating,CDNiveauCalcule.niveauJoueur(p).niveau])");
  assert.ok(bassin.length >= 30, 'bassin des petits clubs présent');
  const moyenne = bassin.reduce((n, [r, c]) => n + c - r, 0) / bassin.length;
  assert.ok(Math.abs(moyenne) <= 3, 'qualités au niveau du joueur (écart moyen ' + moyenne.toFixed(1) + ')');

  // 2. Les vedettes refusent : pastille dans la liste, offre refusée quel que soit le salaire.
  const notes = vm('S.clubs[S.club].players.map(p=>p.rating)').sort((a, b) => b - a).slice(0, 15);
  const nous = notes.reduce((n, v) => n + v, 0) / notes.length;
  const vrais = new Map(vm('S.market.map(p=>[p.id,p.rating])'));
  const vedettes = model.market.filter(p => vrais.get(p.id) > nous + 16);
  assert.ok(vedettes.length > 0, 'des joueurs bien au-dessus du club existent sur le marché');
  for (const p of vedettes) { assert.equal(p.available, false, p.name); assert.equal(p.reason, MOTIF, p.name); }
  const refus = jeu.brut('recruit', { playerId: vedettes[0].id, salary: 30000, years: 2, confirmed: true });
  assert.equal(refus.ok, false, 'offre à une vedette refusée');
  assert.match(refus.error, /club plus ambitieux/);
  const devis = jeu.brut('transfer_offer_quote', { playerId: vedettes[0].id });
  if (devis.ok) assert.ok(JSON.stringify(devis.model).includes(MOTIF), 'le devis dit pourquoi');
  // Relève du recrutement : même refus, signalé sur la ligne.
  const releve = (model.clubLife.regenScouting?.candidates || []).filter(p => p.reason === MOTIF.slice(0, -1));
  assert.ok(releve.length > 0, 'des vedettes dans la relève');
  for (const p of releve) { assert.equal(p.available, false, p.name); assert.equal(p.vedette, true, p.name); }
  assert.ok(vedettes.every(p => p.vedette === true), 'refus signalé sur la ligne');
  // Un joueur de notre niveau vient toujours.
  assert.ok(model.market.some(p => vrais.get(p.id) <= nous + 5 && p.reason !== MOTIF), 'des joueurs à notre portée restent');

  // 3. Jamais observé : pas de qualités exactes, une idée du staff (fourchette large) qui n'est pas la vraie valeur.
  const libre = model.market.find(p => p.knowledge?.stage === 'unobserved');
  assert.ok(libre, 'joueur jamais observé sur le marché');
  assert.notEqual(libre.knowledge.exact, true, 'pas de qualités exactes');
  assert.equal(libre.knowledge.qualitesLargeur, 17);
  assert.equal(libre.rating, null);
  assert.equal(Object.hasOwn(libre, 'ecart'), false, 'le décalage du staff ne part pas à l’écran');
  assert.equal(libre.ratingRange.max - libre.ratingRange.min, 16);
  const plages = Object.entries(libre.attributesV2Range || {});
  assert.ok(plages.length >= 20, 'qualités en fourchette');
  for (const [cle, r] of plages) assert.equal(libre.attributesV2[cle], (r.min + r.max) / 2, 'qualité = milieu, jamais la vraie valeur : ' + cle);
  // Liste entre clubs : jamais le Niveau calculé du moteur pour un joueur jamais vu.
  const entre = (model.clubLife.interclubMarket?.candidates || model.clubLife.interclubMarket?.players || []).filter(p => p.knowledge?.stage === 'unobserved');
  for (const p of entre.slice(0, 200)) assert.equal(p.niveauCalcule, undefined, 'entre clubs : ' + p.name);
  const adverse = jeu.call('club_sheet', { club: 0 }).clubSheet.squad.filter(p => p.knowledge?.stage === 'unobserved');
  assert.ok(adverse.length > 20);
  for (const p of adverse) assert.equal(p.niveauCalcule, undefined, 'fiche adverse : ' + p.name);
  // La rumeur ne fait jamais un phénomène d’un joueur qui accepterait de venir : au plus notre moyenne + 4.
  const accessibles = model.market.filter(p => p.knowledge?.stage === 'unobserved' && vrais.get(p.id) <= nous + 10);
  assert.ok(accessibles.length > 10, 'des joueurs libres jamais vus à notre portée');
  for (const p of accessibles) assert.ok((p.ratingRange.min + p.ratingRange.max) / 2 <= Math.round(nous + 4), 'surévalué : ' + p.name);
} finally { jeu.fermer(); }

// 4. Observé : qualités précises, comme avant. Nos joueurs : inchangés.
const etat = {
  season: 1, club: 0, round: 0, clubs: [{ id: 0, players: [{ id: 'a', rating: 60, age: 25 }] }, { id: 1, players: [{ id: 'b', rating: 80, age: 25 }, { id: 'c', rating: 80, age: 25 }] }],
  manager: { reports: [{ playerId: 'c', mission: 'm1', note: 80, potential: 85, season: 1, week: 0 }] }, market: [], economy: { week: 0 },
};
const vue = knowledge.visibility(etat);
assert.equal(vue.a.knowledge.owned, true);
assert.equal(vue.a.ecart, undefined);
assert.equal(vue.b.knowledge.exact, undefined, 'jamais observé : incertain');
assert.equal(vue.b.knowledge.qualitesLargeur, 17);
assert.ok(Math.abs(vue.b.ecart) >= 3, 'l’idée du staff est décalée');
assert.equal(vue.c.knowledge.exact, true, 'observé : précis');
assert.equal(vue.c.knowledge.qualitesLargeur, undefined);
console.log('vedettes-petits-clubs : OK');
