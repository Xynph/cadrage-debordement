'use strict';
// Carrière sans limite de courriers par jour : aucun courrier à décision ne se perd (décision du 23/12/2026).
// Sans limite par jour, les courriers du lundi remplissaient le plafond de la semaine (cadence.semaine) avant la veille du match :
// le plan adverse n'arrivait que 3 fois sur 9, une convocation de discipline jamais. Dans ces carrières, un courrier à décision
// (réponses à donner, nature « action », ou offre à régler sur son écran) n'est donc plus soumis à ce plafond (club-mail.cjs receive, aDecision).
// Une seule carrière Monde par graine, jouée jour par jour ; chaque jour, deux boîtes à part reçoivent le courrier du même monde,
// l'une avec la limite, l'autre sans. Recevoir un courrier ne change rien au monde : seule la règle distingue les deux boîtes.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { cadence, types: TYPES } = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { recevoirDeuxBoites } = require('./helpers/courrier-deux-boites.cjs');

// Deux semaines de championnat par graine : chacune perd des courriers à décision sans cette règle. La convocation de discipline, plus tardive, est vérifiée dans tests/courrier-sans-limite.cjs.
const GRAINES = [4242, 99, 77], FIN = '2026-10-03';
const aDecision = type => (TYPES[type].reponses || []).length > 0 || TYPES[type].nature === 'action' || TYPES[type].aRegler === true;
// Types à délai de repos (cadence.intervalle, ou repos des joueurs ménagés) : sans limite, la lettre part plus tôt, sous une autre clé.
const aRepos = type => TYPES[type].intervalle > 0 || type === 'gene' || type === 'surcharge';
// Postés par la réception mais hors de la tournée du jour.
const HORS_TOURNEE = new Set(['point_crise', 'defaite_recit']);
const lundi = iso => { const d = new Date(iso + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7); return d.toISOString().slice(0, 10); };

function suivre(graine, fin) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, rapide: true, seed: graine });
  const recus = { avec: [], sans: [] }, matchs = [];
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const releve = () => {
      const r = recevoirDeuxBoites(jeu, m.meta.calendarToday);
      if (!r) return;
      if (r.rencontre) matchs.push(r.rencontre);
      for (const nom of ['avec', 'sans']) recus[nom].push(...r[nom].map(x => ({ jour: r.jour, ...x })));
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

for (const graine of GRAINES) test(`Graine ${graine} : sans limite, tous les courriers à décision reçus avec la limite arrivent aussi`, { timeout: 1500000 }, () => {
  const { recus: { avec, sans }, matchs } = suivre(graine, FIN);
  const decisions = l => l.filter(x => aDecision(x.type)), combien = (l, type, jour) => l.filter(x => x.type === type && x.jour <= jour).length;
  const plans = l => matchs.filter(id => l.some(x => x.cles.includes('plan_adverse:' + id))).length;
  console.log(`Graine ${graine}, ${matchs.length} matchs : ${decisions(avec).length} courriers à décision avec la limite, ${decisions(sans).length} sans ; plan adverse ${plans(avec)} → ${plans(sans)}`);
  assert.ok(matchs.length >= 3, 'au moins trois matchs du manager : ' + matchs.length);

  const cles = new Set(sans.flatMap(x => x.cles));
  const perdus = decisions(avec).filter(x => aRepos(x.type) ? combien(sans, x.type, x.jour) < combien(avec, x.type, x.jour) : !x.cles.every(k => cles.has(k)));
  assert.deepEqual(perdus.map(x => x.jour + ' ' + x.type), [], 'courriers à décision perdus sans la limite');
  assert.equal(plans(sans), matchs.length, 'un plan adverse avant chaque match');

  // Le plafond de la semaine a bien été dépassé par ces courriers (sinon le test ne dirait rien), et il tient pour les autres.
  const semaines = {}, plafond = cle => cadence.semaine[cle.slice(11)] ?? 2;
  for (const x of sans) {
    const t = TYPES[x.type], s = semaines[lundi(x.jour) + ' ' + t.categorie] ??= { decisions: 0, autres: 0 };
    if (aDecision(x.type)) s.decisions++; else if (!t.horsPlafond && t.declencheur !== 'suite' && !HORS_TOURNEE.has(x.type)) s.autres++;
  }
  assert.ok(Object.entries(semaines).some(([cle, s]) => s.decisions > plafond(cle)), 'au moins une semaine au-delà du plafond de sa catégorie');
  for (const [cle, s] of Object.entries(semaines)) assert.ok(s.autres <= plafond(cle), 'plafond de la semaine tenu pour les courriers sans décision : ' + cle + ', ' + s.autres);
});
