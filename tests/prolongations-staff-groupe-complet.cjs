'use strict';
// Contrats délégués : un groupe complet d'abord (décision de Léo, 27/12/2026, docs/bilan-trois-saisons-20261227.md, point 1, B ;
// native/engine/prolongations-staff.cjs planifierGroupe, marque de journal groupeComplet).
//   1. Plan pur, sur un deuxième été de gros club : une ou deux vedettes trop chères partent, une quarantaine de joueurs restent
//      au club, dans la limite et sous le plafond, sans lâcher un cadre pour des recrues hypothétiques ; groupe déjà complet ou budget large : les mêmes choix qu'avant.
//   2. Carrière Monde (Toulouse) : plus de joueurs gardés que sous l'ancienne règle, masse sous la limite, sauvegarde valide, le
//      manager peut encore garder la vedette ; ligne de journal sans la marque : décisions d'origine.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const P = require('../native/engine/prolongations-staff.cjs');
const M = require('./helpers/carriere-monde.cjs');

const K = 1000 / 52; // salaires donnés en milliers d'euros par an
// [note vue, potentiel vu, âge, demande] : échéances d'un gros club à son deuxième été.
const ETE = [[97, 91, 32, 858], [93, 93, 31, 624], [92, 97, 25, 686], [90, 87, 25, 270], [89, 95, 28, 660], [87, 90, 26, 348], [86, 85, 32, 385],
  [86, 90, 28, 510], [86, 88, 34, 229], [83, 89, 26, 369], [85, 87, 33, 380], [82, 82, 30, 536], [81, 87, 24, 265], [80, 85, 24, 437], [79, 75, 24, 156],
  [78, 84, 25, 156], [75, 89, 21, 172], [77, 74, 19, 26], [74, 74, 20, 36], [73, 77, 28, 128], [73, 76, 25, 109], [66, 82, 22, 31], [62, 76, 20, 21]]
  .map(([estime, potentiel, age, k], i) => ({ id: 'j' + String(i).padStart(2, '0'), estime, potentiel, age, demande: Math.round(k * K), prime: 1000, profondeur: 3 }));
const contexte = (extra = {}) => ({ base: 86, engage: 5560 * K, limite: 10750 * K, plafond: 11200 * K, tresorerie: 1e7, restants: 20, cible: 58, consigne: 'equilibre', place: 60 * K, ...extra });
const joueur = (id, estime, demande) => ({ id, estime, potentiel: estime, age: 28, demande, prime: 0, profondeur: 3 });
const gardes = (plan, liste = ETE) => plan.filter(x => x.decision === 'prolonge').map(x => liste.find(c => c.id === x.id));
const somme = liste => liste.reduce((t, c) => t + c.demande, 0);

test('Plan pur : une ou deux vedettes partent, le groupe reste complet et payable', () => {
  const x = contexte(), ancien = gardes(P.planifier(ETE, { ...x, place: undefined })), plan = P.planifier(ETE, x), nouveau = gardes(plan);
  console.log(`avant ${20 + ancien.length} joueurs, après ${20 + nouveau.length}`);
  assert.ok(20 + ancien.length <= 33, 'sans la règle, le groupe fond');
  assert.ok(20 + nouveau.length >= 38, 'groupe gardé');
  assert.ok(x.engage + somme(nouveau) <= x.limite, 'dans la limite du club');
  const vedette = x.limite / P.GROUPE.cible * P.GROUPE.salaireVedette, parties = plan.filter(d => d.raison === 'groupe' && ETE.find(c => c.id === d.id).demande >= vedette);
  assert.ok(parties.length >= 1 && parties.length <= P.GROUPE.vedettes && nouveau.some(c => c.demande >= vedette), 'une ou deux vedettes partent, pas plus');
  assert.ok(nouveau.filter(c => c.estime >= 80).length >= ancien.filter(c => c.estime >= 80).length, 'autant de cadres qu’avant');
  assert.ok(nouveau.every(c => P.valeur(c, 'equilibre') >= 86 - P.GROUPE.ecart || c.age <= P.GROUPE.ageJeune && c.demande <= x.place), 'pour faire nombre : assez proche du niveau, ou jeune et bon marché');
  assert.deepEqual(P.planifier([...ETE].reverse(), x), plan, 'ordre des candidats sans effet');
  assert.equal(plan.length, ETE.length); assert.equal(new Set(plan.map(d => d.id)).size, ETE.length, 'chaque joueur tranché une fois');
  assert.ok(plan.every(d => P.RAISONS[d.raison]), 'chaque décision a sa raison');
});

