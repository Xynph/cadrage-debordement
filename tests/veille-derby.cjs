'use strict';
// Veille d'un derby (club-mail.cjs, type « veille_derby », 19/12/2026) : à la veille d'un match contre un rival désigné
// (tension du registre ≥ seuil, `isDerby`), UN courrier de Gabi avec un mot des supporters, le dernier duel et le bilan.
//   a. déclenchement la veille, une seule fois par match (rappeler la réception ne le double pas) ;
//   b. rien la veille d'un match contre un adversaire qui n'est pas un rival ;
//   c. textes variés : jamais le même mot de Gabi ni des supporters deux fois de suite ;
//   d. le rappel dit le dernier duel et le bilan réels (aucun chiffre inventé), « premier duel » sans passé commun ;
//   e. écho au tableau des duels (`veille`) seulement entre le courrier et le match ;
//   f. rejeu d'une carrière existante (journal sans la marque `veilleDerby`) : aucun de ces courriers, rien d'écrit.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');

test('Données : le courrier de la veille du derby est sans réponse, varié et sans mot interdit', () => {
  const t = DATA.types.veille_derby;
  assert.ok(t && t.declencheur === 'veille_derby' && t.reponses.length === 0 && t.nature === 'routine');
  assert.ok(t.variantes.gabi.length >= 6 && t.variantes.supporters.length >= 6);
  assert.equal(new Set(t.variantes.gabi).size, t.variantes.gabi.length);
  assert.ok(t.formulations.length >= 3);
  for (const x of [...t.variantes.gabi, ...t.variantes.supporters, ...t.formulations.flatMap(f => [f.sujet, f.corps])]) assert.doesNotMatch(x, /fictif|test|généré|\bIA\b|undefined/i, x);
});

const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
const partie = fn => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try { M.creer(jeu); return fn(jeu); } finally { jeu.fermer(); }
};
const JOUR = 86400000;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * JOUR).toISOString().slice(0, 10);

// Prochaines rencontres du club (au moins quatre jours devant) : [{id, date, opp}].
const calendrier = (jeu, n) => lire(jeu, `(()=>{const t=CDWorldCareer.calendarToday(S);
  return S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.date>t&&typeof f.date==='string').sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0)
   .slice(0,${n}).map(f=>({id:f.id,date:f.date,opp:f.homeId===S.club?f.awayId:f.homeId,derby:!!isDerby(S,S.club,f.homeId===S.club?f.awayId:f.homeId)}))})()`);
const recevoir = (jeu, jour) => jeu.bridge.vm.run(`nativeSystems.domain('clubMail').recevoir(S,'${jour}')`);
const veilles = jeu => lire(jeu, `S.clubMail.mails.filter(m=>m.type==='veille_derby').map(m=>({id:m.id,date:m.date,club:m.club,f:m.f,vars:m.vars,status:m.status}))`);
const rival = (jeu, opp) => jeu.bridge.vm.run(`(()=>{const a=Math.min(S.club,${opp}),b=Math.max(S.club,${opp}),k=a+':'+b,w=S.interclubWorld=CDInterclubWorld.state(S);w.pairs??={};
  w.pairs[k]={...(w.pairs[k]||{a,b,games:0}),a,b,tension:80};})()`);
const parcours = (jeu, de, a) => { for (let j = de; j <= a; j = plus(j, 1)) recevoir(jeu, j); };

test('Veille du derby : un courrier par match, jamais pour un adversaire ordinaire, textes qui changent', { timeout: 900000 }, () => partie(jeu => {
  const depart = lire(jeu, 'CDWorldCareer.calendarToday(S)');
  recevoir(jeu, depart); // première réception : mémoire seule
  const avenir = calendrier(jeu, 12);
  const ordinaire = avenir.find(f => !f.derby), choisis = avenir.filter(f => f.id !== ordinaire.id && !f.derby).slice(0, 4);
  assert.ok(ordinaire && choisis.length === 4, 'assez de rencontres au calendrier');
  for (const f of choisis) rival(jeu, f.opp);
  const dernier = choisis.reduce((m, f) => f.date > m ? f.date : m, ordinaire.date);
  parcours(jeu, plus(depart, 1), plus(dernier, 1));
  const recus = veilles(jeu);
  // a. un courrier la veille de chaque derby, daté de la veille, et un seul par match
  for (const f of choisis) {
    const c = recus.filter(m => m.date === plus(f.date, -1) && m.club === f.opp);
    assert.equal(c.length, 1, 'un courrier la veille de ' + f.date + ' (' + recus.map(m => m.date) + ')');
  }
  // b. rien la veille du match ordinaire (même si un rival est tiré le lendemain)
  assert.ok(!recus.some(m => m.date === plus(ordinaire.date, -1) && !choisis.some(f => f.date === ordinaire.date)), 'rien la veille d’un adversaire ordinaire');
  assert.ok(recus.length <= choisis.length + avenir.filter(f => f.derby).length, 'jamais plus que de rivaux désignés');
  // a'. rappeler la réception du même jour ne double pas le courrier
  const j = plus(choisis[0].date, -1);
  recevoir(jeu, j); recevoir(jeu, j);
  assert.equal(veilles(jeu).filter(m => m.date === j).length, recus.filter(m => m.date === j).length, 'une seule occurrence par match');
  // c. variété : ni le même mot de Gabi ni le même mot des supporters deux fois de suite
  const ordre = recus.sort((a, b) => a.date < b.date ? -1 : 1);
  for (let i = 1; i < ordre.length; i++) {
    assert.notEqual(ordre[i].vars.gabi, ordre[i - 1].vars.gabi, 'Gabi répète le même mot');
    assert.notEqual(ordre[i].vars.supporters, ordre[i - 1].vars.supporters, 'les supporters répètent le même mot');
  }
  for (const m of ordre) assert.ok(m.vars.gabi && m.vars.supporters && m.vars.rappel && m.status === 'info', 'courrier complet : ' + JSON.stringify(m.vars));
  // d. sans passé commun : premier duel ; aucun chiffre inventé
  assert.ok(ordre.every(m => /Premier duel|Dernier duel/.test(m.vars.rappel)));
}));

