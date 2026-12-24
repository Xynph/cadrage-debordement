'use strict';
// Carrière sans limite de courriers : aucune lettre ne se perd (décisions des 22 et 23/12/2026).
// Sans limite par jour, les courriers du lundi remplissaient le plafond de la semaine (cadence.semaine) avant la veille du match : le
// plan adverse n'arrivait que 3 fois sur 9, une convocation de discipline jamais, puis un mot sur la pelouse. Une carrière nouvelle
// (S.courrierSansLimite, version 2) n'a donc plus de plafond par semaine non plus (club-mail.cjs receive).
// Une seule carrière Monde par graine, jouée jour par jour ; chaque jour, des boîtes à part reçoivent le courrier du même monde : avec
// la limite, sans, et sans mais la semaine déjà pleine. Recevoir un courrier ne change rien au monde : seule la règle les distingue.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { types: TYPES } = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { recevoirDeuxBoites } = require('./helpers/courrier-deux-boites.cjs');

// Deux semaines de championnat par graine : chacune perd des lettres sans cette règle. La convocation de discipline, plus tardive, est vérifiée dans tests/courrier-sans-limite.cjs.
const GRAINES = [4242, 99, 77], FIN = '2026-10-03';
const aDecision = type => (TYPES[type].reponses || []).length > 0 || TYPES[type].nature === 'action' || TYPES[type].aRegler === true;
// Types à délai de repos (cadence.intervalle, ou repos des joueurs ménagés) : sans limite, la lettre part plus tôt, sous une autre clé.
const aRepos = type => TYPES[type].intervalle > 0 || type === 'gene' || type === 'surcharge';

function suivre(graine, fin) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, rapide: true, seed: graine });
  const recus = { avec: [], sans: [], pleine: [] }, matchs = [];
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const releve = () => {
      const r = recevoirDeuxBoites(jeu, m.meta.calendarToday, { pleine: true });
      if (!r) return;
      if (r.rencontre) matchs.push(r.rencontre);
      for (const nom of ['avec', 'sans', 'pleine']) recus[nom].push(...r[nom].map(x => ({ jour: r.jour, ...x })));
    };
    releve();
    for (let i = 0; i < 400 && m.meta.calendarToday < fin; i++) {
      m = jeu.regler(m);
      if (m.meta.calendarCadence?.matchReady && m.next) m = M.jouerLeMatch(jeu, m);
      else if (m.live) m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
      else m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
      releve();
    }
    assert.ok(m.meta.calendarToday >= fin, 'carrière arrêtée le ' + m.meta.calendarToday);
  } finally { jeu.fermer(); }
  return { recus, matchs };
}

for (const graine of GRAINES) test(`Graine ${graine} : sans limite, toutes les lettres reçues avec la limite arrivent aussi, même la semaine déjà pleine`, { timeout: 1500000 }, () => {
  const { recus: { avec, sans, pleine }, matchs } = suivre(graine, FIN);
  const decisions = l => l.filter(x => aDecision(x.type)), combien = (l, type, jour) => l.filter(x => x.type === type && x.jour <= jour).length;
  const plans = l => matchs.filter(id => l.some(x => x.cles.includes('plan_adverse:' + id))).length;
  console.log(`Graine ${graine}, ${matchs.length} matchs : ${avec.length} lettres avec la limite, ${sans.length} sans (à décision : ${decisions(avec).length} → ${decisions(sans).length}) ; plan adverse ${plans(avec)} → ${plans(sans)}`);
  assert.ok(matchs.length >= 3, 'au moins trois matchs du manager : ' + matchs.length);

  const cles = new Set(sans.flatMap(x => x.cles));
  const perdus = avec.filter(x => aRepos(x.type) ? combien(sans, x.type, x.jour) < combien(avec, x.type, x.jour) : !x.cles.every(k => cles.has(k)));
  assert.deepEqual(perdus.map(x => x.jour + ' ' + x.type), [], 'lettres perdues sans la limite');
  assert.equal(plans(sans), matchs.length, 'un plan adverse avant chaque match');

  // Semaine déjà pleine dans chaque catégorie : le même courrier le même jour, lettres d'information comprises.
  const lettres = l => l.map(x => x.jour + ' ' + x.type);
  assert.ok(sans.some(x => !aDecision(x.type)), 'des lettres sans décision dans la période');
  assert.deepEqual(lettres(pleine), lettres(sans), 'courrier de la semaine déjà pleine');
});
