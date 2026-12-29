'use strict';
// Libres crédibles (audit du 28/12/2026, marque libresCredibles) : demande bornée par les pairs sous contrat, baisse avec le temps
// sans club, salaire de l'ancien contrat effacé, marché libre borné par club.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  const lire = code => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {${code}})())`));
  const demande = lire(`
    const p = S.economy.freeAgents.find(x => x.age >= 25 && x.age <= 30);
    Object.assign(p, { rating: 84, salary: 30000 });
    p.population = { version: 1, origin: 'released', season: S.season, clubId: null, availableSince: S.season };
    const voir = () => salaryDemandBreakdown(p, 'recruit').asked;
    const pairs = salaireDesPairs(84, libresCredibles());
    const neuf = voir();
    S.round = 40;
    const tard = voir();
    globalThis.nativeAncienLibresCredibles = true;
    const ancien = voir();
    delete globalThis.nativeAncienLibresCredibles;
    S.round = 0;
    aiRosterTrimFreeAgents();
    const salaire = p.salary;
    aiRosterTrimFreeAgents();
    return { pairs, neuf, tard, ancien, salaire, encore: p.salary };`);
  const surcoutMax = 1.26;
  assert.ok(demande.neuf <= demande.pairs * surcoutMax, 'au plus ce que touchent ses pairs, surcoût de titulaire compris : ' + JSON.stringify(demande));
  assert.ok(demande.tard < demande.neuf, 'il baisse ses exigences avec le temps : ' + JSON.stringify(demande));
  assert.ok(demande.ancien > demande.tard, 'sans la marque, demande d’avant : ' + JSON.stringify(demande));
  assert.ok(demande.salaire <= demande.pairs && demande.salaire < 30000, 'le salaire de l’ancien contrat ne reste pas : ' + JSON.stringify(demande));
  assert.equal(demande.encore, demande.salaire, 'un second passage ne rabaisse rien');
  console.log('Demande d’un joueur sans club bornée et dégressive : OK');

  const marche = ancien => lire(`
    const cible = S.clubs.length * nativeAffairesReglages.libre.credible.parClub;
    const modele = S.economy.freeAgents.find(x => x.age >= 25 && x.age <= 30);
    const avant = S.economy.freeAgents, liste = S.manager.watch;
    const ajouts = Array.from({ length: cible + 50 }, (_, i) => ({ ...modele, id: 'essai-' + i, age: i === 1 ? 37 : 27, rating: i === 0 ? 40 : i === 1 ? 90 : 60 + (i % 20),
      population: { version: 1, origin: 'released', season: S.season, clubId: null, availableSince: S.season } }));
    const jeune = { ...modele, id: 'jeune', age: 19, rating: 30, population: { version: 1, origin: 'academy', season: S.season, clubId: null, availableSince: S.season } };
    delete jeune.joinedSeason;
    S.economy.freeAgents = [...ajouts, jeune]; S.manager.watch = ['essai-0'];
    ${ancien ? 'globalThis.nativeAncienLibresCredibles = true;' : ''}
    try {
      aiRosterTrimFreeAgents();
      const reste = S.economy.freeAgents;
      return { cible, taille: reste.length, ajouts: ajouts.length + 1, jeune: reste.some(p => p.id === 'jeune'), suivi: reste.some(p => p.id === 'essai-0'), vieux: reste.some(p => p.id === 'essai-1'), min: Math.min(...reste.filter(p => p.id !== 'essai-0' && p.id !== 'jeune').map(p => p.rating)) };
    } finally { delete globalThis.nativeAncienLibresCredibles; S.economy.freeAgents = avant; S.manager.watch = liste; }`);
  const neuf = marche(false), ancien = marche(true);
  assert.equal(neuf.taille, neuf.cible + 1, JSON.stringify(neuf));
  assert.equal(neuf.jeune, true, 'un jeune du centre fait sa première saison entière, même le moins bon');
  assert.equal(neuf.suivi, true, 'un joueur suivi reste, même le moins bon');
  assert.ok(neuf.min >= 60, 'les moins bons partent d’abord : ' + JSON.stringify(neuf));
  assert.deepEqual([neuf.vieux, ancien.vieux], [false, true], 'à 37 ans sans club, il raccroche (sans la marque, il reste)');
  assert.equal(ancien.taille, ancien.ajouts, 'sans la marque : aucun départ de plus');
  console.log('Marché libre borné par club : OK');

  // Les places libérées ne sont pas remplies par des joueurs tirés au sort (ils créaient de nouveaux très bons libres).
  const renfort = ancien => lire(`
    const state = S.aiRoster.population, avant = { libres: S.economy.freeAgents, market: S.market, etat: JSON.stringify(state) };
    const modele = avant.libres.find(x => x.age >= 25 && x.age <= 30);
    S.economy.freeAgents = Array.from({ length: S.clubs.length * nativeAffairesReglages.libre.credible.parClub }, (_, i) => ({ ...modele, id: 'plein-' + i, age: 27,
      population: { version: 1, origin: 'released', season: S.season, clubId: null, availableSince: S.season } }));
    state.referenceAccessible = 20000; state.lastPoolSeason = -1;
    const taille = S.economy.freeAgents.length;
    ${ancien ? 'globalThis.nativeAncienLibresCredibles = true;' : ''}
    try {
      aiRosterPrepareMarket();
      return { ajoutes: S.economy.freeAgents.length - taille, parPoste: AI_POPULATION_DEPTH.length * Math.max(2, Math.ceil(S.clubs.length / 14)) };
    } finally { delete globalThis.nativeAncienLibresCredibles; S.economy.freeAgents = avant.libres; S.market = avant.market; Object.assign(state, JSON.parse(avant.etat)); }`);
  const sobre = renfort(false), large = renfort(true);
  assert.ok(sobre.ajoutes <= sobre.parPoste, 'seulement de quoi couvrir chaque poste : ' + JSON.stringify(sobre));
  assert.ok(large.ajoutes > sobre.ajoutes, 'sans la marque, le complément d’avant : ' + JSON.stringify(large));
  console.log('Pas de remplaçants tirés au sort pour les départs : OK');

  // Partie rechargée : la fiche du marché est une copie de celle du vivier. Le salaire baisse des deux côtés, sinon la
  // sauvegarde était refusée à la bascule de saison (« Identité du marché différente du vivier disponible », 29/12/2026).
  const recharge = lire(`
    const p = S.economy.freeAgents.find(x => S.market.some(m => m.id === x.id));
    p.salary = 90000; S.market = JSON.parse(JSON.stringify(S.market));
    const fiche = S.market.find(m => m.id === p.id);
    fiche.salary = 90000;
    aiRosterTrimFreeAgents();
    return { copie: fiche !== p, vivier: [p.salary, p.price], marche: [fiche.salary, fiche.price] };`);
  assert.equal(recharge.copie, true);
  assert.ok(recharge.vivier[0] < 90000, 'le salaire a baissé : ' + JSON.stringify(recharge));
  assert.deepEqual(recharge.marche, recharge.vivier, 'même salaire et même prix au marché et au vivier');
  jeu.bridge.vm.run('nativeValidateSaved(true)');
  console.log('Marché et vivier d’accord après rechargement : OK');
} finally {
  jeu.fermer();
}
