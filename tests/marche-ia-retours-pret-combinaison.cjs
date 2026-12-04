'use strict';
// Retours de prêt à la bascule (règles vMarche 2) : aucun contrat rompu ni joueur libéré tant qu'une combinaison de
// retours et de prolongations de prêt respecte tous les plafonds ; les renouvellements des clubs IA se décident sur
// l'effectif que la bascule produira réellement (projection = exécution).
// Scénario de la relecture Codex (R-marche-prets) : deux prêteurs au plafond de 205 769 €/sem., masses hors prêts
// 205 760 € et 200 760 € ; prêts à 12 000 € (prêteur 1) et 4 000 € (prêteur 2) chez un même hôte (marge 14 000 €) ;
// le prêteur 2 a aussi un retour à 16 000 € dont l'hôte n'a que 8 000 € de marge.
// Seule issue sans rupture évitable : le joueur à 4 000 € rentre, le prêt à 12 000 € est prolongé, le contrat à
// 16 000 € est rompu (ni retour ni prolongation possibles). Les lignes de journal de main (vMarche 0 ou 1) gardent
// l'issue de main : examen prêt par prêt.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// marge : marge de l'hôte 1 hors prêts ; local : salaire d'un joueur de l'hôte 1 en fin de contrat (null : aucun) ;
// bascule : renouvellements (aiRosterContracts) puis semaine 0 de la saison suivante.
const scenario = ({ marge, local, bascule }) => `(() => {
  const avant = JSON.stringify(S);
  const fonctions = { cap: aiRosterLeagueCap, limite: aiRosterWageLimit, place: aiRosterRoomPicks };
  try {
    const [l1, l2, h1, h2] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .sort((x, y) => x - y).slice(0, 4).map(id => S.clubs[id]);
    for (const c of S.clubs) for (const p of c.players) { p.contractEnd = S.season + 2; p.age = Math.min(p.age, 29); }
    // Aucun départ pour faire de la place : seul le sort des prêts compte.
    aiRosterRoomPicks = () => null;
    const caps = new Map([[l1.id, 205769], [l2.id, 205769]]), limites = new Map();
    aiRosterLeagueCap = c => caps.get(c.id) ?? Infinity;
    aiRosterWageLimit = c => limites.get(c.id) ?? 1e9;
    const hors = c => c.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s))).sort((x, y) => x.id.localeCompare(y.id));
    const preter = (p, home, host, salaire) => {
      Object.assign(p, { salary: salaire, age: 21 });
      home.players = home.players.filter(q => q !== p);
      host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    const masse = (c, total) => c.players.forEach((p, i, tous) => {
      p.salary = Math.floor(total / tous.length) + Number(i < total % tous.length);
    });
    const a = hors(l1)[0], b = hors(l2)[0], c = hors(l2)[1];
    S.clubDirections.loans = S.clubDirections.loans.filter(l => ![l1, l2, h1, h2].some(x => x.id === l.from || x.id === l.to));
    // Ordre du registre : 12 000 €, 4 000 €, 16 000 € (main examine les prêts un par un dans cet ordre).
    preter(a, l1, h1, 12000); preter(b, l2, h1, 4000); preter(c, l2, h2, 16000);
    masse(l1, 205760); masse(l2, 200760);
    let x = null;
    if (${local} != null) {
      x = h1.players.filter(p => p !== a && p !== b).sort((p, q) => aiRosterPriority(h1, q) - aiRosterPriority(h1, p) || p.id.localeCompare(q.id))[0];
      Object.assign(x, { salary: ${local}, age: 24, contractEnd: S.season });
      h1.cash = 5000000;
    }
    const hors1 = aiRosterPayroll(h1) - 16000, hors2 = aiRosterPayroll(h2) - 16000;
    limites.set(h1.id, hors1 + ${marge}); limites.set(h2.id, hors2 + 8000);
    if (${bascule}) aiRosterContracts();
    S.season++;
    nativeClubDirections._internal.returnLoans();
    const ou = p => S.clubs.filter(k => k.players.some(q => q.id === p.id)).map(k => k.id);
    const libres = new Set(S.economy.freeAgents.map(p => p.id));
    const etat = p => ({ clubs: ou(p), libre: libres.has(p.id),
      prolonge: S.clubDirections.loans.some(l => l.playerId === p.id && l.until === S.season) });
    const plans = typeof aiRosterLoanPlans === 'undefined' ? null : aiRosterLoanPlans;
    return {
      pret12000: etat(a), pret4000: etat(b), pret16000: etat(c),
      local: x ? { clubs: ou(x), salaire: x.salary, libre: libres.has(x.id) } : null,
      sousPlafonds: aiRosterPayroll(l1) <= 205769 && aiRosterPayroll(l2) <= 205769 && aiRosterPayroll(h1) <= limites.get(h1.id),
      projection: plans && plans.projection, execution: plans && plans.execution,
      ids: { l1: l1.id, l2: l2.id, h1: h1.id, h2: h2.id }
    };
  } finally {
    S = JSON.parse(avant);
    aiRosterLeagueCap = fonctions.cap; aiRosterWageLimit = fonctions.limite; aiRosterRoomPicks = fonctions.place;
    if (typeof aiRosterLoanPlans !== 'undefined') aiRosterLoanPlans = null;
  }
})()`;


