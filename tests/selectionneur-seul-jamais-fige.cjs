'use strict';
// Sélectionneur sans club (22/12/2026) : rien de la gestion du club de fond ne lui est soumis. Un dilemme (« Le protégé du
// mécène », Angleterre, 17/08) ou un imprévu du club s'ouvrait quand même : réponses refusées (« réservée au manager d'un
// club »), « Continuer » retenu, carrière figée. Les dossiers vivent sans lui (réglés par défaut à l'échéance, rejeu
// identique) : jamais montrés, jamais d'arrêt. Une carrière déjà figée par un tel dossier repart donc aussi.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('dilemmes et imprévus du club de fond : jamais soumis, « Continuer » jamais retenu', { timeout: 1500000 }, () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, dilemmes: true, imprevus: true });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    const vm = jeu.bridge.vm;
    // Dossiers forcés : un dilemme dès que possible, un imprévu à chaque occasion du club de fond.
    vm.run('CDDilemmes.REGLES.plafonds.probaParJour=1;for(const t of ["gel","car","polemique"])CDImprevus.REGLES.frequences[t].parSaison=1000');
    const vus = { dilemmes: 0, imprevus: 0, ouverts: 0 };
    let surPlace = 0;
    for (let n = 0; n < 400 && model.meta.calendarToday < '2026-10-12'; n++) {
      const match = model.international.currentManagedFixture, fromDate = model.meta.calendarToday;
      const r = match && match.date === fromDate ? jeu.brut('national_play_match', { fromDate, fixtureId: match.id }) : jeu.brut('advance_until_event', { fromDate });
      assert.equal(r.ok, true, 'refus le ' + fromDate + ' : ' + r.error);
      model = r.model;
      surPlace = model.meta.calendarToday === fromDate ? surPlace + 1 : 0;
      assert.ok(surPlace < 8, 'carrière figée le ' + fromDate);
      vus.dilemmes = Math.max(vus.dilemmes, vm.run('(S.dilemmes?.dossiers||[]).length'));
      vus.imprevus = Math.max(vus.imprevus, vm.run('(S.imprevus?.dossiers||[]).length'));
      if (vm.run("!!CDDilemmes.ouvert(S)||(S.imprevus?.dossiers||[]).some(d=>d.etat==='alerte')")) vus.ouverts++;
      assert.deepEqual([model.clubLife?.dilemmes ?? null, model.clubLife?.imprevus ?? null], [null, null], 'rien de montré le ' + fromDate);
      assert.ok(!['dilemme', 'imprevu'].includes(model.meta.advanceUntilEvent?.stop?.kind), 'pas d’arrêt sur un dossier du club');
      for (const c of ['dilemme_decider', 'imprevu_decider']) assert.equal(jeu.brut(c, { id: 'x', choix: 'x' }).ok, false);
    }
    assert.ok(model.meta.calendarToday >= '2026-10-12', 'arrêté au ' + model.meta.calendarToday);
    // Le cas est bien celui qui figeait : des dossiers se sont ouverts dans le club de fond pendant ces semaines.
    assert.ok(vus.dilemmes >= 1 && vus.ouverts >= 1, 'un dilemme au moins s’est ouvert (' + JSON.stringify(vus) + ')');
    assert.ok(vus.imprevus >= 1, 'un imprévu au moins s’est ouvert (' + JSON.stringify(vus) + ')');
  } finally { jeu.fermer(); }
});
