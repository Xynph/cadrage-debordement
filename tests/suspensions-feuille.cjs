'use strict';
// Suspensions après carton : feuille de match sans le suspendu, club sans championnat.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const q = JSON.stringify;
const ouvrir = options => M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, ...options });
const monde = jeu => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }));

test('Feuille « Je fais moi-même » : le suspendu la quitte, une fois remplacé le coup d’envoi part', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    let m = M.jusquAuMatch(jeu, monde(jeu));
    jeu.call('auto_lineup');
    m = jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
    const id = m.lineup[11];
    run(`for(let i=0;i<3;i++)CDDiscipline.appliquer(S,[{id:${q(id)},type:'double'}],{cle:'t'+i,compteur:null})`);
    // La séance retire le suspendu : coup d'envoi refusé tant que la place est vide.
    m = jeu.regler(jeu.call('train'));
    assert.equal(m.lineup[11], null, 'place libérée');
    assert.equal(jeu.brut('begin_match').ok, false);
    // Le manager complète les places vides, sans toucher au reste.
    for (let slot = 0; slot < 23; slot++) {
      m = jeu.call('snapshot');
      const feuille = [...m.lineup, ...m.reserves];
      if (feuille[slot]) continue;
      const choix = m.selection.slots[slot].eligibleIds.find(x => !feuille.includes(x));
      assert.notEqual(choix, id);
      jeu.call('set_lineup', { slot, playerId: choix });
    }
    const depart = jeu.brut('begin_match');
    assert.equal(depart.ok, true, 'coup d’envoi : ' + depart.error);
    assert.equal(run(`S.live.sheets.some(s=>[...s.on,...s.bench].includes(${q(id)}))`), false);
  } finally { jeu.fermer(); }
});

test('Feuille confiée au staff : le coup d’envoi part sans le suspendu', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    M.jusquAuMatch(jeu, monde(jeu));
    const m = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
    const id = m.lineup[11];
    run(`CDDiscipline.appliquer(S,[{id:${q(id)},type:'double'}],{cle:'t',compteur:null})`);
    const depart = jeu.brut('begin_match');
    assert.equal(depart.ok, true, 'coup d’envoi : ' + depart.error);
    assert.equal(run(`S.live.sheets.some(s=>[...s.on,...s.bench].includes(${q(id)}))`), false);
  } finally { jeu.fermer(); }
});

test('Club sans championnat : suspension et cumul ne restent pas bloqués', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    monde(jeu);
    const ci = run(`S.clubs.findIndex((c,i)=>!Object.values(S.worldMode.leagues).some(l=>l.members.includes(i)))`);
    assert.ok(ci >= 0);
    const id = run(`S.clubs[${ci}].players.find(p=>!p.injury&&!p.suspension&&!CDWorldCareer.clubReleaseOn(S,p.id)).id`);
    const joueur = `S.clubs[${ci}].players.find(p=>p.id===${q(id)})`;
    run(`S.suspensionsCartons.attente[${q(id)}]=1`);
    run('CDDiscipline.ouvrirSemaine(S)');
    assert.equal(run(`${joueur}.suspension`), 1, 'cumul posé');
    // Semaine suivante sans rencontre du club : purgée.
    run(`S.round=1+Array.from({length:39},(_,w)=>w).find(w=>!S.worldMode.fixtures.some(f=>f.week===w&&(f.homeId===${ci}||f.awayId===${ci})))`);
    run('CDDiscipline.ouvrirSemaine(S)');
    assert.equal(run(`${joueur}.suspension`), 0);
  } finally { jeu.fermer(); }
});