test('Veille du derby : le rappel reprend le vrai dernier duel et le bilan ; écho au tableau des duels entre courrier et match', { timeout: 900000 }, () => partie(jeu => {
  const depart = lire(jeu, 'CDWorldCareer.calendarToday(S)');
  recevoir(jeu, depart);
  const f = calendrier(jeu, 10).find(x => !x.derby);
  rival(jeu, f.opp);
  // Passé commun : une victoire 24-17 puis une défaite 10-13 (la plus récente), saison précédente.
  jeu.bridge.vm.run(`(()=>{const o=${f.opp};
    for(const [i,sc,jour] of [[0,[24,17],'2026-01-10'],[1,[10,13],'2026-03-14']])S.history.push({pair:[S.club,o],score:sc,date:jour,fixtureId:'veille-test-'+i,season:S.season,phase:'regular',competitionId:'x'});})()`);
  const avant = plus(f.date, -2), jourVeille = plus(f.date, -1);
  parcours(jeu, plus(depart, 1), avant);
  const duel = () => lire(jeu, `(()=>{const w=nativeSystems.domain('clubWorld').project?.();const p=(w?.pairs||[]).find(x=>[x.a,x.b].includes(${f.opp})&&[x.a,x.b].includes(S.club));return p?{veille:p.veille===true,next:p.next?.fixtureId??null}:null})()`);
  assert.deepEqual(duel()?.veille, false, 'pas d’écho avant la veille');
  recevoir(jeu, jourVeille);
  const m = veilles(jeu).find(x => x.date === jourVeille);
  assert.ok(m, 'courrier reçu');
  assert.match(m.vars.rappel, /Dernier duel, le 14\/03 : défaite 10-13\./);
  assert.match(m.vars.rappel, /Bilan : 1 victoire, 0 nul, 1 défaite\./);
  assert.deepEqual([m.vars.dernierPour, m.vars.dernierContre, m.vars.cinq, m.vars.bilanV, m.vars.bilanN, m.vars.bilanD], [10, 13, 'DV', 1, 0, 1], 'faits pour l’écran');
  assert.equal(duel()?.veille, true, 'écho au tableau des duels après le courrier');
  // Régression : le rappel tient sur deux lignes ; la sauvegarde ne doit pas le refuser (« variable invalide »).
  assert.ok(m.vars.rappel.includes('\n'), 'rappel sur deux lignes');
  assert.doesNotThrow(() => jeu.bridge.vm.run("nativeSystems.domain('clubMail').validate(S)"), 'la sauvegarde accepte le courrier de veille avec passé commun');
}));

test('Veille du derby : une carrière rejouée sans la marque du journal ne reçoit aucun de ces courriers', { timeout: 900000 }, () => partie(jeu => {
  const depart = lire(jeu, 'CDWorldCareer.calendarToday(S)');
  recevoir(jeu, depart);
  const f = calendrier(jeu, 10).find(x => !x.derby);
  rival(jeu, f.opp);
  jeu.bridge.vm.run('globalThis.nativeAncienVeilleDerby=true');
  try { parcours(jeu, plus(depart, 1), plus(f.date, 0)); } finally { jeu.bridge.vm.run('delete globalThis.nativeAncienVeilleDerby'); }
  assert.deepEqual(veilles(jeu), [], 'aucun courrier d’avant la règle');
  assert.equal(lire(jeu, `Object.keys(S.clubMail.sent).some(k=>k.startsWith('veille_derby:'))`), false, 'aucune trace d’envoi');
  assert.equal(lire(jeu, 'S.clubMail.memo.veilleDerby===undefined'), true, 'aucune mémoire écrite');
}));