test('Plan pur : rien ne change si le groupe est complet ou si l’argent suffit ; bornes et consigne respectées', () => {
  for (const extra of [{ restants: 40 }, { limite: 30000 * K, plafond: 30000 * K, restants: 40 }]) {
    const x = contexte(extra); assert.deepEqual(P.planifier(ETE, x), P.planifier(ETE, { ...x, place: undefined }));
  }
  const sansPlafond = contexte({ limite: Infinity, plafond: Infinity });
  assert.ok(P.planifier(ETE, sansPlafond).every(d => d.raison !== 'groupe'), 'sans limite, personne n’est sacrifié');
  const econome = contexte({ consigne: 'econome' });
  assert.ok(econome.engage + somme(gardes(P.planifier(ETE, econome))) <= econome.limite * P.CONSIGNES.econome.part);
  const serre = contexte({ plafond: 9000 * K });
  assert.ok(serre.engage + somme(gardes(P.planifier(ETE, serre))) <= serre.plafond, 'jamais au-dessus du plafond de la ligue');
  // Petit club, un seul cadre à trancher : il ne part pas pour garder l'argent de recrues qui n'existent pas.
  const seul = [{ ...ETE[0], demande: 3500 }], petit = contexte({ engage: 45000, limite: 50000, plafond: 50000, restants: 30, place: 1000 });
  assert.equal(gardes(P.planifier(seul, petit), seul).length, 1);
  // Un 90 ne part pas pour garder un 87 : même nombre de joueurs, aucun gain.
  const duel = [joueur('a', 90, 5000), joueur('b', 87, 1000)], court = contexte({ engage: 0, limite: 5000, plafond: 5000, restants: 29, place: 1000 });
  assert.deepEqual(gardes(P.planifier(duel, court), duel).map(c => c.id), ['a']);
  // Primes impayables : la vedette n'est pas lâchée pour des joueurs que la caisse ne permet pas de signer.
  const primes = [{ ...joueur('a', 95, 9000), prime: 100 }, ...[1, 2, 3, 4, 5].map(i => ({ ...joueur('c' + i, 75, 1000), prime: 5000 }))];
  assert.deepEqual(gardes(P.planifier(primes, contexte({ engage: 0, limite: 10000, plafond: 10000, tresorerie: 200, place: 1000 })), primes).map(c => c.id), ['a']);
  // Contrats en cours déjà au-dessus de la limite, caisse vide, liste vide : aucun plantage, personne prolongé.
  assert.equal(gardes(P.planifier(ETE, contexte({ engage: 12000 * K }))).length, 0);
  assert.equal(gardes(P.planifier(ETE, contexte({ tresorerie: 0 }))).length, 0);
  assert.deepEqual(P.planifier([], contexte()), []);
});

