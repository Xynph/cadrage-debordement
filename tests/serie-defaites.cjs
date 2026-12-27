'use strict';
// Série de défaites (décision de Léo, 27/12/2026, marque serieDefaites) : dès deux défaites de suite, le mot du capitaine
// prend un ton grave ; dès trois, Gabi ne conseille plus gâteau ni sortie (le manager garde les deux choix). La règle du
// moral ne change pas. Carrière Monde ; les matchs sont posés dans S.history, puis le courrier est reçu comme en jeu.
// Sans la marque (ancien journal) : mot et conseil d'avant.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');

const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const mercredi = iso => { let d = iso; while (new Date(d + 'T00:00:00Z').getUTCDay() !== 3) d = plus(d, 1); return d; };

// Carrière avec `defaites` défaites après une victoire, puis le courrier d'un mercredi.
function partie(defaites, fn, ancien = false) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  const vm = code => jeu.bridge.vm.run(code), json = code => JSON.parse(vm('JSON.stringify(' + code + ')'));
  try {
    M.creer(jeu);
    const c = json(`({jour:CDWorldCareer.calendarToday(S),adv:(S.worldMode.leagues[CDWorldCareer.leagueId(S)].members||[]).map(Number).filter(x=>x!==S.club)})`);
    const jour = mercredi(plus(c.jour, 14));
    vm(`nativeSystems.domain('clubMail').recevoir(S,'${plus(jour, -40)}')`);
    [true, ...Array(defaites).fill(false)].forEach((gagne, i, l) => vm(`S.history.push({pair:[S.club,${c.adv[i % c.adv.length]}],score:${gagne ? '[30,10]' : '[10,30]'},tries:[0,0],stats:[{},{}],
      fixtureId:'serie-${i}',competitionId:'elite',leagueId:'elite',season:S.season,round:${i + 1},week:${i + 1},date:'${plus(jour, -7 * (l.length - i))}',phase:'league'})`));
    vm(`S.morale=89;S.clubMail.mails=[];S.clubMail.sent={};S.clubMail.memo.lastType={};S.courrierSansLimite={version:2};globalThis.nativeAncienSerieDefaites=${ancien};nativeSystems.domain('clubMail').recevoir(S,'${jour}')`);
    const mail = type => json(`nativeSystems.domain('clubMail').project().mails.find(m=>m.type==='${type}')||null`);
    const conseil = (type, choix) => vm(`(()=>{const m={type:'${type}',status:'nouveau',vars:{},player:S.clubs[S.club].players[0].id};
      return nativeSystems.domain('clubMail').adjoint({...S,morale:40,clubMail:{mails:[{...m,id:'x'}]}},'x',r=>${choix || 'false'})})()`);
    return fn({ vm, json, mail, conseil });
  } finally { vm('delete globalThis.nativeAncienSerieDefaites'); jeu.fermer(); }
}

const GRAVE = /défaite|ne rigole plus/i;

test('Une seule défaite : le mot du capitaine reste celui du moral, la sortie reste conseillée', () => partie(1, ({ mail, conseil }) => {
  const m = mail('moral_groupe');
  assert.ok(m, 'le capitaine écrit le mercredi');
  assert.match(m.corps, /rigole à la muscu|au beau fixe|une vraie envie/);
  assert.equal(conseil('moral_groupe'), 'sortie');
  assert.equal(conseil('anniversaire'), 'feter');
}));

test('Deux défaites de suite : ton grave, sans proposer de sortie ; Gabi la conseille encore', () => partie(2, ({ mail, conseil }) => {
  const m = mail('moral_groupe');
  assert.match(m.sujet + ' ' + m.corps, GRAVE);
  assert.doesNotMatch(m.corps, /rigole à la muscu|au beau fixe|une vraie envie|sortie|\/100|\{/);
  assert.equal(conseil('moral_groupe'), 'sortie');
}));

test('Trois défaites de suite : Gabi ne conseille plus gâteau ni sortie, le manager garde les choix', () => partie(3, ({ mail, conseil, json, vm }) => {
  assert.match(mail('moral_groupe').corps, /[Tt]rois|3/);
  assert.equal(conseil('moral_groupe'), 'reunir');
  assert.equal(conseil('anniversaire'), 'rien');
  assert.ok(mail('moral_groupe').reponses.some(r => r.id === 'sortie'), 'la sortie reste un choix');
  assert.notEqual(mail('moral_groupe').adjoint, 'sortie');
  assert.equal(json('S.morale'), 89, 'la règle du moral ne bouge pas');
}));

test('Sans la marque (ancien journal) : mot et conseils d’avant', () => partie(3, ({ mail, conseil }) => {
  assert.match(mail('moral_groupe').corps, /rigole à la muscu|au beau fixe|une vraie envie/);
  assert.equal(conseil('moral_groupe'), 'sortie');
  assert.equal(conseil('anniversaire'), 'feter');
}, true));

test('Données : trois textes graves, aucun ne propose de sortie ni ne donne un moral chiffré', () => {
  const t = DATA.types.moral_groupe.formulations.filter(x => x.motif === 'defaites');
  assert.equal(t.length, 3);
  for (const x of t) assert.doesNotMatch(x.sujet + x.corps, /sortie|gâteau|fête|\/100|\{moral\}/i);
});
