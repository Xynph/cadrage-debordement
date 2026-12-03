'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const createNativeInternational = require('../native/engine/international-native.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : reprendre les courriers de convocation et de retour des Lions', async t => {
  const jeu = ouvrir({ testVm: true, leanModel: true, internationalCareer: false });
  try {
    creer(jeu);
    const { ctx, run } = jeu.bridge.vm;
    const joueur = run('S.clubs[S.club].players.find(p => p.fam >= 4 && !p.injury && !p.suspension).id');
    // On place le calendrier international à la veille du départ, sans simuler trois saisons de club.
    let date = '2029-07-07';
    const lireMoteur = source => source === 'CDWorldCareer.calendarToday(S)' ? date : run(source);
    const faits = { nations: {}, players: { [joueur]: { seniorNation: 'ENG' } } };
    const creerInternational = () => createNativeInternational(lireMoteur, ctx, faits, true);
    const international = creerInternational();
    international.initialize(4242);
    international.advance(date);
    date = '2029-07-08';

    const profilDepart = international.read();
    const convocations = profilDepart.mail.filter(mail => mail.kind === 'international_release');
    assert.deepEqual(convocations.map(mail => [mail.nation, mail.date, mail.action, mail.players]),
      [['BIL', date, 'international', [joueur]]]);
    const camp = profilDepart.career.callups.find(row => row.nation === 'BIL' && row.playerIds.includes(joueur));
    assert.ok(camp);
    const lendemain = jour => new Date(Date.parse(jour) + 86400000).toISOString().slice(0, 10);
    while (date <= camp.through) {
      international.advance(date);
      date = lendemain(date);
    }
    const profilRetour = international.read();
    const retours = profilRetour.mail.filter(mail => mail.kind === 'international_return');
    assert.deepEqual(retours.map(mail => [mail.nation, mail.date, mail.action, mail.players]),
      [['BIL', date, 'international', [joueur]]]);

    function reprendre(profil) {
      date = profil.career.date;
      ctx.profilLions = JSON.stringify(profil);
      run('S.national=JSON.parse(profilLions);delete globalThis.profilLions');
      const repris = creerInternational();
      repris.initialize(4242);
      return repris.read();
    }

    await t.test('reprendre au départ et conserver le courrier', () => {
      assert.deepEqual(reprendre(profilDepart), profilDepart);
    });

    await t.test('reprendre au retour et conserver le courrier de retour', () => {
      // Isole le retour pour que cette reprise ne puisse pas échouer à cause du courrier de départ.
      const sansConvocation = { ...profilRetour, mail: profilRetour.mail.filter(mail => mail.id !== convocations[0].id) };
      assert.deepEqual(reprendre(sansConvocation), sansConvocation);
    });

    await t.test('refuser une nation inconnue et réserver BIL aux courriers du club', () => {
      for (const [profil, courrier] of [[profilDepart, convocations[0]], [profilRetour, retours[0]]]) {
        const autres = profil.mail.filter(mail => mail.nation !== 'BIL');
        assert.throws(() => reprendre({ ...profil, mail: [...autres, { ...courrier, nation: 'ZZZ' }] }),
          /Profil international invalide/);
      }
      const offre = { ...convocations[0], kind: 'international_job', action: 'national_job' };
      const autres = profilDepart.mail.filter(mail => mail.id !== offre.id);
      assert.throws(() => reprendre({ ...profilDepart, mail: [...autres, offre] }), /Profil international invalide/);
    });
  } finally {
    jeu.fermer();
  }
});
