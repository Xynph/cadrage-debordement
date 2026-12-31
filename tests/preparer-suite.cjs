'use strict';
// « Préparer la suite » (Tactique › Préparation, décision de Léo du 31/12/2026), vraie carrière Monde :
//  1. manager_plan_sheet : l'équipe préparée entière en une commande (poser, retirer, échanger, copier, vider), contrôles de
//     poste, jamais de changement dans la vraie carrière ;
//  2. blessé, suspendu, retenu en sélection et prêté : dits pour chaque rencontre ;
//  3. manager_plan_apply : la vraie feuille reçoit l'équipe préparée ; un joueur devenu impossible laisse sa place vide avec
//     sa raison ; une feuille déjà faite demande une confirmation ; seulement le prochain match ;
//  4. le brouillon d'un match déjà joué ne compte plus parmi les trois permis (l'ancienne commande le compte toujours : les
//     journaux d'avant se rejouent à l'identique) ;
//  5. rejeu du journal : même carrière au bit près.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, journal: true, savePolicy: 'mois', deferredCommits: true, dailyCalendar: false, mandatoryPress: false, internationalCareer: false });
const copie = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-preparer-suite-'));
const vm = code => jeu.bridge.vm.run(code);
const lire = code => JSON.parse(vm(`JSON.stringify(${code})`));
const feuille = () => lire('[...S.lineup,...S.reserves]');
let suite;
try {
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, feuille: 'manuel' }));
  const P = () => m.managerPlanning;
  const preparer = (rang, slots) => { m = jeu.call('manager_plan_sheet', { context: P().context, fixtureId: P().fixtures[rang].id, slots }); return P().fixtures[rang]; };
  // XV et banc : un joueur qualifié par place, sans répétition.
  const composer = (sauf = []) => {
    const pris = new Set(sauf);
    return Array.from({ length: 23 }, (_, slot) => slot).sort((a, b) => Number(![0, 1, 2, 15, 16, 17].includes(a)) - Number(![0, 1, 2, 15, 16, 17].includes(b)))
      .reduce((slots, slot) => { const p = P().players.find(x => !pris.has(x.id) && x.eligible.includes(slot)); if (p) { pris.add(p.id); slots[slot] = p.id; } return slots; }, Array(23).fill(null));
  };

  // 1. Une commande pour toute l'équipe.
  const avant = lire('(({managerPlanning,...r})=>r)(S)');
  const equipe = composer();
  assert.ok(equipe.every(Boolean), 'vingt-trois joueurs qualifiés');
  assert.deepEqual(preparer(0, equipe).slots, equipe);
  assert.equal(P().fixtures[0].filled, 23);
  assert.equal(preparer(1, equipe).filled, 23, 'reprise du match 1');
  assert.equal(preparer(2, equipe).filled, 23);
  const echange = equipe.slice(); [echange[10], echange[13]] = [echange[13], echange[10]]; echange[20] = null;
  assert.deepEqual(preparer(1, echange).slots, echange, 'échange et retrait');
  const refuse = (command, payload, motif) => { const s = lire('S'), r = jeu.brut(command, payload); assert.equal(r.ok, false, 'refus attendu : ' + motif); assert.match(r.error, motif); assert.deepEqual(lire('S'), s, 'refus sans effet'); };
  const base = { context: P().context, fixtureId: P().fixtures[0].id };
  const deux = equipe.slice(); deux[4] = deux[3];
  refuse('manager_plan_sheet', { ...base, slots: deux }, /joueur répété/);
  const horsPoste = Array(23).fill(null); horsPoste[0] = P().players.find(p => !p.eligible.includes(0)).id;
  refuse('manager_plan_sheet', { ...base, slots: horsPoste }, /poste non qualifié/);
  refuse('manager_plan_sheet', { ...base, slots: Array(22).fill(null) }, /composition invalide/);
  refuse('manager_plan_sheet', { ...base, fixtureId: 'ailleurs', slots: equipe }, /trois prochaines/);
  assert.equal(preparer(2, Array(23).fill(null)).filled, 0, 'tout vider');
  assert.equal(P().settings.lineups.length, 2);
  assert.deepEqual(lire('(({managerPlanning,...r})=>r)(S)'), avant, 'la vraie carrière ne bouge pas');

  assert.ok(feuille().every(x => !x), 'feuille vide au départ');
  // 5 (avant toute mise en scène). Rejeu du journal, toutes les commandes nouvelles comprises : la partie rouverte est la même.
  m = jeu.call('manager_plan_apply', { ...base, ecraser: false });
  assert.deepEqual(feuille(), equipe);
  while (!jeu.bridge.flushStep?.() && jeu.bridge.flushStep) { /* écritures différées */ }
  const etat = vm('JSON.stringify(S)');
  fs.cpSync(jeu.dataDir, copie, { recursive: true, filter: f => !/\.lock$/.test(f) });
  suite = ouvrir({ dataDir: copie, testVm: true, journal: true, savePolicy: 'mois', deferredCommits: true, dailyCalendar: false, mandatoryPress: false, internationalCareer: false });
  suite.call('snapshot');
  assert.deepEqual(JSON.parse(suite.bridge.vm.run('JSON.stringify(S)')), JSON.parse(etat), 'rejeu identique');

  m = jeu.call('set_lineup', { changes: equipe.map((_, slot) => ({ slot, playerId: null })) });

  // 2 et 3. Absents, puis reprise dans la vraie feuille (vide au départ : le manager compose).
  assert.deepEqual([P().reprise.ecrase, P().reprise.pareil, P().reprise.poses, P().reprise.refus], [false, false, 23, []]);
  const joueur = id => `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)})`;
  vm(`${joueur(equipe[0])}.injury=2;${joueur(equipe[9])}.suspension=1;0`);
  const parti = equipe[14];
  vm(`(()=>{const c=S.clubs[S.club],i=c.players.findIndex(p=>p.id===${JSON.stringify(parti)}),[p]=c.players.splice(i,1);globalThis.essaiParti=[i,p];S.clubs[S.club===0?1:0].players.push(p);})();0`);
  m = jeu.call('set_tactics', { attack: m.tactics.attack, defense: m.tactics.defense });
  const absents = rang => Object.fromEntries(P().fixtures[rang].absences.map(a => [a.id, a]));
  assert.equal(absents(0)[equipe[0]].motif, 'blesse');
  assert.equal(absents(0)[equipe[0]].sur, false, 'match dans plus de deux semaines : retour possible d’ici là');
  assert.equal(absents(0)[equipe[9]].motif, 'suspendu');
  assert.equal(absents(1)[equipe[9]], undefined, 'suspendu un match : revenu pour le deuxième');
  assert.deepEqual(P().horsEffectif.map(x => [x.id, x.motif]), [[parti, 'parti']]);
  assert.ok(P().horsEffectif[0].name, 'le joueur parti garde son nom');
  assert.deepEqual(P().reprise.refus, [{ slot: 0, id: equipe[0], motif: 'blesse' }, { slot: 9, id: equipe[9], motif: 'suspendu' }, { slot: 14, id: parti, motif: 'parti' }]);
  refuse('manager_plan_apply', { context: P().context, fixtureId: P().fixtures[1].id, ecraser: true }, /prochain match/);
  m = jeu.call('manager_plan_apply', { ...base, ecraser: false });
  const attendue = equipe.map((id, slot) => [0, 9, 14].includes(slot) ? null : id);
  assert.deepEqual(feuille(), attendue, 'les vingt autres sont sur la vraie feuille');
  assert.deepEqual(m.meta.managerPlanningReceipt.refus.map(x => x.slot), [0, 9, 14]);
  assert.equal(P().reprise.pareil, true, 'plus rien à reprendre');
  assert.deepEqual(P().fixtures[0].slots, equipe, 'l’équipe préparée reste');
  // Une feuille déjà faite : jamais remplacée sans confirmation.
  vm(`(()=>{const [i,p]=essaiParti;S.clubs[S.club===0?1:0].players.pop();S.clubs[S.club].players.splice(i,0,p);p.injury=0;${joueur(equipe[0])}.injury=0;${joueur(equipe[9])}.suspension=0;})();0`);
  m = jeu.call('set_lineup', { slot: 5, playerId: null });
  preparer(0, echange);
  assert.equal(P().reprise.ecrase, true);
  refuse('manager_plan_apply', { ...base, ecraser: false }, /déjà faite/);
  m = jeu.call('manager_plan_apply', { ...base, ecraser: true });
  assert.deepEqual(feuille(), echange);
  // Un joueur parti reste dans l'équipe préparée tant qu'on n'y touche pas, sans pouvoir y entrer.
  refuse('manager_plan_sheet', { ...base, slots: [...Array(22).fill(null), 'joueur-inconnu'] }, /joueur absent/);

  // 4. Partie rouverte (aucune mise en scène) : trois équipes préparées, le premier match se joue, la rencontre nouvelle peut
  // être préparée.
  m = suite.call('manager_plan_sheet', { context: suite.call('snapshot').managerPlanning.context, fixtureId: P().fixtures[2].id, slots: equipe });
  assert.equal(P().settings.lineups.length, 3);
  const joue = P().fixtures[0].id;
  m = jouerLeMatch(suite, jusquAuMatch(suite, m));
  assert.ok(P().staleLineups.some(l => l.fixtureId === joue), 'le brouillon du match joué est encore là');
  const libre = P().fixtures.findIndex(f => f.filled === 0);
  assert.ok(libre >= 0, 'une rencontre nouvelle est montrée');
  const fixtureId = P().fixtures[libre].id, context = P().context;
  // Ancienne commande : même refus qu'avant (rejeu des journaux écrits avec elle).
  const ancien = suite.brut('manager_plan_lineup', { context, fixtureId, slot: 0, playerId: P().players.find(p => p.eligible.includes(0)).id });
  assert.equal(ancien.ok, false);
  assert.match(ancien.error, /retire une ancienne composition/);
  m = suite.call('manager_plan_sheet', { context, fixtureId, slots: composer() });
  assert.equal(P().fixtures[libre].filled, 23, 'la rencontre suivante se prépare');
  assert.ok(!P().settings.lineups.some(l => l.fixtureId === joue), 'le brouillon du match joué est retiré');
  assert.equal(P().settings.lineups.length, 3, 'les deux autres équipes sont gardées');
  console.log('preparer-suite : ok');
} finally {
  suite?.bridge.close();
  jeu.fermer();
  fs.rmSync(copie, { recursive: true, force: true });
}
