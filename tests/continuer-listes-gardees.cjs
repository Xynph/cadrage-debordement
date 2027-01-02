'use strict';
// « Continuer » plus rapide (02/01/2027) : ce qui n'a pas pu changer n'est pas recalculé, et rien de montré ni d'enregistré ne change.
//   1. state-versions.cjs : valeur dérivée (suit un résultat, pas la date), santé des autres clubs à part, lecture interdite vérifiée.
//   2. Vraie carrière Monde : un jour ordinaire, la liste « Entre clubs » est reprise et vaut celle qu'un calcul complet donnerait.
//   3. Clic pressé (la réponse suivie aussitôt d'un autre appui) ou non : même carrière, même hasard, même sauvegarde.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { SOURCE } = require('../native/engine/state-versions.cjs');

test('Mémoire des écrans : recalcul seulement quand le résultat peut changer', () => {
  const c = vm.createContext({}), r = code => vm.runInContext(code, c);
  r('var S;' + SOURCE);
  const S = c.S = { club: 0, season: 1, clubs: [{ id: 0, players: [{ id: 'a', injury: 0 }] }, { id: 1, cash: 1, players: [{ id: 'b', injury: 0, rating: 5 }] }], worldMode: { day: 1, week: 1 } };
  const lire = (corps, verifier = false) => { r('nativeStateVersions.refresh([],' + verifier + ',[])'); return r('nativeStateVersions.memoText("x",s=>' + corps + ',JSON.stringify,{sansSante:true})') + '/' + r('nativeStateVersions.computed().x'); };
  const calcul = 's.clubs[1].players[0].rating+(nativeStateVersions.derive("ouverte",()=>S.worldMode.day>3)?100:0)';
  assert.equal(lire(calcul), '5/1');
  S.worldMode.day = 2; assert.equal(lire(calcul), '5/1', 'la date avance, la réponse est la même');
  S.clubs[1].players[0].injury = 3; S.clubs[1].players[0].commotion = { jour: 2 }; assert.equal(lire(calcul), '5/1', 'blessé ailleurs');
  S.worldMode.day = 4; assert.equal(lire(calcul), '105/2', 'la fenêtre s’ouvre');
  S.worldMode.day = 1; assert.equal(lire(calcul), '5/3', 'retour en arrière');
  S.clubs[1].players[0].rating = 6; assert.equal(lire(calcul), '6/4');
  S.clubs[1].cash = 2; assert.equal(lire(calcul), '6/5');
  S.clubs[0].players[0].injury = 1; assert.equal(lire(calcul), '6/5', 'notre club n’est pas lu');
  // Calcul club par club : un blessé ailleurs ne refait que les lignes de son club ; la santé d'un autre club y est interdite.
  S.clubs.push({ id: 2, players: [{ id: 'c', injury: 0, rating: 7 }] }); r('globalThis.faits=[]');
  const lignes = (extra = '0', verifier = false) => { r('nativeStateVersions.refresh([],' + verifier + ',[]);faits.length=0'); return r('nativeStateVersions.memoText("' + (verifier ? 'z' : 'y') + '",s=>s.clubs.flatMap((c,i)=>i===0?[]:nativeStateVersions.parClub("' + (verifier ? 'z' : 'y') + '",i,()=>{faits.push(i);return [c.players[0].rating-c.players[0].injury+s.season*0+(' + extra + ')];})))') + ' ' + r('faits.join()'); };
  assert.equal(lignes(), '[6,7] 1,2'.replace('6', String(6 - S.clubs[1].players[0].injury)));
  S.clubs[2].players[0].injury = 4; assert.equal(lignes(), '[3,3] 2', 'seul le club du blessé');
  S.worldMode.day = 5; assert.equal(lignes(), '[3,3] ', 'rien de lu n’a changé');
  S.season = 2; assert.equal(lignes(), '[3,3] 1,2', 'valeur commune changée : tout est refait');
  S.clubs[1].players[0].rating = 8; assert.equal(lignes(), '[5,3] 1', 'les autres clubs ne lisent pas cette note');
  assert.throws(() => lignes('s.clubs[3-i].players[0].injury', true), /indépendant de la santé/, 'santé d’un autre club lue');
  c.S = JSON.parse(JSON.stringify(S)); assert.match(lire(calcul), /^108\//, 'carrière relue');
  c.S.clubs[1].players[0].injury = 9;
  assert.throws(() => lire('s.clubs[1].players[0].injury', true), /indépendant de la santé|périmée/, 'lecture interdite vue par la vérification');
});

test('Jour ordinaire : « Entre clubs » repris, identique à un calcul complet ; clic pressé ou non, même carrière', { timeout: 840000 }, () => {
  const ouvrir = () => M.ouvrir({ testVm: true, partieJoueur: true, deferredCommits: true, journal: true, seed: 7 });
  const calme = ouvrir(), presse = ouvrir(), vmDe = (j, code) => j.bridge.vm.run(code);
  let repris = 0, jours = 0;
  const jouer = (jeu, apres) => {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs' })); const dates = [];
    for (let n = 0, matchs = 0; n < 60 && matchs < 2 && dates.length < 26; n++) {
      m = jeu.regler(m);
      if (m.meta.calendarCadence?.matchReady && m.next) {
        if (m.next.competitionId === 'amical') { m = jeu.call('advance_day', { fromDate: m.meta.calendarToday }); continue; }
        m = M.jouerLeMatch(jeu, m); matchs++; continue;
      }
      const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, stops: { messages: 'importants', blessures: 'titulaires', courrier: true, dejaLu: true } });
      m = r.ok ? r.model : jeu.call('advance_day', { fromDate: m.meta.calendarToday });
      dates.push(m.meta.calendarToday); apres(jeu, m);
    }
    jeu.bridge.flush();
    return { dates, graine: jeu.bridge.vm.seed(), S: vmDe(jeu, 'JSON.stringify(S)'), sauvegarde: jeu.call('export', {}).meta.exportText.length };
  };
  try {
    const a = jouer(calme, (jeu, m) => {
      const etat = vmDe(jeu, 'nativeSystems.memoStats().interclubMarket'); jours++;
      // Reprise telle quelle, ou refaite seulement pour les clubs dont un joueur vient de se blesser ou de revenir.
      if (etat === 'repris' || etat === 'périmé:clubs~sante') repris++;
      const champs = 'x=>[x.id,x.clubId,x.fee,x.salary,x.clause??null,x.available,x.reason,x.releaseReason,x.preContract?.salary??null,x.forme??null]';
      const garde = JSON.parse(JSON.stringify(m.clubLife.interclubMarket.candidates.map(eval(champs)))), frais = JSON.parse(vmDe(jeu, "JSON.stringify(nativeSystems.domain('interclubMarket').project().candidates.map(" + champs + '))'));
      assert.deepEqual(garde, frais, 'liste du ' + m.meta.calendarToday + ' (' + etat + ')');
      jeu.bridge.flush();
      assert.equal(vmDe(jeu, 'JSON.stringify(S)===nativeSaveSections.whole'), true, 'carrière sérialisée après la réponse');
    });
    const b = jouer(presse, () => {});
    assert.ok(repris >= 4, 'liste reprise les jours ordinaires : ' + repris + ' sur ' + jours);
    assert.deepEqual(a.dates, b.dates); assert.equal(a.graine, b.graine, 'même hasard'); assert.equal(a.S, b.S, 'même carrière');
  } finally { calme.fermer(); presse.fermer(); }
});
