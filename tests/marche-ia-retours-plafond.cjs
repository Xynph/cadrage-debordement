'use strict';
// Retours de prêt au plafond (règles actuelles) : un joueur sous contrat n'est libéré que si aucune
// prolongation de prêt ne permet au prêteur de tenir son plafond. Cas de la relecture : prêteur à
// 200 760 €/sem. sous 205 769 €, retours à 4 000 € et 12 000 €, le premier hôte récupère lui-même
// un joueur et ne peut pas garder le prêt à 4 000 €. Avec le drapeau 0 (règles de main), même
// résultat que main 55384296c : le joueur à 4 000 € rentre, le prêt à 12 000 € est prolongé.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const SCENARIO = `(() => {
  const avant = JSON.stringify(S);
  const fonctions = { cap: aiRosterLeagueCap, limite: aiRosterWageLimit, plancher: aiRosterFloorWage };
  try {
    const [preteur, hote1, hote2, emprunteur] = S.worldMode.leagues.accession.members.filter(id => id !== S.club)
      .sort((x, y) => x - y).slice(0, 4).map(id => S.clubs[id]);
    for (const c of S.clubs) for (const p of c.players) p.contractEnd = S.season + 2;
    // Aucun joueur du prêteur n'est libérable pour faire de la place : seul le sort des prêts compte.
    aiRosterFloorWage = () => 1e9;
    const caps = new Map(), limites = new Map();
    aiRosterLeagueCap = c => caps.get(c.id) ?? 1e9;
    aiRosterWageLimit = c => limites.get(c.id) ?? 1e9;
    const pris = new Set();
    const choisir = club => club.players.filter(p => !pris.has(p.id) && ![0, 1, 2].some(s => naturalSlot(p, s)))
      .sort((x, y) => x.id.localeCompare(y.id))[0];
    const [p1, p2] = [choisir(preteur), preteur.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s)))
      .sort((x, y) => x.id.localeCompare(y.id))[1]];
    // Le prêt à 4 000 € porte l'identifiant le plus grand : la PR l'examinait en premier.
    const [grand, petit] = p1.id.localeCompare(p2.id) > 0 ? [p1, p2] : [p2, p1];
    pris.add(grand.id); pris.add(petit.id);
    const retourHote1 = choisir(hote1); pris.add(retourHote1.id);
    const preter = (p, home, host, salaire) => {
      Object.assign(p, { salary: salaire, age: 21 });
      home.players = home.players.filter(q => q !== p);
      host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    preter(grand, preteur, hote1, 4000);
    preter(petit, preteur, hote2, 12000);
    preter(retourHote1, hote1, emprunteur, 6000);
    preteur.players.forEach((p, i, tous) => {
      p.salary = Math.floor(200760 / tous.length) + Number(i < 200760 % tous.length);
    });
    caps.set(preteur.id, 205769);
    // L'hôte 1, une fois son propre joueur rentré, dépasse sa limite s'il garde le prêt à 4 000 €.
    limites.set(hote1.id, aiRosterPayroll(hote1) - 4000 + 6000 + 3999);
    S.season++;
    nativeClubDirections._internal.returnLoans();
    const ou = p => S.clubs.filter(c => c.players.some(q => q.id === p.id)).map(c => c.id);
    const libres = new Set(S.economy.freeAgents.map(p => p.id));
    return {
      pret4000: { clubs: ou(grand), libre: libres.has(grand.id) },
      pret12000: { clubs: ou(petit), libre: libres.has(petit.id),
        prolonge: S.clubDirections.loans.some(l => l.playerId === petit.id && l.until === S.season) },
      retourHote1: { clubs: ou(retourHote1), libre: libres.has(retourHote1.id) },
      massePreteur: aiRosterPayroll(preteur),
      sousPlafond: aiRosterPayroll(preteur) <= 205769,
      ids: { preteur: preteur.id, hote1: hote1.id, hote2: hote2.id }
    };
  } finally {
    S = JSON.parse(avant);
    aiRosterLeagueCap = fonctions.cap; aiRosterWageLimit = fonctions.limite; aiRosterFloorWage = fonctions.plancher;
  }
})()`;

const jeu = ouvrir({ seed: 4242, testVm: true, hebdomadaire: true, rapide: true });
let actuelles, main;
try {
  creer(jeu);
  const lancer = drapeau => JSON.parse(jeu.bridge.vm.run(`(() => {
    ${drapeau === 0 ? 'globalThis.nativeReglesMarcheJournal = 0;' : 'delete globalThis.nativeReglesMarcheJournal;'}
    try { return JSON.stringify(${SCENARIO}); } finally { delete globalThis.nativeReglesMarcheJournal; }
  })()`));
  actuelles = lancer();
  main = lancer(0);
  if (process.env.RL27_AFFICHER) console.log(JSON.stringify({ actuelles, main }));
} finally {
  jeu.fermer();
}

const attendu = r => ({
  pret4000: { clubs: [r.ids.preteur], libre: false },
  pret12000: { clubs: [r.ids.hote2], libre: false, prolonge: true },
  retourHote1: { clubs: [r.ids.hote1], libre: false },
  massePreteur: 204760,
  sousPlafond: true,
  ids: r.ids
});

test('Règles actuelles : aucun joueur sous contrat libéré quand une prolongation suffit', () => {
  assert.deepEqual(actuelles, attendu(actuelles));
});

test('Drapeau 0 : règles de main, même issue (retour à 4 000 €, prêt à 12 000 € prolongé)', () => {
  assert.deepEqual(main, attendu(main));
});

module.exports = { SCENARIO };
