'use strict';
// Candidatures de mobilité d'un sélectionneur seul sans passé de club (14/12/2026) : toutes les suites d'événements de saison passent
// `validateManagerMobility` (la validation de sauvegarde) à chaque étape. Événements d'une saison : rien, candidature refusée / déclinée /
// annulée / laissée expirer au club de la partie, déclinée / annulée ailleurs, signature avec le club de la partie, signature ailleurs.
// Toutes les suites de 3 saisons, plus des écarts de 0 à 4 saisons sans rien entre un refus et une signature. Les saisons sont
// enchaînées par les vraies fonctions de mobilité (candidature, décision, annulation, `managerMobilityOnSeasonStart`) sur l'état exporté
// en fin de saison ; le reste de la carrière n'est pas rejoué (c'est `selection-retour-club*.cjs` qui joue les saisons).
// CD_SUITES_ECARTS=1 : seulement les écarts (rapide). Carrière : CD_FIN_SAISON_SANS_PASSE=<export en fin de saison d'un sélectionneur créé seul> (sinon la sauvegarde générée par scripts/generer-sauvegardes-retour-club.cjs, mise en cache).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { test } = require('node:test');
const M = require('./carriere-monde.cjs');
const { lire } = require('./fin-de-saison-retour-club.cjs');

const EVENTS = ['rien', 'refus-soi', 'declin-soi', 'annul-soi', 'expire-soi', 'declin-autre', 'annul-autre', 'signe-soi', 'signe-autre'];
const PROGRAMME = `(() => {
  const forcer = (id, oui) => { const c = S.clubs[id], w = worldClub(id);
    if (oui) { w.reputation = 5; w.coachConfidence = 0; c.cash = Math.max(c.cash, 1e8); w.debt = 0; } else c.cash = -1; };
  const autre = () => S.clubs.map(c => c.id).find(id => id !== S.__soi && managerMobilityOutlook(id)?.reason !== undefined && (typeof CDWorldCareer === 'undefined' || CDWorldCareer.leagueId(S, id) !== 'guest'));
  const candidater = (id, oui) => { forcer(id, oui); const avant = S.managerMobility.applications.length; if (!managerMobilityApply(id)) throw Error('candidature refusée ' + id); return S.managerMobility.applications.find(a => a.clubId === id && a.season === S.season); };
  const valider = (etape) => { try { validateManagerMobility(S); } catch (e) { throw Error(etape + ' : ' + e.message); } };
  function saison(evt, etape) {
    const m = S.managerMobility, soi = S.club, sansPasse = managerMobilitySansPasse();
    S.phase = 'ended'; S.live = null;
    let signe = null;
    if (evt === 'refus-soi') candidater(soi, false);
    else if (evt === 'declin-soi') managerMobilityDecline(candidater(soi, true).id);
    else if (evt === 'annul-soi') { const a = candidater(soi, true); managerMobilityAccept(a.id); managerMobilityCancel(); }
    else if (evt === 'expire-soi') candidater(soi, true);
    else if (evt === 'declin-autre') managerMobilityDecline(candidater(autre(), true).id);
    else if (evt === 'annul-autre') { const a = candidater(autre(), true); managerMobilityAccept(a.id); managerMobilityCancel(); }
    else if (evt === 'signe-soi' || evt === 'signe-autre') { const cible = evt === 'signe-soi' ? soi : autre(); const a = candidater(cible, true); if (!managerMobilityAccept(a.id)) throw Error('offre non acceptée'); signe = cible; }
    valider(etape + ' fin de saison');
    S.season++; S.phase = 'league'; S.round = 0;
    managerMobilityOnSeasonStart();
    valider(etape + ' saison suivante');
    if (signe !== null && S.national?.role?.club === false) {
      // Ce que fait reprendreClub côté moteur : le mandat devient « double » (club joué).
      S.national.role = { ...S.national.role, club: true, history: [...S.national.role.history, { club: false, nation: S.national.role.nation, since: '2026-08-01' }] };
      valider(etape + ' mandat double');
    }
    return { signe, sansPasse };
  }
  globalThis.__seq = (suite) => { const out = []; try { suite.forEach((evt, i) => { if (S.national.role.club === true && /soi|autre/.test(evt) && /soi/.test(evt)) return; out.push(saison(evt, i + 1 + ':' + evt)); }); } catch (e) { return { erreur: e.message, suite }; } return { ok: true }; };
})()`;

function etat() {
  if (process.env.CD_FIN_SAISON_SANS_PASSE) return fs.readFileSync(process.env.CD_FIN_SAISON_SANS_PASSE, 'utf8');
  return lire('selection');
}

// Tranche `numero` sur `total` : les suites d'indice ≡ numero − 1 (mod total) ; la réunion des tranches est la liste entière.
const TOTAL_SUITES = 9 * 9 * 9 + 6 * 2 * 5;
function lancer(numero, total) {
test('toutes les suites de candidatures passent la validation de sauvegarde, avec ou sans passé de club (tranche ' + numero + '/' + total + ')', { timeout: 3600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  const vm = e => jeu.bridge.vm.run(e);
  try {
    const model = jeu.regler(jeu.call('import', { text: etat() }));
    if (!vm('managerMobilityActive()')) jeu.call('manager_career_activate', { context: model.clubLife.managerCareer.context });
    assert.equal(vm('managerMobilitySansPasse()'), true);
    vm('S.__soi = S.club');
    vm(PROGRAMME);
    vm('globalThis.__depart = JSON.stringify(S)');
    const suites = [];
    if (!process.env.CD_SUITES_ECARTS) for (const a of EVENTS) for (const b of EVENTS) for (const c of EVENTS) suites.push([a, b, c]);
    // Écarts de 0 à 4 saisons sans rien entre un refus et une signature, avec le club de la partie ou un autre.
    for (const debut of ['refus-soi', 'declin-soi', 'annul-soi', 'expire-soi', 'declin-autre', 'annul-autre'])
      for (const signe of ['signe-soi', 'signe-autre'])
        for (let ecart = 0; ecart <= 4; ecart++) suites.push([debut, ...Array(ecart).fill('rien'), signe, 'rien', 'rien']);
    if (!process.env.CD_SUITES_ECARTS) assert.equal(suites.length, TOTAL_SUITES, 'liste complète des suites');
    const echecs = [];
    const miennes = process.env.CD_SUITES_ECARTS ? suites : suites.filter((_, i) => i % total === numero - 1);
    for (const suite of miennes) {
      vm('S = JSON.parse(__depart)');
      const r = JSON.parse(vm('JSON.stringify(__seq(' + JSON.stringify(suite) + '))'));
      if (!r.ok) echecs.push(r);
    }
    assert.deepEqual(echecs.slice(0, 5), [], echecs.length + ' suites sur ' + miennes.length + ' (tranche ' + numero + '/' + total + ') invalident la sauvegarde');
  } finally { jeu.fermer(); }
});
}
module.exports = { lancer };
