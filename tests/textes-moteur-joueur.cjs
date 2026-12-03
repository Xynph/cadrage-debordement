'use strict';

const assert = require('node:assert/strict');
const { after, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const Gabi = require('../native/engine/gabi-repliques.cjs');

let jeu, modele;
before(() => {
  jeu = ouvrir({ testVm: true });
  modele = creer(jeu, 0);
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
  const [un, trois, deuxTitulaires] = JSON.parse(jeu.bridge.vm.run(`(() => {
    const fixture = S.worldMode.fixtures.find(f => f.phase === 'league' && (f.homeId === S.club || f.awayId === S.club));
    const candidats = S.clubs[S.club].players.filter(p => !p.injury && nativeFacts.eligible(p.id, 'FRA'));
    const ancien = S.national.career.callups;
    const doublons = nativeSystems.domain('doublons');
    const impact = joueurs => {
      S.national.career.callups = [{ nation: 'FRA', competitionId: 'nations-championship-2026',
        from: fixture.date, through: fixture.date, playerIds: joueurs.map(p => p.id) }];
      return doublons.impact(S, fixture);
    };
    try {
      const titulaires = candidats.filter(p => impact([p])?.titulaires === 1);
      const autres = candidats.filter(p => !titulaires.includes(p));
      return JSON.stringify([impact(titulaires.slice(0, 1)),
        impact([...titulaires.slice(0, 1), ...autres.slice(0, 2)]),
        impact([...titulaires.slice(0, 2), ...autres.slice(0, 1)])]);
    } finally { S.national.career.callups = ancien; }
  })()`));
  assert.deepEqual([un, trois, deuxTitulaires].map(faits => faits && [faits.n, faits.titulaires, faits.nations]),
    [[1, 1, 'France'], [3, 1, 'France'], [3, 2, 'France']]);
  for (const f of [0, 1]) {
    const singulier = courrier('doublon', f, un);
    const pluriel = courrier('doublon', f, trois);
    const plusieursTitulaires = courrier('doublon', f, deuxTitulaires);
    assert.match(singulier.corps, /\b1 joueur\b/);
    assert.match(pluriel.corps, /\b3 joueurs\b/);
    if (f === 0) {
      assert.match(singulier.sujet, /\b1 international manque$/);
      assert.match(pluriel.sujet, /\b3 internationaux manquent$/);
      assert.match(singulier.corps, /Il part en sélection \(France\)\./);
      assert.match(pluriel.corps, /Ils partent en sélection \(France\)\./);
    } else {
      assert.match(singulier.corps, /\b1 joueur parti en sélection\b/);
      assert.match(pluriel.corps, /\b1 titulaire habituel\b/);
      assert.match(plusieursTitulaires.corps, /\b2 titulaires habituels\b/);
    }
  }
});

test('Un retrait JIFF déjà reçu accorde le nombre de points dans les deux formulations', () => {
  for (const f of [0, 1]) {
    const faits = { ligue: 'le Top 14', objectif: 16, moyenne: '15,8', feuilles: 26 };
    assert.match(courrier('quota_retrait', f, { ...faits, points: 1 }).corps, /\b1 point (?:de pénalité|cette saison)/);
    assert.match(courrier('quota_retrait', f, { ...faits, points: 2 }).corps, /\b2 points (?:de pénalité|cette saison)/);
  }
});

test('Les anciens courriers accordent leurs décomptes au rendu', () => {
  const cas = [
    ['kine_bilan', 0, { n: 1 }, /1 absent\n/],
    ['kine_bilan', 0, { n: 5, liste: 'Alex et 1 autre(s)' }, /5 absents\n.*Alex et 1 autre\./],
    ['blessure', 0, { infirmerie: 'Alex et 2 autre(s)' }, /Alex et 2 autres\./],
    ['tests_physiques', 0, { chargés: 1 }, /1 joueur au-dessus/],
    ['tests_physiques', 1, { chargés: 0 }, /0 joueur chargé\./],
    ['tests_physiques', 1, { chargés: 2 }, /2 joueurs chargés\./],
    ['recruteur', 0, { n: 1 }, /1 profil\n.*1 profil observé/],
    ['recruteur', 1, { n: 2 }, /2 profils au total/],
    ['contrats', 0, { n: 1 }, /1 contrat à échéance\n.*1 contrat arrive/],
    ['contrats', 1, { n: 7, liste: 'Alex et 2 autre(s)' }, /Alex et 2 autres\./],
    ['sponsor', 0, { bilan: '1 victoire(s) sur les 4 derniers matchs' }, /\(1 victoire sur les 4 derniers matchs\)/],
    ['sponsor', 1, { bilan: '2 victoire(s) sur les 4 derniers matchs' }, /après 2 victoires sur les 4 derniers matchs/],
    ['surcharge', 0, { minutes: 1 }, /1 minute cette saison/],
    ['temps_de_jeu', 1, { minutes: 0 }, /0 minute depuis la reprise/],
    ['entraineur_avants', 0, { melees: 1, melees_total: 4, touches: 2, touches_total: 7 }, /1 mêlée gagnée sur 4, 2 touches sur 7/],
    ['rapport_centre', 0, { n: 1, liste: 'Alex' }, /1 jeune entre[^\n]*\n\nLe plus prometteur : Alex\. Il s’entraîne bien et commence/],
    ['rapport_centre', 1, { n: 2 }, /2 jeunes à l'entraînement/],
    ['ds_staff', 0, { resume: 'Note.\n\n1 signature n’ont pas pu se faire, faute de moyens.' }, /1 signature n’a pas pu se faire/],
    ['pret_actionnaire', 1, { saisons: 1 }, /pendant 1 saison\./],
    ['quota_amende', 0, { moyenne: '1,5' }, /1,5 joueur sélectionnable/],
    ['quota_prime', 0, { feuilles: 1 }, /sur 1 journée\b/],
  ];
  for (const [type, f, vars, attendu] of cas) {
    const { sujet, corps } = courrier(type, f, vars);
    const texte = `${sujet}\n${corps}`;
    assert.match(texte, attendu, `${type}/${f} : ${texte}`);
    assert.doesNotMatch(texte, /\(s\)/, `${type}/${f} : ${texte}`);
  }
});

test('Gabi nomme les contrats qui expirent et accorde leur nombre', () => {
  const m = { ...modele, squad: [
    { id: 'albert', name: 'Albert', rating: 90, contractEnd: modele.meta.season },
    { id: 'ben', name: 'Benoît', rating: 80, contractEnd: modele.meta.season },
    { id: 'cam', name: 'Camille', rating: 70, contractEnd: modele.meta.season },
    { id: 'dan', name: 'Daniel', rating: 60, contractEnd: modele.meta.season },
  ] };
  const texte = n => Gabi.candidats({ ...m, squad: m.squad.slice(0, n) }).find(r => r.genre === 'contrat').texte;
  assert.equal(texte(1), 'Albert (90) : son contrat expire en fin de saison. Prolonge avant qu’il n’écoute ailleurs.');
  assert.equal(texte(2), 'Albert (90) et Benoît (80) : leurs contrats expirent en fin de saison. Prolonge avant qu’ils n’écoutent ailleurs.');
  assert.equal(texte(3), 'Albert (90) et Benoît (80) : leurs contrats expirent en fin de saison, comme 1 autre contrat. Prolonge avant qu’ils n’écoutent ailleurs.');
  assert.equal(texte(4), 'Albert (90) et Benoît (80) : leurs contrats expirent en fin de saison, comme 2 autres contrats. Prolonge avant qu’ils n’écoutent ailleurs.');
});
