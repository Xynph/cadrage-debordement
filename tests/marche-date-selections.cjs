'use strict';
// « Continuer » plus rapide dès la deuxième saison (28/12/2026) : la date de la carrière internationale avance chaque jour ;
// elle ne fait plus recalculer les listes du marché, qui ne lisent que les convocations (state-versions.cjs, section
// « national » suivie clé par clé). Une convocation changée, une section retirée ou remise les périme toujours.
// `verifyMemo` : chaque liste reprise est aussi recalculée et comparée ; un écart fait échouer la lecture. Mode Monde uniquement.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const LISTES = ['interclubMarket', 'managerCareer', 'regenScouting'];

test('date des sélections : listes du marché reprises ; convocation changée : listes refaites', { timeout: 300000 }, () => {
  const jeu = ouvrir({ testVm: true, partieJoueur: true, seed: 7, verifyMemo: true, verifyProjection: true });
  try {
    const run = src => jeu.bridge.vm.run(src);
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' }));
    const lire = () => { jeu.call('snapshot'); const s = JSON.parse(run('JSON.stringify(nativeSystems.memoStats())')); return LISTES.map(k => s[k]); };
    lire();
    assert.deepEqual(lire(), LISTES.map(() => 'repris'), 'carrière inchangée : listes reprises');

    // Jour suivant côté sélections (deuxième saison, avant-saison) : seule la date change.
    run('globalThis.__date=S.national.career.date;S.national.career.date=new Date(Date.parse(__date)+86400000).toISOString().slice(0,10);0');
    assert.deepEqual(lire(), LISTES.map(() => 'repris'), 'date des sélections changée : listes reprises');
    run('S.national.career.date=__date;0');

    // Convocation : le joueur convoqué demande autre chose (nego-donnant.cjs, selectionnable) ; la liste entre clubs est refaite.
    run(`globalThis.__camps=S.national.career.callups;S.national.career.callups=[...__camps,{...(__camps[0]||{competitionId:'essai',nation:'FRA',from:'2026-11-01',through:'2026-11-29'}),playerIds:[S.clubs.find(c=>c.id!==S.club).players[0].id]}];0`);
    assert.match(lire()[0], /^périmé:.*national~\.career\.callups/, 'convocation changée : liste refaite');
    run('S.national.career.callups=__camps;0');
    lire();

    // Clé ajoutée puis retirée dans la carrière internationale, puis section absente : jamais une ancienne lecture gardée.
    run('globalThis.__national=S.national;delete S.national;0');
    assert.match(lire()[0], /^périmé:.*national/, 'section retirée : liste refaite');
    run('S.national=__national;0');
    assert.match(lire()[0], /^périmé:.*national/, 'section remise : liste refaite');
  } finally { jeu.fermer(); }
});
