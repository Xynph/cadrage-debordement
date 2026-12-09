'use strict';
// Courrier de fin de championnat (club-mail.cjs) : carrière Monde jouée jour par jour (chemin du jeu : une commande,
// puis l'observation du courrier). La finale est simulée en posant le champion : jouer une saison jour par jour serait
// trop long ; la photographie d'une vraie fin de saison est vérifiée par tests/season-recap.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Courrier de fin de championnat : une fois, jamais après coup, rien pour un ancien journal', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ testVm: true, seed: 12345 });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const nombre = () => run('(S.clubMail?.mails||[]).filter(m=>m.type==="bilan_championnat").length');
  const arme = () => run('S.clubMail?.memo?.bilanArme??null');
  // Même observation que celle qui suit chaque commande du jeu.
  const observer = () => run("nativeSystems.domain('clubMail').observe();''");
  const champion = v => run(`S.worldMode.leagues[CDWorldCareer.leagueId(S)].champion=${v};''`);
  try {
    const jour = () => { m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })); };
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    for (let i = 0; i < 12 && arme() === null; i++) m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
    assert.equal(arme(), 1, 'championnat vu sans champion : courrier armé');
    assert.equal(nombre(), 0);
    champion(102);
    jour();
    assert.equal(nombre(), 1, 'un courrier à la fin du championnat');
    const courrier = m.clubLife.clubMail.mails.find(x => x.type === 'bilan_championnat');
    assert.equal(courrier.bilan.champion.id, 102);
    assert.ok(courrier.bilan.nous.rang >= 1 && courrier.bilan.nous.clubs > 1);
    assert.ok(courrier.sujet && !/\{/.test(courrier.corps), courrier.corps);
    observer();
    assert.equal(nombre(), 1, 'jamais deux fois');
    // Championnat déjà terminé quand la règle arrive (courrier jamais armé) : rien après coup.
    run('S.clubMail.mails=S.clubMail.mails.filter(x=>x.type!=="bilan_championnat");for(const k of Object.keys(S.clubMail.sent))if(k.startsWith("bilan_championnat"))delete S.clubMail.sent[k];delete S.clubMail.memo.bilanArme;\'\'');
    observer();
    assert.equal(nombre(), 0, 'aucun courrier rétroactif');
    // Journée d'un journal d'avant la règle : ni mémoire ni courrier.
    champion('null');
    run('globalThis.nativeAncienBilanCourrier=true;\'\'');
    run("nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));''");
    assert.equal(arme(), null, 'ancien journal : rien d’écrit');
    run('delete globalThis.nativeAncienBilanCourrier;\'\'');
  } finally { jeu.fermer(); }
});
