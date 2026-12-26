'use strict';
// accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
// Banc lisible (écran Équipe / match 2D) : le snapshot du direct donne, pour chaque joueur du XV et du banc, `minutes`
// (jouées dans le match) et `dispo` ('dispo' | 'blesse' | 'hia' | 'carton' | 'sorti' | 'exclu'), et pour le camp
// `remplacementsRestants` (8 moins les remplacements définitifs) et `retoursTactiquesRestants` (zéro). Aucun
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

  // accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
  // Coup d'envoi : tout le monde à 0 minute, huit changements et aucun retour tactique disponible.
  assert.equal(m.live.remplacementsRestants, 8, 'huit changements au coup d’envoi');
  assert.equal(m.live.retoursTactiquesRestants, 0, 'aucun retour tactique au coup d’envoi');
  assert.ok(m.live.lineup.concat(m.live.reserves).every(p => p.minutes === 0 && typeof p.dispo === 'string'), 'minutes et dispo présents dès le départ');

  // Changements du manager seul : les vagues de finisseurs prévues par le staff (finisseurs.cjs) sont annulées dès le coup
  // d'envoi, et celles déjà en file d'attente retirées. Sinon le banc peut être vide après la 50e minute (vagues entrées et
  // remplaçants blessés, vu le 26/12/2026 quand les matchs ont changé), ou une vague due dans la même minute que le
  // changement testé en retire un aussi (vu avec les blessures longues, #1949).
  J(`const l=S.live,f=l.finisseurs;if(f)for(const plan of ['base','mene','devant'])(f.plans[plan]||[]).forEach((w,i)=>{if(!f.annulees.includes(plan+':'+i))f.annulees.push(plan+':'+i);});if(l.pilotage?.file)l.pilotage.file=l.pilotage.file.filter(e=>e.auteur!=='staff');return 1`);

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
  assert.ok(m.live.reserves.filter(p => ['hia', 'blesse', 'sorti'].includes(p.dispo)).every(p => p.minutes > 0), 'un remplaçant déjà sorti a ses minutes');
  // Rien d'autre que ces champs simples : pas de poids d'effet du moteur.
  assert.deepEqual(Object.keys(m.live.reserves[0]).filter(k => /effet|poids|fraicheur|impact/i.test(k)), [], 'aucun poids d’effet exposé');

  // Blessé : un remplaçant blessé est signalé.
  const blesse = m.live.reserves.find(p => p.dispo === 'dispo');
  J(`const l=S.live;matchPlayer(l,l.userSide,'${blesse.id}');S.clubs[l.pair[l.userSide]].players.find(p=>p.id==='${blesse.id}').injury=3;return 1`);
  m = jeu.call('snapshot');
  assert.equal(m.live.reserves.find(p => p.id === blesse.id).dispo, 'blesse', 'remplaçant blessé');
  J(`const l=S.live;S.clubs[l.pair[l.userSide]].players.find(p=>p.id==='${blesse.id}').injury=0;return 1`);

  // Sorties sur incident, déclenchées par le VRAI moteur (blessure, saignement, choc à la tête) : « blesse » pour la
  // blessure et le saignement, « hia » seulement pour le protocole commotion (évaluation ou signes évidents).
  const sortie = (appel, slot) => {
    const r = J(`const l=S.live,side=l.userSide,out=l.sheets[side].on[${slot}];const x=${appel};return {ok:!!x,out,minute:l.minute,incidents:(l.incidents||[]).length,hia:(l.hia||[]).length}`);
    assert.ok(r.ok, 'le moteur accepte la sortie : ' + appel);
    return r.out;
  };
  const dispoDe = id => { const s = jeu.call('snapshot').live; return (s.reserves.find(p => p && p.id === id) || {}).dispo; };
  const incidents = "nativeSystems.domain('matchIncidents')", commotion = "nativeSystems.domain('clubSupport').commotion";
  // Postes occupés hors première ligne (un joueur exclu laisse son poste vide), dans l'ordre de préférence 11, 13, 7, 14.
  const occupes = J(`const sh=S.live.sheets[S.live.userSide];return [10,12,6,13,11,9,7,8,14,5,3,4].filter(i=>sh.on[i]&&!sh.cards.some(c=>c.id===sh.on[i]&&c.until>S.live.minute))`);
  assert.ok(occupes.length >= 4, 'au moins quatre postes occupés hors première ligne : ' + JSON.stringify(occupes));
  const [pBlessure, pSang, pEvident, pHia] = occupes;
  const idBlessure = sortie(`${incidents}.start(l,side,${pBlessure},'blessure')`, pBlessure);
  assert.equal(dispoDe(idBlessure), 'blesse', 'sorti sur « Blessure : X doit quitter le terrain » : blessé, pas choc');
  const idSang = sortie(`${incidents}.start(l,side,${pSang},'saignement')`, pSang);
  assert.equal(dispoDe(idSang), 'blesse', 'sorti sur saignement : blessé, pas choc');
  const idEvident = sortie(`${commotion}.startHia(l,side,${pEvident},true)`, pEvident);
  assert.equal(dispoDe(idEvident), 'hia', 'sorti sur signes évidents de commotion : choc');
  const idHia = sortie(`${commotion}.startHia(l,side,${pHia},false)`, pHia);
  assert.equal(dispoDe(idHia), 'hia', 'sorti pour évaluation HIA : choc');
  m = jeu.call('snapshot');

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
  // accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
  assert.ok(!m.live.substitutions[slot].inIds.includes(sortant), 'le retour tactique du sortant est refusé');
  console.log('Banc : minutes, disponibilité et changements restants dans le direct PASS');
} finally { jeu.fermer?.(); }
process.exit(0);
