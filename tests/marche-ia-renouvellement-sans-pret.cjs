'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu);
  // Deux fois le même décor : sans la marque masseTenue (règle d'avant : jusqu'au plafond de la ligue), puis avec (le club
  // reste aussi sous sa propre limite, décision de Léo du 29/12/2026).
  jeu.bridge.vm.run('globalThis.__decor=JSON.stringify(S)');
  const renouveler = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    S = JSON.parse(__decor);
    const c = S.clubs[S.worldMode.leagues.elite.members.find(id => id !== S.club)];
    for (const club of S.clubs) for (const p of club.players) p.contractEnd = S.season + 1;
    const pilier = c.players.filter(p => naturalSlot(p, 0)).sort((a, b) => roleNote(b) - roleNote(a))[0];
    c.players = c.players.filter(p => p === pilier || !naturalSlot(p, 0));
    const partant = c.players.filter(p => p !== pilier && aiRosterReleasable(c, p, new Set()))
      .sort((a, b) => roleNote(a) - roleNote(b) || a.id.localeCompare(b.id))[0];
    Object.assign(pilier, { age: 24, salary: 10000, contractEnd: S.season });
    Object.assign(partant, { age: 33, salary: 10000 });
    c.cash = 3000000;
    const plafond = aiRosterLeagueCap(c);
    const autres = c.players.filter(p => p !== pilier && p !== partant), reste = plafond - 9000;
    autres.forEach((p, i) => { p.salary = Math.floor(reste / autres.length) + Number(i < reste % autres.length); });
    const ecart = aiRosterPayroll(c) - plafond;
    ${ancien ? 'globalThis.nativeAncienMasseTenue = true;' : ''}
    try { aiRosterContracts(); } finally { delete globalThis.nativeAncienMasseTenue; }
    return {
      sousLimite: aiRosterPayroll(c) <= aiRosterWageLimit(c),
      ecart, prets: S.clubDirections.loans.length, salaire: c.players.find(p => p.id === pilier.id)?.salary ?? null,
      partant: S.economy.freeAgents.some(p => p.id === partant.id),
      masseAuPlafond: aiRosterPayroll(c) === plafond, cout: 3000000 - c.cash
    };
  })())`));
  const { sousLimite, ...resultat } = renouveler(true), tenu = renouveler(false);
  assert.deepEqual([tenu.sousLimite, tenu.partant, tenu.salaire >= 8500], [true, true, true], 'masse tenue : le pilier reste, le club passe sous sa limite : ' + JSON.stringify(tenu));
  jeu.bridge.vm.run('S=JSON.parse(__decor)');
  assert.deepEqual(resultat, { ecart: 11000, prets: 0, salaire: 9000, partant: true, masseAuPlafond: true, cout: 20000 });
  console.log('Renouvellement sans prêt après une libération : OK');

  // Piste C (21/12/2026, marque prolongeTitulaires) : un club géré prolonge ses 15 meilleurs au poste en fin de contrat comme
  // des joueurs indispensables, même sans place sous sa limite de salaires et même si l'âge fait échouer le mérite ; jamais
  // au-dessus du plafond de la ligue. Ligne de journal sans la marque : règle d'avant, le titulaire part libre. Deux autres
  // clubs de la même carrière, une bascule chacun.
  const titulaire = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const membres = S.worldMode.leagues.elite.members.filter(id => id !== S.club);
    const c = S.clubs[membres[${ancien ? 2 : 1}]];
    for (const club of S.clubs) for (const p of club.players) p.contractEnd = S.season + 2;
    const t = c.players.slice().sort((a, b) => roleNote(b) - roleNote(a) || a.id.localeCompare(b.id))[3];
    Object.assign(t, { age: 34, contractEnd: S.season });
    t.dev.retireAge = 40;
    c.cash = 5000000;
    const limite = aiRosterWageLimit(c), plafond = aiRosterLeagueCap(c), autre = c.players.find(p => p !== t);
    autre.salary += limite - aiRosterPayroll(c) + 100;
    const masse = aiRosterPayroll(c);
    S.aiRoster.lastContracts = S.season - 1;
    ${ancien ? 'globalThis.nativeAncienProlongeTitulaires = true;' : ''}
    try { aiRosterContracts(); } finally { delete globalThis.nativeAncienProlongeTitulaires; }
    const reste = c.players.find(p => p.id === t.id);
    return { auDessusLimite: masse > limite, sousPlafond: masse < plafond && aiRosterPayroll(c) <= plafond, garde: !!reste,
      fin: reste ? reste.contractEnd - S.season : null, libre: S.economy.freeAgents.some(p => p.id === t.id) };
  })())`));
  assert.deepEqual(titulaire(false), { auDessusLimite: true, sousPlafond: true, garde: true, fin: 1, libre: false }, 'titulaire prolongé malgré la limite et l’âge');
  assert.deepEqual(titulaire(true), { auDessusLimite: true, sousPlafond: true, garde: false, fin: null, libre: true }, 'ligne sans la marque : règle d’avant');
  console.log('Titulaire d’un club géré prolongé (règle du 21/12), libre avec l’ancienne règle : OK');

  // Piste C2 (21/12/2026, marque clubsGeresLibres) : pendant une fenêtre de recrutement, un club géré évalue la vraie note d'un
  // libre à ±2 près (au lieu de la déduire de son salaire : 58 sous 7 000 €) et sa limite de salaire s'élargit de 3 % pour un libre.
  const reperage = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const c = S.clubs[S.worldMode.leagues.elite.members.filter(id => id !== S.club)[3]];
    const p = S.economy.freeAgents.find(x => x.age >= 18 && x.age < 30);
    const avant = { rating: p.rating, salary: p.salary };
    Object.assign(p, { rating: 80, salary: 3000 });
    ${ancien ? 'globalThis.nativeAncienClubsGeresLibres = true;' : ''}
    try {
      const e = aiRosterEvidenceLibre(c, p), limite = aiRosterWageLimit(c);
      return { note: e.quality, fourchette: [e.noteMin, e.noteMax], fenetre: aiRosterWageLimitFenetre(c) - Math.round(limite * 1.03), hors: aiRosterWageLimitFenetre(c) === limite };
    } finally { delete globalThis.nativeAncienClubsGeresLibres; Object.assign(p, avant); }
  })())`));
  const nouveau = reperage(false), ancien = reperage(true);
  assert.ok(nouveau.note >= 78 && nouveau.note <= 82 && nouveau.fourchette[0] === nouveau.note - 2 && nouveau.fourchette[1] === nouveau.note + 2, 'note réelle à ±2 : ' + JSON.stringify(nouveau));
  assert.equal(nouveau.fenetre, 0, 'limite de la fenêtre : +3 %');
  assert.equal(nouveau.hors, false);
  assert.deepEqual([ancien.note, ancien.hors], [58, true], 'ligne sans la marque : note déduite du salaire, limite seule');
  console.log('Libre repéré par la cellule d’un club géré (règle du 21/12), salaire seul avec l’ancienne règle : OK');
  // Effet de la marge de la fenêtre : le meilleur joueur d'un club géré, rendu libre, demande 2 % de plus que ce que la limite
  // de salaire laisse ; la fenêtre de recrutement (aiRosterMarketProposals) le reprend avec la règle, jamais sans (ni à 99 %
  // de la limite, où les deux le reprennent).
  const signes = (part, ancien) => jeu.bridge.vm.run(`JSON.stringify(S.worldMode.leagues.elite.members.filter(id => id !== S.club).filter(id => {
    const c = S.clubs[id], q = [...c.players].sort((a, b) => b.rating - a.rating)[0], i = c.players.indexOf(q);
    const avant = { salary: q.salary, contractEnd: q.contractEnd };
    c.players.splice(i, 1);
    Object.assign(q, { salary: Math.round(aiRosterWageLimit(c) * ${part}) - aiRosterPayroll(c), contractEnd: null });
    ${ancien ? 'globalThis.nativeAncienClubsGeresLibres = true;' : ''}
    try { return aiRosterMarketProposals([{ c, urgent: true }], [q]).length > 0; }
    finally { delete globalThis.nativeAncienClubsGeresLibres; Object.assign(q, avant); c.players.splice(i, 0, q); }
  }))`);
  const marge = JSON.parse(signes(1.02, false)), margeAncienne = JSON.parse(signes(1.02, true));
  assert.ok(marge.length > 0, 'un libre à 102 % de la limite est repris pendant la fenêtre');
  assert.deepEqual(margeAncienne, [], 'sans la règle, aucun club ne dépasse sa limite');
  assert.deepEqual(JSON.parse(signes(0.99, true)), JSON.parse(signes(0.99, false)), 'sous la limite, la règle ne change rien');
  console.log('Marge de 3 % de la fenêtre appliquée au choix des clubs gérés (' + marge.length + ' clubs) : OK');
  // Garde de la fenêtre (22/12/2026) : les deux meilleurs libres notés 75 ou plus qui accepteraient notre club sont laissés.
  // Décor : notre effectif est mis à 78 le temps du calcul (à 4242, ces libres refuseraient notre club : vedettes-petits-clubs.cjs) ;
  // le meilleur libre (99) refuse toujours un XV à 78 et n'est pas gardé : les deux suivants (80 et 79) le sont.
  const gardes = ancien => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const pool = S.economy.freeAgents.filter(p => p.age >= 18 && p.age < 30).slice(0, 6), avant = pool.map(p => p.rating);
    const nous = club().players.map(q => q.rating);
    club().players.forEach(q => { q.rating = 78; });
    pool.forEach((p, i) => { p.rating = [74, 99, 80, 79, 75, 60][i]; });
    ${ancien ? 'globalThis.nativeAncienClubsGeresLibres = true;' : ''}
    try {
      const attendu = pool.filter(p => p.rating >= 75 && !vedetteRefus(p)).sort((a, b) => b.rating - a.rating).slice(0, 2).map(p => p.id);
      return { gardes: [...aiRosterLibresGardes(pool)], attendu, refus: !!vedetteRefus(pool[1]), suivants: [pool[2].id, pool[3].id] };
    } finally {
      delete globalThis.nativeAncienClubsGeresLibres;
      pool.forEach((p, i) => { p.rating = avant[i]; });
      club().players.forEach((q, i) => { q.rating = nous[i]; });
    }
  })())`));
  const garde = gardes(false);
  assert.equal(garde.refus, true, 'le meilleur libre (99) refuse notre club');
  assert.deepEqual(garde.attendu, garde.suivants, 'les deux suivants (80 et 79) acceptent notre club');
  assert.deepEqual(garde.gardes, garde.attendu, 'les deux meilleurs sont laissés pour nous');
  assert.deepEqual(gardes(true).gardes, [], 'sans la marque, aucun libre n’est laissé');
  console.log('Garde des deux meilleurs libres pendant la fenêtre : OK');
  // Libres de valeur (28/12/2026, marque libresDeValeur) : trois libres bien meilleurs que tous les titulaires trouvent un club à
  // la fenêtre, y compris un club à 40 joueurs ou plus, jamais au-delà de sa capacité ni de sa limite de salaires.
  const valeur = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((() => {
    const clubs = S.clubs.filter(c => c.id !== S.club);
    const stars = S.economy.freeAgents.filter(p => p.age >= 18 && p.age < 30).slice(-3);
    stars.forEach((p, i) => { p.rating = 99 - i; p.salary = 2000; p.price = 0; });
    const xv = new Map(clubs.map(c => [c.id, aiRosterTitulaires(c)])), r = aiRosterValeurReglages();
    const offres = aiRosterValeurOffres(stars[0], clubs, xv, r);
    globalThis.nativeAncienLibresDeValeur = true;
    const coupee = aiRosterValeurReglages();
    delete globalThis.nativeAncienLibresDeValeur;
    S.round = 13; S.economy.aiRecruitmentWindow = null;
    aiRosterRecruitmentWeek();
    const chez = stars.map(p => S.clubs.find(c => c.players.some(q => q.id === p.id)));
    return { coupee, offres: offres.length, grands: offres.filter(o => o.c.players.length >= 40).length,
      signes: chez.filter(Boolean).length, libres: stars.filter(p => S.economy.freeAgents.some(q => q.id === p.id)).length,
      capacite: chez.every(c => !c || c.players.length <= professionalCapacity(c)),
      salaires: chez.every(c => !c || aiRosterPayroll(c) <= aiRosterWageLimitFenetre(c)), tailles: chez.map(c => c?.players.length) };
  })())`));
  assert.equal(valeur.coupee, null, 'ligne sans la marque : pas de signature de valeur');
  assert.ok(valeur.offres > 0 && valeur.grands > 0, 'des clubs à 40 joueurs ou plus le veulent : ' + JSON.stringify(valeur));
  assert.deepEqual([valeur.signes, valeur.libres, valeur.capacite, valeur.salaires], [3, 0, true, true], JSON.stringify(valeur));
  console.log('Libres de valeur signés par les clubs gérés (' + valeur.tailles.join(', ') + ' joueurs) : OK');
} finally {
  jeu.fermer();
}
