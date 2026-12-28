'use strict';
// La condition remonte un peu chaque jour de la semaine (recuperation-semaine.cjs, choix B de Léo du 27/12/2026), carrière Monde
// jour par jour. Deux mêmes carrières, l'une avec l'ancienne règle (ligne de journal sans la marque `recupSemaine`) :
//  - dans la semaine, l'ancienne attend la séance ; la nouvelle monte chaque jour, sans jamais redescendre le jour du match ;
//  - le matin du match, condition, charge et blessures sont exactement les mêmes ;
//  - ce qui touche la condition en semaine est gardé ; l'annonce « après séance » ne change pas d'un jour à l'autre.
const { test, after } = require('node:test');
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const JOUEURS = 'S.clubs[S.club].players.map(p=>[p.id,p.condition,p.physicalLoad?.fatigue??0,p.injury])';
const jeux = [];
after(() => jeux.forEach(j => j.fermer()));

function semaine(ancien) {
  const jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, seed: 7 }); jeux.push(jeu);
  const vm = code => jeu.bridge.vm.run(code), json = code => JSON.parse(vm(`JSON.stringify(${code})`));
  if (ancien) vm('globalThis.nativeAncienRecupSemaine=true');
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 26, start: 'veille' })); // avant-saison passée : elle ne change rien ici
  vm("reglerFeuille('manuel')");
  model = M.jusquALaSemaineSuivante(jeu, M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, model)));
  const jours = [], prevue = () => json('Object.fromEntries(S.clubs[S.club].players.map(p=>[p.id,physicalTrainingOutcome(p,physicalModeFor(p,S.club)).condition]))');
  for (let k = 0; k < 7; k++) {
    model = jeu.regler(model);
    jours.push({ date: model.meta.calendarToday, seance: vm('S.trained'), joueurs: json(JOUEURS), prevue: vm('S.trained') ? null : prevue(), garde: vm('!!S.recupSemaine') });
    if (k === 1) vm('globalThis.mardi=nativeJsonCopy(S)');
    if (!vm('S.trained')) vm('globalThis.veille=nativeJsonCopy(S)');
    if (model.meta.calendarCadence.matchReady) break;
    model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
  return { jeu, vm, json, jours };
}

const neuf = semaine(false), avant = semaine(true);
const moyenne = j => j.joueurs.reduce((n, p) => n + p[1], 0) / j.joueurs.length;

test('la condition monte chaque jour ; avant, elle attendait la séance', () => {
  const semaineNeuve = neuf.jours.filter(j => !j.seance), semaineAvant = avant.jours.filter(j => !j.seance);
  assert.ok(semaineNeuve.length >= 4, 'plusieurs jours avant le match');
  for (let i = 1; i < semaineNeuve.length; i++) assert.ok(moyenne(semaineNeuve[i]) > moyenne(semaineNeuve[i - 1]), 'plus haut que la veille : ' + semaineNeuve[i].date);
  for (const j of semaineAvant) assert.equal(moyenne(j), moyenne(semaineAvant[0]), 'ancienne règle : rien ne bouge avant la séance');
  assert.ok(moyenne(semaineNeuve.at(-1)) > moyenne(semaineAvant.at(-1)) + 3, 'la veille du match, l’essentiel est récupéré');
});

test('le matin du match : même condition, même charge, mêmes blessés qu’avant', () => {
  const a = neuf.jours.at(-1), b = avant.jours.at(-1);
  assert.equal(a.seance, true); assert.equal(b.seance, true);
  assert.equal(a.date, b.date);
  assert.deepEqual(a.joueurs, b.joueurs);
  assert.equal(a.garde, false, 'rien ne reste dans la sauvegarde après la séance');
  const veille = new Map(neuf.jours.at(-2).joueurs.map(p => [p[0], p[1]]));
  for (const [id, condition] of a.joueurs) assert.ok(condition >= veille.get(id) - 1, id + ' : ' + veille.get(id) + ' la veille, ' + condition + ' le jour du match');
});

test('la séance annoncée ne dépend pas du jour où on la regarde', () => {
  const semaineNeuve = neuf.jours.filter(j => j.prevue);
  for (const j of semaineNeuve) assert.deepEqual(j.prevue, semaineNeuve[0].prevue, j.date);
});

test('un effet reçu dans la semaine reste après la séance ; la semaine se sauvegarde', () => {
  const { json } = neuf;
  const r = json(`(()=>{const garde=S,D=nativeSystems.domain('recuperation');try{S=nativeJsonCopy(mardi);D.rendre(S);
    const ps=S.clubs[S.club].players.filter(p=>!p.injury),p=ps[0],q=ps[1];p.condition=60;q.condition=61.37;D.jour(S);
    const montree=p.condition;validateCareer(S);p.condition-=5;D.rendre(S);return {montree,p:p.condition,q:q.condition,reste:S.recupSemaine===undefined};}finally{S=garde;}})()`);
  assert.ok(r.montree > 60, 'montée en cours');
  assert.equal(r.p, 55, 'la perte reçue en semaine est gardée');
  assert.equal(r.q, 61.37, 'valeur rendue au centième près');
  assert.equal(r.reste, true);
});

// Match joué en direct : condition à décimales. 99,4 + 1 point arrondi donnait 100,4 et la carrière refusait tout enregistrement.
test('une condition à décimales ne dépasse jamais 100 ni la valeur du jour du match', () => {
  const r = neuf.json(`(()=>{const garde=S,D=nativeSystems.domain('recuperation');try{S=nativeJsonCopy(veille);D.rendre(S);
    const ps=S.clubs[S.club].players.filter(p=>!p.injury);ps.forEach((p,i)=>p.condition=Math.round((100-(i%30)*.1)*100)/100);
    const avant=ps.map(p=>p.condition),vise=ps.map(p=>physicalTrainingOutcome(p,physicalModeFor(p,S.club)).condition+Math.max(0,nativeSystems.domain('weekProgram').conditionDuProgramme(S,p)));
    D.jour(S);const montree=ps.map(p=>p.condition);validateCareer(S);D.rendre(S);
    return {avant,vise,montree,rendue:ps.map(p=>p.condition)};}finally{S=garde;}})()`);
  assert.ok(r.montree.some((c, i) => c > r.avant[i]), 'des joueurs montent');
  r.montree.forEach((c, i) => assert.ok(c <= 100 && c <= Math.max(r.vise[i], r.avant[i]), r.avant[i] + ' → ' + c + ' (jour du match ' + r.vise[i] + ')'));
  assert.deepEqual(r.rendue, r.avant);
});
