'use strict';
// Retours de prêt (règles vMarche 2), garde : le plan n'est appliqué que s'il fait au moins aussi bien que main sur le
// même état (moins de ruptures, puis plus de retours, puis pas plus de départs pour faire de la place), sinon les
// retours de main s'appliquent. Issue de main calculée sur une copie (mainLoanOutcome, returnLoansMain).
// Scénarios de la relecture Codex R-retours-pret-2 et 300 états tirés au hasard, départs pour faire de la place permis.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const cadre = corps => `(() => {
  const avant = JSON.stringify(S);
  const fonctions = { cap: aiRosterLeagueCap, limite: aiRosterWageLimit, place: aiRosterRoomPicks, priorite: aiRosterPriority };
  try {
    const [l1, l2, h1, h2, x1, x2] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .sort((x, y) => x - y).slice(0, 6).map(id => S.clubs[id]);
    const six = [l1, l2, h1, h2, x1, x2];
    for (const c of S.clubs) for (const p of c.players) { p.contractEnd = S.season + 2; p.age = Math.min(p.age, 29); }
    S.clubDirections.loans = S.clubDirections.loans.filter(l => !six.some(x => x.id === l.from || x.id === l.to));
    const caps = new Map(), limites = new Map();
    aiRosterLeagueCap = c => caps.has(c.id) ? (typeof caps.get(c.id) === 'function' ? caps.get(c.id)(c) : caps.get(c.id)) : Infinity;
    aiRosterWageLimit = c => limites.has(c.id) ? (typeof limites.get(c.id) === 'function' ? limites.get(c.id)(c) : limites.get(c.id)) : 1e9;
    // Dépassements finaux et départs pour faire de la place, par club (comparés à l'issue de main).
    const finaux = (avant, partis, clubs = six) => Object.fromEntries(clubs.map(c => [c.id, { cap: Math.max(0, aiRosterPayroll(c) - aiRosterLeagueCap(c)),
      limit: Math.max(0, aiRosterPayroll(c) - aiRosterWageLimit(c)), departs: [...avant.get(c.id)].filter(id => !partis.has(id) && !c.players.some(p => p.id === id)).length }]));
    // Référence : retours de main exécutés sur une copie (six clubs, prêts, vivier, rapports) (indépendante de la garde).
    const mainRef = () => {
      const reelS = S, ids = new Map(six.map(c => [c.id, new Set(c.players.map(p => p.id))]));
      const pretes = new Set(S.clubDirections.loans.filter(l => l.until < S.season).map(l => l.playerId));
      const clone = x => x && JSON.parse(JSON.stringify(x)), touches = new Set(six.map(c => c.id));
      S = { ...S, clubs: S.clubs.map(c => touches.has(c.id) ? clone(c) : c), economy: { ...S.economy, freeAgents: [] },
        clubDirections: clone(S.clubDirections), aiRoster: clone(S.aiRoster) };
      try { nativeClubDirections._internal.returnLoansMain(); return finaux(ids, pretes, six.map(c => S.clubs[c.id])); } finally { S = reelS; }
    };
    const pasPireClubs = (a, b) => Object.keys(b).every(id => !a[id] || a[id].cap <= b[id].cap && a[id].limit <= b[id].limit && a[id].departs <= b[id].departs);
    const hors = c => c.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s))).sort((x, y) => x.id.localeCompare(y.id));
    const preter = (p, home, host, salaire) => {
      Object.assign(p, { salary: salaire, age: 21 });
      home.players = home.players.filter(q => q !== p); host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    const masse = (joueurs, total) => joueurs.forEach((p, i, tous) => {
      p.salary = Math.floor(total / tous.length) + Number(i < total % tous.length);
    });
    // Issue réelle de la semaine 0 : prêtés libérés, prêtés rentrés, autres joueurs libérés pour faire de la place.
    const mesurer = faire => {
      const exp = S.clubDirections.loans.filter(l => l.until < S.season), ids = new Set(exp.map(l => l.playerId));
      const nLibres = S.economy.freeAgents.length;
      const chez = new Map(exp.map(l => [l.playerId, S.clubs[l.from].players.some(p => p.id === l.playerId)]));
      faire();
      const nouveaux = S.economy.freeAgents.slice(nLibres);
      return { ruptures: nouveaux.filter(p => ids.has(p.id)).length,
        retours: exp.filter(l => !chez.get(l.playerId) && S.clubs[l.from].players.some(p => p.id === l.playerId)).length,
        departs: nouveaux.filter(p => !ids.has(p.id)).length };
    };
    const pasPire = (a, b) => a.ruptures !== b.ruptures ? a.ruptures < b.ruptures : a.retours !== b.retours ? a.retours > b.retours : a.departs <= b.departs;
    ${corps}
  } finally {
    S = JSON.parse(avant);
    aiRosterLeagueCap = fonctions.cap; aiRosterWageLimit = fonctions.limite; aiRosterRoomPicks = fonctions.place;
    aiRosterPriority = fonctions.priorite;
  }
})()`;

// Semaine 0 sur l'état posé : issue de main (copie), puis issue réelle selon le drapeau du journal.
const semaine0 = `
    S.season++;
    // Copies jouées sans toucher à S (départs pour faire de la place compris).
    const j0 = JSON.stringify(S);
    const { clubs: _c, over: _o, ...main } = nativeClubDirections._internal.mainLoanOutcome();
    const mainClubs = mainRef();
    nativeClubDirections._internal.planLoanOutcome?.();
    const intact = JSON.stringify(S) === j0;
    const cash = six.map(c => c.cash);
    const avantIds = new Map(six.map(c => [c.id, new Set(c.players.map(p => p.id))]));
    const pretes = new Set(S.clubDirections.loans.filter(l => l.until < S.season).map(l => l.playerId));
    const reel = mesurer(() => nativeClubDirections._internal.returnLoans());
    const clubsFinaux = finaux(avantIds, pretes);
    return { main, reel, clubsPasPires: pasPireClubs(clubsFinaux, mainClubs), clubsFinaux, mainClubs, intact, cashStable: six.every((c, i) => c.cash === cash[i]), ...(typeof extra === 'function' ? extra() : {}) };`;

// 1. Crédit de formation : le retour du jeune relève le plafond du prêteur ; aucune prime payée à la semaine 0.
const CREDIT = cadre(`
    aiRosterRoomPicks = () => null;
    const a = hors(l1)[0];
    preter(a, l1, h1, 2300);
    masse(l1.players, 144000);
    caps.set(l1.id, c => 144230 + (c.players.some(p => p.id === a.id) ? 2212 : 0));
    limites.set(h1.id, aiRosterPayroll(h1) - 2300);
    ${semaine0}`);

// 2. Un retour, un remplaçant libérable, un renouvellement : la bascule (renouvellements de main) puis la semaine 0.
const REMPLACANT = cadre(`
    const [a, r, t] = hors(l1);
    preter(a, l1, h1, 10000);
    const autres = l1.players.filter(p => p !== r && p !== t);
    masse(autres, 204769 - 12000 - 8000); r.salary = 12000; Object.assign(t, { salary: 8000, contractEnd: S.season });
    caps.set(l1.id, 205769);
    limites.set(h1.id, aiRosterPayroll(h1) - 10000);
    aiRosterPriority = (c, p) => p.id === r.id ? -100 : 100;
    aiRosterContracts();
    ${semaine0}`);

// 3. Deux prêteurs saturés, deux prêts de 10 000 € chez un hôte qui n'en garde qu'un ; seul le premier prêteur peut
// faire de la place. Main rapatrie le premier et prolonge le second : aucune rupture.
const DEUX = cadre(`
    const a = hors(l1)[0], b = hors(l2)[0], r = hors(l1)[1];
    preter(a, l1, h1, 10000); preter(b, l2, h1, 10000);
    r.salary = 15000;
    caps.set(l1.id, aiRosterPayroll(l1)); caps.set(l2.id, aiRosterPayroll(l2));
    limites.set(h1.id, aiRosterPayroll(h1) - 10000);
    aiRosterPriority = (c, p) => p.id === r.id ? -100 : 100;
    const reelles = fonctions.place;
    aiRosterRoomPicks = (c, ...args) => c.id === l2.id || c.id === x1.id ? null : reelles(c, ...args);
    // Troisième prêt, indépendant et insoluble : son joueur était libre deux saisons plus tôt (vivier sur le repli de main).
    const v = hors(x1)[0];
    preter(v, x1, h2, 9000);
    caps.set(x1.id, aiRosterPayroll(x1)); limites.set(h2.id, aiRosterPayroll(h2) - 9000);
    v.population = { version: 1, origin: 'released', season: S.season - 2, clubId: null, availableSince: S.season - 2 };
    const extra = () => ({ vivier: { libre: S.economy.freeAgents.some(p => p.id === v.id), depuis: v.population.availableSince, saison: S.season } });
    ${semaine0}`);

// 4. Relecture R-retours-pret-3 : prêteur à 2 000 € de son plafond, formé au club à 8 500 € libérable (son départ retire
// 2 212 € de crédit de formation), prêts échus à 8 000 € (hôte sans marge) et 1 800 € (hôte qui peut prolonger).
// Main fait rentrer le premier en libérant le formé et prolonge le second : sous le plafond final.
const FORME = cadre(`
    const a = hors(l1)[0], b = hors(l1)[1], f = hors(l1)[2];
    preter(a, l1, h1, 8000); preter(b, l1, h2, 1800);
    masse(l1.players.filter(p => p !== f), 142442 - 8500); f.salary = 8500;
    caps.set(l1.id, c => 144442 - (c.players.some(p => p.id === f.id) ? 0 : 2212));
    limites.set(h1.id, aiRosterPayroll(h1) - 8000);
    aiRosterPriority = (c, p) => p.id === f.id ? -100 : 100;
    ${semaine0}`);

// 5. R-retours-pret-4 : masse 144 440 € (formé libérable à 8 100 € compris, crédit 2 212 €), prêts à 8 000 € (hôte sans
// marge) et 1 800 € (hôte qui prolonge). Main dépasse de 110 €, le plan de 1 910 € : main s'applique.
const DEPASSEMENT = cadre(`
    const a = hors(l1)[0], b = hors(l1)[1], f = hors(l1)[2];
    preter(a, l1, h1, 8000); preter(b, l1, h2, 1800);
    masse(l1.players.filter(p => p !== f), 144440 - 8100); f.salary = 8100;
    caps.set(l1.id, c => 146442 - (c.players.some(p => p.id === f.id) ? 0 : 2212));
    limites.set(h1.id, aiRosterPayroll(h1) - 8000);
    aiRosterPriority = (c, p) => p.id === f.id ? -100 : 100;
    ${semaine0}`);

// 6. Relecture Claude : deux formés libérés par le plan (crédit 2 × 2 212 €), main dépasse moins.
const DEUX_FORMES = cadre(`
    const a = hors(l1)[0], b = hors(l1)[1], f1 = hors(l1)[2], f2 = hors(l1)[3];
    preter(a, l1, h1, 8000); preter(b, l1, h2, 1800);
    masse(l1.players.filter(p => p !== f1 && p !== f2), 144442 - 2000 - 8300); f1.salary = 4000; f2.salary = 4300;
    caps.set(l1.id, c => 144442 - 2212 * [f1, f2].filter(f => !c.players.some(p => p.id === f.id)).length);
    limites.set(h1.id, aiRosterPayroll(h1) - 8000);
    aiRosterPriority = (c, p) => p.id === f1.id || p.id === f2.id ? -100 : 100;
    ${semaine0}`);

// 7. R-retours-pret-4, suivi : l'hôte perd le crédit du joueur formé chez lui (prêté à 1 200 €) qui rentre chez son
// prêteur ; garder l'autre prêt le mettrait 100 € au-dessus de sa limite finale. Main libère ce second joueur.
const HOTE = cadre(`
    aiRosterRoomPicks = () => null;
    const g = hors(l1)[0], k = hors(l2)[0];
    preter(g, l1, h1, 1200); preter(k, l2, h1, 5000);
    caps.set(l2.id, aiRosterPayroll(l2));
    const base = aiRosterPayroll(h1) - 6200;
    limites.set(h1.id, c => base + 5000 - 100 + (c.players.some(p => p.id === g.id) ? 2000 : 0));
    ${semaine0}`);

// 8. R-retours-pret-4, suivi : 3 000 € de marge, retours à 4 000 € (hôte sans marge) et 2 900 € (hôte qui prolonge),
// libérables à 2 800 € et 2 200 €. Main fait un retour et un départ ; le plan en ferait deux et deux : main s'applique.
const DEPARTS = cadre(`
    const a = hors(l1)[0], b = hors(l1)[1], r1 = hors(l1)[2], r2 = hors(l1)[3];
    preter(a, l1, h1, 4000); preter(b, l1, h2, 2900);
    r1.salary = 2800; r2.salary = 2200;
    caps.set(l1.id, aiRosterPayroll(l1) + 3000);
    limites.set(h1.id, aiRosterPayroll(h1) - 4000);
    aiRosterPriority = (c, p) => p.id === r1.id ? -100 : p.id === r2.id ? -90 : 100;
    ${semaine0}`);

// 300 états tirés au hasard (graine fixe), départs pour faire de la place permis : l'issue réelle n'est jamais pire que
// main, et la copie de main donne la même issue que les retours de main exécutés (drapeau 1) sur le même état.
const HASARD = drapeau => cadre(`
    let graine = 2024;
    const alea = n => { graine = (Math.imul(graine, 1103515245) + 12345) >>> 0; return (graine >>> 8) % n; };
    const couverture = { salaires: new Set(), preteurs: new Set(), hotes: new Set(), groupes: new Set() };
    const base = JSON.stringify(six.map(c => c.players)), prets = S.clubDirections.loans.slice(), issues = [];
    let pires = 0, ecarts = 0, plans = 0;
    for (let essai = 0; essai < 300; essai++) {
      six.forEach((c, i) => { c.players = JSON.parse(base)[i]; });
      S.clubDirections.loans = prets.slice();
      const k = 1 + alea(5), choisis = [];
      for (let j = 0; j < k; j++) {
        const home = six[alea(6)], host = six[alea(6)];
        if (home === host) continue;
        const p = hors(home).find(q => !choisis.includes(q.id));
        choisis.push(p.id);
        const salaire = 1000 * (2 + alea(15));
        preter(p, home, host, salaire);
        couverture.salaires.add(salaire); couverture.preteurs.add(home.id); couverture.hotes.add(host.id);
      }
      // Taille du plus grand groupe de prêts liés par un club.
      const liens = S.clubDirections.loans.filter(l => choisis.includes(l.playerId));
      const groupe = c => liens.filter(l => l.from === c.id || l.to === c.id).length;
      couverture.groupes.add(Math.max(0, ...six.map(groupe)));
      for (const c of six) {
        const horsPrets = aiRosterPayroll(c) - c.players.filter(p => choisis.includes(p.id)).reduce((n, p) => n + p.salary, 0);
        const forme = hors(c).find(p => !choisis.includes(p.id)), credit = 500 * alea(6), plafond = horsPrets + 1000 * alea(25) - 1000 * alea(10);
        caps.set(c.id, cc => plafond - (cc.players.some(p => p.id === forme.id) ? 0 : credit)); limites.set(c.id, horsPrets + 1000 * alea(25));
      }
      for (const c of six) if (alea(2)) hors(c).filter(p => !choisis.includes(p.id))[0].salary = 1000 * (4 + alea(20));
      S.season++;
      const { clubs: _c, over: _o, ...main } = nativeClubDirections._internal.mainLoanOutcome();
      const mainClubs = mainRef();
      const avantIds = new Map(six.map(c => [c.id, new Set(c.players.map(p => p.id))]));
      const pretes = new Set(S.clubDirections.loans.filter(l => l.until < S.season).map(l => l.playerId));
      ${drapeau == null ? 'delete globalThis.nativeReglesMarcheJournal;' : `globalThis.nativeReglesMarcheJournal = ${drapeau};`}
      try {
        const plan = nativeClubDirections.planLoanReturns(S.season - 1);
        if (nativeClubDirections._internal.planOutcome(plan).ruptures < main.ruptures) plans++;
        const reel = mesurer(() => nativeClubDirections._internal.returnLoans());
        if (!pasPire(reel, main) || !pasPireClubs(finaux(avantIds, pretes), mainClubs)) pires++;
        if (JSON.stringify(reel) !== JSON.stringify(main)) ecarts++;
      } finally { delete globalThis.nativeReglesMarcheJournal; }
      S.season--;
    }
    return { pires, ecarts, plans, couverture: { salaires: couverture.salaires.size, preteurs: couverture.preteurs.size,
      hotes: couverture.hotes.size, groupes: [...couverture.groupes].sort((a, b) => a - b) } };`);

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
const r = {};
try {
  creer(jeu);
  const lancer = (code, drapeau) => JSON.parse(jeu.bridge.vm.run(`(() => {
    ${drapeau == null ? 'delete globalThis.nativeReglesMarcheJournal;' : `globalThis.nativeReglesMarcheJournal = ${drapeau};`}
    try { return JSON.stringify(${code}); } finally { delete globalThis.nativeReglesMarcheJournal; }
  })()`));
  for (const [nom, code] of Object.entries({ credit: CREDIT, remplacant: REMPLACANT, deux: DEUX, forme: FORME,
    depassement: DEPASSEMENT, deuxFormes: DEUX_FORMES, hote: HOTE, departs: DEPARTS })) {
    r[nom] = lancer(code);
    r[nom + 'Main'] = lancer(code, 1);
  }
  r.hasard = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${HASARD(null)})`));
  r.hasardMain = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${HASARD(1)})`));
  if (process.env.RL27_AFFICHER) console.log(JSON.stringify(r, null, 1));
} finally {
  jeu.fermer();
}

const pasPire = (a, b) => a.ruptures !== b.ruptures ? a.ruptures < b.ruptures : a.retours !== b.retours ? a.retours > b.retours : a.departs <= b.departs;

for (const [nom, titre] of [['credit', 'Crédit de formation au retour'], ['remplacant', 'Retour et remplaçant libérable'],
  ['deux', 'Deux prêts liés, un seul prêteur peut faire de la place'], ['forme', 'Formé libérable et crédit de formation'],
  ['depassement', 'Dépassement aggravé (R-retours-pret-4)'], ['deuxFormes', 'Deux formés libérés'],
  ['hote', 'Hôte qui perd son crédit'], ['departs', 'Départs pour faire de la place']]) {
  test(titre + ' : jamais pire que main, aucune prime à la semaine 0', () => {
    const x = r[nom];
    assert.ok(pasPire(x.reel, x.main), JSON.stringify(x));
    assert.equal(x.cashStable, true);
    assert.equal(x.intact, true, 'copies sans effet sur S');
    assert.equal(x.clubsPasPires, true, 'par club : dépassements du plafond et de la limite finaux, départs, au plus ceux de main');
    // Copie fidèle : les retours de main exécutés (drapeau 1) donnent l'issue calculée sur la copie.
    assert.deepEqual(r[nom + 'Main'].reel, r[nom + 'Main'].main);
  });
}

test('Deux prêts liés : aucune rupture évitable, comme main ; le prêté libéré au repli reste au vivier', () => {
  assert.deepEqual(r.deux.reel, { ruptures: 1, retours: 1, departs: 1 });
  assert.deepEqual({ libre: r.deux.vivier.libre, depuis: r.deux.vivier.depuis }, { libre: true, depuis: r.deux.vivier.saison });
});

test('Formé libérable : main prolonge le second prêt, aucun plafond dépassé', () => {
  assert.ok(Object.values(r.forme.clubsFinaux).every(c => c.cap === 0), JSON.stringify(r.forme.clubsFinaux));
  assert.deepEqual(r.forme.reel, r.forme.main);
});

test('300 états tirés au hasard : jamais pire que main ; copie de main fidèle', () => {
  assert.equal(r.hasard.pires, 0);
  assert.ok(r.hasard.plans > 0, 'le plan fait mieux que main dans une partie des tirages');
  assert.equal(r.hasardMain.ecarts, 0);
  const c = r.hasard.couverture;
  assert.ok(c.salaires >= 12 && c.preteurs === 6 && c.hotes === 6, JSON.stringify(c));
  assert.ok(c.groupes.includes(1) && c.groupes.some(n => n >= 3), JSON.stringify(c));
});
