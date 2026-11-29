'use strict';
// Banc lisible (écran Équipe / match 2D) : le snapshot du direct donne, pour chaque joueur du XV et du banc, `minutes`
// (jouées dans le match) et `dispo` ('dispo' | 'blesse' | 'hia' | 'carton' | 'sorti' | 'exclu'), et pour le camp
// `remplacementsRestants` (8 moins les changements faits) et `retoursTactiquesRestants` (4 moins les retours). Aucun
// poids d'effet n'est exposé. Carrière Monde (world-champ), match joué jusqu'à la 50e minute.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true });
const vm = jeu.bridge.vm;
const J = code => JSON.parse(vm.run(`JSON.stringify((()=>{${code}})())`, 600000));
try {
  let m = jusquAuMatch(jeu, creer(jeu));
  if (m.selection?.errors?.length) m = jeu.call('auto_lineup');
  m = jeu.call('begin_match');
  const scene = m.clubLife?.matchTalks?.scene;
  if (scene) m = jeu.call('match_talk_continue', { key: scene.key, phase: scene.phase, skip: true });

  // Coup d'envoi : tout le monde à 0 minute, huit changements et quatre retours disponibles.
  assert.equal(m.live.remplacementsRestants, 8, 'huit changements au coup d’envoi');
  assert.equal(m.live.retoursTactiquesRestants, 4, 'quatre retours tactiques au coup d’envoi');
  assert.ok(m.live.lineup.concat(m.live.reserves).every(p => p.minutes === 0 && typeof p.dispo === 'string'), 'minutes et dispo présents dès le départ');

  // Jusqu'à la 50e minute.
  const avancer = () => { const sc = m.clubLife?.matchTalks?.scene; m = sc ? jeu.call('match_talk_continue', { key: sc.key, phase: sc.phase, skip: true }) : jeu.call('tick', { steps: 5 }); };
  for (let i = 0; i < 400 && m.live.minute < 50 && !m.live.finished; i++) avancer();
  assert.ok(m.live.minute >= 50, 'la 50e minute est atteinte : ' + m.live.minute);
  const noms = new Set(['dispo', 'blesse', 'hia', 'carton', 'sorti', 'exclu']);
  const tous = m.live.lineup.concat(m.live.reserves).filter(Boolean);
  assert.ok(tous.every(p => Number.isInteger(p.minutes) && noms.has(p.dispo)), 'minutes entières et dispo parmi les valeurs connues');
  const titulaires = m.live.lineup.filter(p => p && !m.live.reserves.some(r => r.id === p.id));
  assert.ok(titulaires.length >= 13 && titulaires.every(p => p.minutes > 0), 'les titulaires ont joué');
  const dernier = m.live.minute;
  assert.ok(titulaires.every(p => p.minutes <= dernier), 'jamais plus de minutes que le match');
  // Un remplaçant disponible n’est jamais entré (un sorti pour commotion ou blessure a, lui, ses minutes) : 0 minute.
  const banc0 = m.live.reserves.filter(p => p.dispo === 'dispo');
  assert.ok(banc0.length >= 1 && banc0.every(p => p.minutes === 0), 'le banc disponible n’a pas joué');
  assert.ok(m.live.reserves.filter(p => p.dispo === 'hia' || p.dispo === 'sorti').every(p => p.minutes > 0), 'un remplaçant déjà sorti a ses minutes');
  // Rien d'autre que ces champs simples : pas de poids d'effet du moteur.
  assert.deepEqual(Object.keys(m.live.reserves[0]).filter(k => /effet|poids|fraicheur|impact/i.test(k)), [], 'aucun poids d’effet exposé');

  // Blessé : un remplaçant blessé est signalé.
  const blesse = m.live.reserves.find(p => p.dispo === 'dispo');
  J(`const l=S.live;matchPlayer(l,l.userSide,'${blesse.id}');S.clubs[l.pair[l.userSide]].players.find(p=>p.id==='${blesse.id}').injury=3;return 1`);
  m = jeu.call('snapshot');
  assert.equal(m.live.reserves.find(p => p.id === blesse.id).dispo, 'blesse', 'remplaçant blessé');
  J(`const l=S.live;S.clubs[l.pair[l.userSide]].players.find(p=>p.id==='${blesse.id}').injury=0;return 1`);

  // Un changement : l'entrant est sur le terrain, le sortant est « sorti », il reste un changement de moins.
  const avant = m.live.remplacementsRestants;
  const slot = m.live.substitutions.findIndex(s => s.slot >= 5 && s.inIds.length && !m.live.lineup[s.slot].injury);
  assert.ok(slot >= 0, 'un changement autorisé');
  const { outId: sortant, inIds } = m.live.substitutions[slot], entrant = inIds[0];
  assert.equal(m.live.lineup[slot].dispo, 'dispo', 'le titulaire sain est disponible');
  m = jeu.call('substitute', { slot, outId: sortant, inId: entrant });
  for (let i = 0; i < 60 && m.live.lineup[slot].id !== entrant && !m.live.finished; i++) m = jeu.call('tick');
  assert.equal(m.live.lineup[slot].id, entrant, 'l’entrant est sur le terrain');
  assert.equal(m.live.remplacementsRestants, avant - 1, 'un changement de moins');
  const sorti = m.live.reserves.find(p => p.id === sortant);
  assert.ok(sorti, 'le sortant est sur le banc');
  assert.equal(sorti.dispo, 'sorti', 'le sortant est marqué sorti');
  assert.ok(sorti.minutes > 0, 'le sortant garde ses minutes');
  assert.equal(m.live.lineup[slot].dispo, 'dispo', 'l’entrant est disponible');
  assert.equal(m.live.lineup[slot].minutes, 0, 'l’entrant vient d’entrer');
  console.log('Banc : minutes, disponibilité et changements restants dans le direct PASS');
} finally { jeu.fermer?.(); }
process.exit(0);