// Plans tirés au hasard (graine fixe) : le plan respecte chaque plafond et chaque limite, et ne rompt pas plus de
// contrats que la meilleure des 3^k combinaisons (retour, prolongation, rupture) énumérées ici sans élagage.
const HASARD = `(() => {
  const avant = JSON.stringify(S);
  const fonctions = { cap: aiRosterLeagueCap, limite: aiRosterWageLimit, place: aiRosterRoomPicks };
  try {
    const clubs = S.worldMode.leagues.accession.members.filter(id => id !== S.club).sort((x, y) => x - y).slice(0, 6).map(id => S.clubs[id]);
    aiRosterRoomPicks = () => null;
    let graine = 12345;
    const alea = n => { graine = (graine * 1103515245 + 12345) % 2147483648; return graine % n; };
    const caps = new Map(), limites = new Map();
    aiRosterLeagueCap = c => caps.get(c.id) ?? Infinity;
    aiRosterWageLimit = c => limites.get(c.id) ?? 1e9;
    const echecs = [];
    let ruptures = 0, prolonges = 0;
    const base = JSON.stringify(S.clubs.map(c => c.players)), prets = S.clubDirections.loans.slice();
    for (let essai = 0; essai < 300; essai++) {
      clubs.forEach((c, i) => { c.players = JSON.parse(base)[c.id]; });
      S.clubDirections.loans = prets.filter(l => !clubs.some(c => c.id === l.from || c.id === l.to));
      const k = 1 + alea(6), choisis = [];
      for (let j = 0; j < k; j++) {
        const home = clubs[alea(6)], host = clubs[alea(6)];
        if (home === host) continue;
        const p = home.players.find(q => !choisis.includes(q.id));
        choisis.push(p.id); p.salary = 1000 * (1 + alea(20));
        home.players = home.players.filter(q => q !== p); host.players.push(p);
        S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
      }
      for (const c of clubs) {
        const hors = aiRosterPayroll(c) - c.players.filter(p => choisis.includes(p.id)).reduce((n, p) => n + p.salary, 0);
        caps.set(c.id, hors + 1000 * alea(30)); limites.set(c.id, hors + 1000 * alea(30));
      }
      const plan = nativeClubDirections.planLoanReturns(S.season), items = plan.items;
      const verifier = kinds => {
        const tot = new Map(clubs.map(c => [c.id, aiRosterPayroll(c) - c.players.filter(p => items.some(x => x.p === p)).reduce((n, p) => n + p.salary, 0)]));
        const ret = new Set(), ext = new Set();
        items.forEach((x, i) => { if (kinds[i] === 'return') { tot.set(x.home.id, tot.get(x.home.id) + x.p.salary); ret.add(x.home.id); }
          if (kinds[i] === 'extend') { tot.set(x.host.id, tot.get(x.host.id) + x.p.salary); ext.add(x.host.id); } });
        return clubs.every(c => (!ret.has(c.id) || tot.get(c.id) <= caps.get(c.id)) && (!ext.has(c.id) || tot.get(c.id) <= limites.get(c.id)));
      };
      let min = Infinity;
      for (let m = 0; m < 3 ** items.length; m++) {
        const kinds = items.map((x, i) => ['return', 'extend', 'release'][Math.floor(m / 3 ** i) % 3]);
        if (verifier(kinds)) min = Math.min(min, kinds.filter(x => x === 'release').length);
      }
      const kinds = items.map(x => x.kind), n = kinds.filter(x => x === 'release').length;
      ruptures += n; prolonges += kinds.filter(x => x === 'extend').length;
      if (!verifier(kinds) || n !== min) echecs.push({ essai, kinds, min });
    }
    return { echecs, ruptures, prolonges };
  } finally {
    S = JSON.parse(avant);
    aiRosterLeagueCap = fonctions.cap; aiRosterWageLimit = fonctions.limite; aiRosterRoomPicks = fonctions.place;
  }
})()`;

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
const r = {};
try {
  creer(jeu);
  const lancer = (drapeau, options) => JSON.parse(jeu.bridge.vm.run(`(() => {
    ${drapeau == null ? 'delete globalThis.nativeReglesMarcheJournal;' : `globalThis.nativeReglesMarcheJournal = ${drapeau};`}
    try { return JSON.stringify(${scenario(options)}); } finally { delete globalThis.nativeReglesMarcheJournal; }
  })()`));
  const retours = { marge: 14000, local: null, bascule: false };
  const projection = { marge: 17500, local: 87500, bascule: true };
  r.retours = lancer(null, retours);
  r.retoursV1 = lancer(1, retours);
  r.retoursV0 = lancer(0, retours);
  r.projection = lancer(null, projection);
  r.hasard = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${HASARD})`));
  if (process.env.RL27_AFFICHER) console.log(JSON.stringify(r, null, 1));
} finally {
  jeu.fermer();
}

const sansRupture = x => ({
  pret12000: { clubs: [x.ids.h1], libre: false, prolonge: true },
  pret4000: { clubs: [x.ids.l2], libre: false, prolonge: false },
  pret16000: { clubs: [], libre: true, prolonge: false }
});
const pick = x => ({ pret12000: x.pret12000, pret4000: x.pret4000, pret16000: x.pret16000 });

test('Rupture évitable : le retour à 4 000 € libère la place du prêt à 12 000 €, prolongé', () => {
  assert.deepEqual(pick(r.retours), sansRupture(r.retours));
  assert.equal(r.retours.sousPlafonds, true);
});

test('Projection = exécution : renouvellement local décidé sur l’effectif réel de la bascule', () => {
  const x = r.projection;
  assert.deepEqual(pick(x), sansRupture(x));
  // 87 500 € + 4 % = 91 000 € : tient dans la marge de 17 500 € avec le seul prêt à 12 000 € gardé.
  assert.deepEqual(x.local, { clubs: [x.ids.h1], salaire: 91000, libre: false });
  assert.equal(x.sousPlafonds, true);
  assert.ok(x.projection && x.execution, 'plans de retour exposés');
  assert.deepEqual(x.execution, x.projection);
});

test('Lignes de journal de main (vMarche 0 et 1) : retours examinés prêt par prêt, comme main', () => {
  for (const x of [r.retoursV1, r.retoursV0]) {
    assert.deepEqual(pick(x), {
      pret12000: { clubs: [], libre: true, prolonge: false },
      pret4000: { clubs: [x.ids.l2], libre: false, prolonge: false },
      pret16000: { clubs: [], libre: true, prolonge: false }
    });
  }
});

test('300 plans tirés au hasard : plafonds tenus, ruptures au minimum des combinaisons', () => {
  assert.deepEqual(r.hasard.echecs, []);
  assert.ok(r.hasard.ruptures > 0 && r.hasard.prolonges > 0, 'les tirages couvrent ruptures et prolongations');
});
