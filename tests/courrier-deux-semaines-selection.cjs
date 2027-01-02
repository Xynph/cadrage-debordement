'use strict';
// Deux semaines de courrier (tests/courrier-deux-semaines.cjs), sélectionneur sans club : fichier à part, suites jouées séparément.
const test = require('node:test'), assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');
const moins = (d, n) => new Date(Date.parse(d) - n * 864e5).toISOString().slice(0, 10);
const boite = run => JSON.parse(run('JSON.stringify(S.clubMail)'));

test('Sélectionneur sans club : deux semaines de courrier de sélection, l’étoile garde le sien', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ testVm: true, partieJoueur: true }), run = s => jeu.bridge.vm.run(s);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, nationalRole: 'nation', nation: 'ENG' })), etoile = null, vus = 0;
    m = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    for (let n = 0; n < 26; n++) {
      const courrier = JSON.parse(run('JSON.stringify(S.national.mail)')); vus = Math.max(vus, courrier.length);
      if (!etoile && courrier.length) { etoile = courrier[0]; jeu.call('club_mail_etoile', { id: etoile.id, etoile: true }); }
      const fromDate = m.meta.calendarToday, match = m.international.currentManagedFixture;
      m = match && match.date === fromDate ? jeu.call('national_play_match', { fromDate, fixtureId: match.id }) : jeu.regler(jeu.call('advance_day', { fromDate }));
      assert.doesNotThrow(() => run('validateCareer(S)'));
    }
    const jour = m.meta.calendarToday, attente = new Set(JSON.parse(run('JSON.stringify(S.national.offersAnnounced??[])')).filter(o => !o.accepted).map(o => 'national-offer/' + (o.key ?? o)));
    assert.ok(etoile && vus, 'des courriers de sélection');
    assert.ok(jour > moins(etoile.date, -15), 'plus de deux semaines jouées : ' + etoile.date + ' -> ' + jour);
    for (const x of JSON.parse(run('JSON.stringify(S.national.mail)'))) assert.ok(x.date >= moins(jour, 14) || attente.has(x.id), x.id + ' du ' + x.date);
    assert.equal(boite(run).selections[0].id, etoile.id);
  } finally { jeu.fermer(); }
});