test('Plan pur : mille effectifs tirés au hasard, jamais moins de joueurs qu’avant ni de dépassement', () => {
  let g = 7; const r = () => (g = g * 48271 % 2147483647) / 2147483647;
  for (let t = 0; t < 1000; t++) {
    const base = 60 + r() * 30, liste = Array.from({ length: Math.floor(r() * 32) }, (_, i) => { const e = base - 30 + r() * 42; return { id: 'h' + i, estime: e, potentiel: e + r() * 12 - 3, age: 18 + Math.floor(r() * 18), demande: Math.round(300 + Math.exp(r() * 4.5) * 180), prime: Math.round(r() * 30000), profondeur: Math.floor(r() * 7) }; });
    const x = { base, engage: r() * 200000, limite: r() * 210000, plafond: r() < 0.2 ? Infinity : r() * 220000, tresorerie: r() < 0.2 ? r() * 50000 : 1e7, restants: Math.floor(r() * 45), cible: 40 + Math.floor(r() * 18), consigne: Object.keys(P.CONSIGNES)[t % 3], place: 300 + r() * 3000 };
    const plan = P.planifier(liste, x), pris = gardes(plan, liste), part = P.CONSIGNES[x.consigne].part, vedette = x.limite * part / P.GROUPE.cible * P.GROUPE.salaireVedette;
    assert.equal(new Set(plan.map(d => d.id)).size, liste.length);
    assert.ok(!pris.length || x.engage + somme(pris) <= Math.min(x.limite * part, x.plafond) + 1e-6, 'tirage ' + t + ' : masse');
    assert.ok(pris.reduce((n, c) => n + c.prime, 0) <= x.tresorerie, 'tirage ' + t + ' : caisse');
    assert.ok(pris.length >= gardes(P.planifier(liste, { ...x, place: undefined }), liste).length, 'tirage ' + t + ' : moins de joueurs qu’avant');
    assert.ok(plan.filter(d => d.raison === 'groupe' && liste.find(c => c.id === d.id).demande >= vedette).length <= P.GROUPE.vedettes, 'tirage ' + t + ' : vedettes');
  }
});

test('Carrière Monde : groupe gardé, vedette encore négociable, ancien journal à l’identique', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  const r = x => jeu.bridge.vm.run(x), lire = x => JSON.parse(r('JSON.stringify(' + x + ')'));
  try {
    M.creer(jeu, 0);
    // Le deuxième été d'un gros club : 48 joueurs, une vingtaine encore sous contrat, les autres en fin de contrat.
    r(`(()=>{const c=club();c.cash=9e6;c.players=c.players.slice().sort((a,b)=>roleNote(b)-roleNote(a)).slice(0,48);
      c.players.forEach((p,i)=>{p.contractEnd=S.season+(i%12<5?2:0);if(p.dev)p.dev.retireAge=Math.max(p.dev.retireAge,p.age+4);});})()`);
    const essai = ancien => lire(`(()=>{const t=JSON.stringify(S);globalThis.nativeAncienGroupeComplet=${ancien};
      const n=nativeProlongations,appels=[];
      try{dsContratsTrancher(false);
        const s=club().players.filter(p=>p.contractEnd>S.season),l=dsContratsLimites();
        try{validateCareer(JSON.parse(JSON.stringify(S)));}catch(e){appels.push(e.message);}
        const v=S.manager.contractDesk.decisions.find(d=>d.raison==='groupe');
        return {n:s.length,masse:s.reduce((t,p)=>t+dsContratsSalaireSuivant(p),0),limite:l.limite,erreurs:appels,decisions:S.manager.contractDesk.decisions.map(d=>[d.id,d.d,d.raison]),vedette:v?.id??null,refus:v?dsContratsRefus('forcer',v.id):null};
      }finally{delete globalThis.nativeAncienGroupeComplet;S=JSON.parse(t);}})()`);
    const avant = essai(true), apres = essai(false);
    console.log(`Toulouse : ${avant.n} joueurs avant, ${apres.n} après ; masse ${Math.round(apres.masse)} / limite ${Math.round(apres.limite)}`);
    assert.ok(apres.n > avant.n, 'plus de joueurs gardés');
    assert.ok(apres.masse <= apres.limite + 1, 'sous la masse que le club s’autorise');
    assert.deepEqual(apres.erreurs, [], 'sauvegarde valide');
    assert.ok(avant.decisions.every(d => d[2] !== 'groupe'), 'ancien journal : jamais la nouvelle raison');
    assert.ok(apres.vedette, 'une vedette laissée partir pour le groupe');
    assert.ok(apres.refus === '' || /plafond|Trésorerie/u.test(apres.refus), 'le manager peut encore la garder, plafond et caisse permis');
    assert.deepEqual(essai(true).decisions, avant.decisions, 'rejeu identique');
  } finally { jeu.fermer(); }
});
