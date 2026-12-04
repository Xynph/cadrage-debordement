'use strict';
// Retours de prêt (règles vMarche 2) : les retours ont lieu à la semaine 0, comme main, après montées, descentes et
// ajustements des achats de la bascule ; les renouvellements de fin de saison lisent seulement une projection.
// Quatre cas de la relecture Codex (R-retours-pret) :
// 1. vivier : un prêté libéré faute de place reste disponible au mercato (date de disponibilité remise à la saison) ;
// 2. échéances : aucun joueur en fin de contrat n'est oublié par la projection (départ anticipé pour faire de la place) ;
// 3. relégation : le plafond lu est celui de la nouvelle saison, le prêté rentre ;
// 4. achats : l'ajustement de masse des achats de la bascule ne libère pas un prêté qui rentre.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const cadre = corps => `(() => {
  const avant = JSON.stringify(S);
  const fonctions = { cap: aiRosterLeagueCap, limite: aiRosterWageLimit, place: aiRosterRoomPicks, priorite: aiRosterPriority };
  try {
    const [l1, l2, h1, h2] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .sort((x, y) => x - y).slice(0, 4).map(id => S.clubs[id]);
    for (const c of S.clubs) for (const p of c.players) { p.contractEnd = S.season + 2; p.age = Math.min(p.age, 29); }
    S.clubDirections.loans = S.clubDirections.loans.filter(l => ![l1, l2, h1, h2].some(x => x.id === l.from || x.id === l.to));
    const caps = new Map(), limites = new Map();
    aiRosterLeagueCap = c => caps.get(c.id) ?? Infinity;
    aiRosterWageLimit = c => limites.get(c.id) ?? 1e9;
    const hors = c => c.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s))).sort((x, y) => x.id.localeCompare(y.id));
    const preter = (p, home, host, salaire) => {
      Object.assign(p, { salary: salaire, age: 21 });
      home.players = home.players.filter(q => q !== p); host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    const masse = (joueurs, total) => joueurs.forEach((p, i, tous) => {
      p.salary = Math.floor(total / tous.length) + Number(i < total % tous.length);
    });
    const ou = p => S.clubs.filter(k => k.players.some(q => q.id === p.id)).map(k => k.id);
    const libre = p => S.economy.freeAgents.some(q => q.id === p.id);
    ${corps}
  } finally {
    S = JSON.parse(avant);
    aiRosterLeagueCap = fonctions.cap; aiRosterWageLimit = fonctions.limite; aiRosterRoomPicks = fonctions.place;
    aiRosterPriority = fonctions.priorite;
    if (typeof aiRosterLoanPlans !== 'undefined') aiRosterLoanPlans = null;
  }
})()`;

const VIVIER = cadre(`
    aiRosterRoomPicks = () => null;
    const a = hors(l1)[0], b = hors(l2)[0], c = hors(l2)[1];
    preter(a, l1, h1, 12000); preter(b, l2, h1, 4000); preter(c, l2, h2, 16000);
    masse(l1.players, 205760); masse(l2.players, 200760);
    caps.set(l1.id, 205769); caps.set(l2.id, 205769);
    limites.set(h1.id, aiRosterPayroll(h1) - 16000 + 14000); limites.set(h2.id, aiRosterPayroll(h2) - 16000 + 8000);
    // Recruté libre il y a deux saisons.
    c.population = { version: 1, origin: 'released', season: S.season - 2, clubId: null, availableSince: S.season - 2 };
    aiRosterContracts(); S.season++; nativeClubDirections._internal.returnLoans();
    return { clubs: ou(c), libre: libre(c), disponibleDepuis: c.population.availableSince, saison: S.season,
      vivierActif: aiRosterPopulationActive() };`);

const ECHEANCES = cadre(`
    const joueurs = hors(l1), a = joueurs[0], p = joueurs[1], q = joueurs[2];
    preter(a, l1, h1, 10000);
    limites.set(h1.id, aiRosterPayroll(h1) - 10000);
    const autres = l1.players.filter(x => x !== p && x !== q);
    masse(autres, 79000);
    Object.assign(p, { salary: 6000, contractEnd: S.season });
    Object.assign(q, { salary: 10000, contractEnd: S.season, age: q.dev.retireAge - 1 });
    caps.set(l1.id, 100000);
    // P est le moins utile du prêteur : premier choisi pour faire de la place.
    aiRosterPriority = (c, x) => x === p ? -100 : x === q ? -50 : 100;
    const saison = S.season;
    aiRosterContracts();
    const echus = S.clubs.filter(c => c.id !== S.club).flatMap(c => c.players.filter(x => x.contractEnd != null && x.contractEnd <= saison).map(x => c.id + ':' + x.id));
    S.season++; nativeClubDirections._internal.returnLoans();
    return { echus, pret: ou(a), p: { clubs: ou(p), libre: libre(p) } };`);

const RELEGATION = cadre(`
    aiRosterRoomPicks = () => null;
    const a = hors(l1)[0];
    preter(a, l1, h1, 12000);
    masse(l1.players, 205760);
    caps.set(l1.id, 205769);
    limites.set(h1.id, aiRosterPayroll(h1) - 12000);
    aiRosterContracts();
    // Changement de division de la bascule : le plafond de la nouvelle saison s'applique au retour.
    caps.set(l1.id, 300000);
    S.season++; nativeClubDirections._internal.returnLoans();
    return { clubs: ou(a), libre: libre(a), ids: { l1: l1.id } };`);

const ACHAT = cadre(`
    const joueurs = hors(l1), b = joueurs[0], x = joueurs[1];
    preter(b, l1, h1, 8000);
    masse(l1.players.filter(p => p !== x), 90000); x.salary = 10000;
    caps.set(l1.id, 120000); limites.set(l1.id, 105000);
    aiRosterPriority = (c, p) => p === b ? -100 : 100;
    aiRosterContracts();
    // Arrivée X de la bascule (achat) : ajustement de masse des achats, comme settleContracts.
    calIAArrivees = new Map([[l1.id, { salaires: x.salary, ids: new Set([x.id]) }]]);
    calIAMasseBascule();
    S.season++; nativeClubDirections._internal.returnLoans();
    return { clubs: ou(b), libre: libre(b), ids: { l1: l1.id } };`);

// Repli au-delà de 8 prêts liés (suivi Codex) : un hôte à 2 000 € de marge, aucun retour possible, prêts de 2 000 €,
// six de 4 000 € et deux de 1 000 € dans cet ordre. Main en rompt sept ; le plan n'en rompt pas plus.
const REPLI = cadre(`
    aiRosterRoomPicks = () => null;
    const salaires = [2000, 4000, 4000, 4000, 4000, 4000, 4000, 1000, 1000];
    const prets = salaires.map((v, i) => { const home = i % 2 ? l1 : l2, p = hors(home)[Math.floor(i / 2)]; preter(p, home, h1, v); return p; });
    for (const c of [l1, l2]) caps.set(c.id, aiRosterPayroll(c));
    limites.set(h1.id, aiRosterPayroll(h1) - 28000 + 2000);
    S.season++; nativeClubDirections._internal.returnLoans();
    return { ruptures: prets.filter(libre).length, prolonges: prets.filter(p => ou(p)[0] === h1.id).length };`);

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
const r = {};
try {
  creer(jeu);
  const lancer = code => JSON.parse(jeu.bridge.vm.run(`(() => { delete globalThis.nativeReglesMarcheJournal; return JSON.stringify(${code}); })()`));
  r.vivier = lancer(VIVIER);
  r.echeances = lancer(ECHEANCES);
  r.relegation = lancer(RELEGATION);
  r.achat = lancer(ACHAT);
  r.repli = lancer(REPLI);
  if (process.env.RL27_AFFICHER) console.log(JSON.stringify(r, null, 1));
} finally {
  jeu.fermer();
}

test('Vivier : le prêté libéré faute de place reste au mercato, disponible depuis la nouvelle saison', () => {
  assert.deepEqual({ clubs: r.vivier.clubs, libre: r.vivier.libre, depuis: r.vivier.disponibleDepuis },
    { clubs: [], libre: true, depuis: r.vivier.saison });
});

test('Échéances : chaque joueur en fin de contrat est traité, même choisi pour faire de la place', () => {
  assert.deepEqual(r.echeances.echus, []);
});

test('Relégation : plafond de la nouvelle saison, le prêté rentre chez son club', () => {
  assert.deepEqual({ clubs: r.relegation.clubs, libre: r.relegation.libre }, { clubs: [r.relegation.ids.l1], libre: false });
});

test('Achats de la bascule : le prêté qui rentre n’est pas libéré par l’ajustement de masse', () => {
  assert.deepEqual({ clubs: r.achat.clubs, libre: r.achat.libre }, { clubs: [r.achat.ids.l1], libre: false });
});

test('Plus de 8 prêts liés : pas plus de ruptures que main (7, les deux prêts à 1 000 € prolongés)', () => {
  assert.deepEqual(r.repli, { ruptures: 7, prolonges: 2 });
});
