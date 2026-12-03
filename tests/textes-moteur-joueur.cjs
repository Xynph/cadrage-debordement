'use strict';

const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const Gabi = require('../native/engine/gabi-repliques.cjs');

let jeu, modele;
before(() => {
  jeu = ouvrir({ testVm: true });
  modele = creer(jeu);
  jeu.bridge.vm.run("nativeSystems.domain('clubMail').recevoir(S, CDWorldCareer.calendarToday(S))");
});
after(() => jeu?.fermer());

function courrier(type, f, vars) {
  // Variables déjà stockées dans la boîte d'une carrière, telles qu'avant la correction.
  const mail = { id: 'mail-1', type, f, vars, date: modele.meta.calendarToday, status: 'info', choice: null };
  return JSON.parse(jeu.bridge.vm.run(`(() => {
    const mails = S.clubMail.mails;
    try {
      S.clubMail.mails = [${JSON.stringify(mail)}];
      return JSON.stringify(nativeSystems.domain('clubMail').project().mails[0]);
    } finally { S.clubMail.mails = mails; }
  })()`));
}

function veille() {
  return { ...modele, meta: { ...modele.meta, calendarToday: '2026-09-11' },
    next: { id: 'match-veille', date: '2026-09-12', home: modele.club, away: { id: -1, name: 'Les Ormes' } },
    squad: modele.squad.map(p => ({ ...p, condition: 100, injury: 0 })) };
}

function joueur(modele, slot) {
  const id = modele.selection.slots.find(s => s.slot === slot).playerId;
  return modele.squad.find(p => p.id === id);
}

test('Gabi nomme les joueurs de la feuille quand le banc est concerné', () => {
  const m = veille();
  joueur(m, 15).condition = 60;
  const alerte = () => Gabi.candidats(m).find(r => r.genre === 'condition').texte;
  assert.match(alerte(), /^1 joueur de la feuille sous 70 % de condition demain/);
  joueur(m, 0).condition = 62;
  assert.match(alerte(), /^2 joueurs de la feuille sous 70 % de condition demain/);
  joueur(m, 15).condition = 100;
  assert.match(alerte(), /^1 titulaire sous 70 % de condition demain/);
});

test('Gabi indique de remplacer le seul blessé ou plusieurs blessés', () => {
  const m = veille();
  joueur(m, 0).injury = 1;
  const alerte = () => Gabi.candidats(m).find(r => r.genre === 'blesses').texte;
  assert.match(alerte(), /est blessé et figure sur ta feuille demain\. Il faut le remplacer\.$/);
  joueur(m, 1).injury = 2;
  assert.match(alerte(), /sont blessés et figurent sur ta feuille demain\. Il faut les remplacer\.$/);
});

test('Les deux courriers de chaque quota contractent seulement l’article du championnat', () => {
  const cas = [
    ['quota_retrait', 'le Top 14', 'du Top 14'],
    ['quota_prime', 'le Top 14', 'du Top 14'],
    ['quota_retrait', 'la Pro D2', 'de la Pro D2'],
    ['quota_amende', 'la Premiership', 'de la Premiership'],
    ['quota_prime', 'ton championnat', 'de ton championnat'],
  ];
  for (const [type, ligue, avecArticle] of cas) {
    for (const f of [0, 1]) {
      const { corps } = courrier(type, f, { ligue, feuilles: 26 });
      assert.ok(corps.includes(avecArticle), corps);
      assert.doesNotMatch(corps, /\bde le Top 14\b/);
    }
  }
});

test('Les deux courriers de chaque changement de propriétaire accordent les articles', () => {
  for (const [ancien, deAncien, aAncien, aNouveau] of [
    ['association', 'de l’association', 'à l’association', 'à une association'],
    ['groupe actionnaire', 'du groupe actionnaire', 'au groupe actionnaire', 'à un groupe actionnaire'],
  ]) {
    const rachat = courrier('proprietaire_arrivee', 0, { ancien }).corps;
    const reprise = courrier('proprietaire_arrivee', 1, { ancien }).corps;
    assert.ok(rachat.includes(`les parts ${deAncien}`), rachat);
    assert.ok(reprise.includes(`le club ${aAncien}`), reprise);
    for (const f of [0, 1]) {
      const { corps } = courrier('proprietaire_depart', f, { nouveau: ancien, raison: 'la descente' });
      assert.ok(corps.includes(`passe ${aNouveau}`), corps);
    }
  }
});

test('Le doublon accorde séparément les joueurs convoqués et les titulaires habituels', () => {
  for (const f of [0, 1]) {
    const faits = { jour: '12 sept.', adversaire: 'Les Ormes', postes: 'Centre', nations: 'leur sélection' };
    const singulier = courrier('doublon', f, { ...faits, n: 1, titulaires: 1, joueurs: 'Alex' });
    const pluriel = courrier('doublon', f, { ...faits, n: 3, titulaires: 1, joueurs: 'Alex, Sam et Léo' });
    const plusieursTitulaires = courrier('doublon', f, { ...faits, n: 3, titulaires: 2, joueurs: 'Alex, Sam et Léo' });
    assert.match(singulier.corps, /\b1 joueur\b/);
    assert.match(pluriel.corps, /\b3 joueurs\b/);
    if (f === 0) {
      assert.match(singulier.sujet, /\b1 international manque$/);
      assert.match(pluriel.sujet, /\b3 internationaux manquent$/);
      assert.match(singulier.corps, /Il rejoint sa sélection\./);
      assert.match(pluriel.corps, /Ils rejoignent leur sélection\./);
    } else {
      assert.match(singulier.corps, /\b1 joueur parti en sélection\b/);
      assert.match(pluriel.corps, /\b1 titulaire habituel\b/);
      assert.match(plusieursTitulaires.corps, /\b2 titulaires habituels\b/);
    }
  }
});
