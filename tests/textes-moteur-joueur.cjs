'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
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

test('Les deux formulations de chaque quota accordent le nom public du championnat', () => {
  const cas = [
    ['quota_retrait', 'le Top 14', 'de l’Élite française'],
    ['quota_prime', 'le Top 14', 'de l’Élite française'],
    ['quota_retrait', 'la Pro D2', 'de la Division d’accession française'],
    ['quota_amende', 'la Premiership', 'de l’Élite anglaise'],
    ['quota_prime', 'ton championnat', 'de ton championnat'],
  ];
  for (const [type, ligue, avecArticle] of cas) {
    for (const f of [0, 1]) {
      const { corps } = courrier(type, f, { ligue, feuilles: 26 });
      assert.ok(corps.includes(avecArticle), corps);
      assert.doesNotMatch(corps, /\b(?:Top 14|Pro D2|Premiership)\b/);
    }
  }
  const accession = modele.leagues.find(ligue => ligue.id === 'accession').name;
  assert.ok(courrier('quota_retrait', 0, { ligue_id: 'accession', ligue: 'le Top 14' }).corps.includes('de la ' + accession));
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

test('Un rachat enregistré sans ancien propriétaire annonce le rachat dans les deux formulations', () => {
  assert.match(courrier('proprietaire_arrivee', 0, {}).corps, /J'ai racheté les parts et je compte investir/);
  assert.match(courrier('proprietaire_arrivee', 1, {}).corps, /je rachète le club\. À partir d'aujourd'hui/);
});

test('Une amende EQP enregistrée sans moyenne explique la sanction dans les deux formulations', () => {
  const faits = { ligue: 'la Premiership', objectif: 15, feuilles: 26, montant: '50 000 €' };
  const saison = courrier('quota_amende', 0, faits).corps;
  const bilan = courrier('quota_amende', 1, faits).corps;
  assert.match(saison, /Sur la saison de l’Élite anglaise, le quota de joueurs sélectionnables pour l'Angleterre n'a pas été atteint\. La ligue nous inflige une amende de 50 000 €/);
  assert.match(bilan, /Le quota de joueurs qualifiés de l’Élite anglaise n'a pas été atteint sur 26 journées\. Amende : 50 000 €/);
  assert.match(courrier('quota_amende', 1, { ...faits, feuilles: undefined }).corps, /Le quota de joueurs qualifiés de l’Élite anglaise n'a pas été atteint\. Amende : 50 000 €/);
  for (const [moyenne, joueurs] of [[0, 'joueur sélectionnable'], ['1,5', 'joueur sélectionnable'], ['2,5', 'joueurs sélectionnables']]) {
    const avecMoyenne = { ...faits, moyenne };
    assert.ok(courrier('quota_amende', 0, avecMoyenne).corps.includes(`ont compté ${moyenne} ${joueurs} pour l'Angleterre`));
    assert.ok(courrier('quota_amende', 1, avecMoyenne).corps.includes(`La moyenne de ${moyenne} joueurs qualifiés par feuille`));
  }
});

test('Un doublon sans titulaire habituel absent omet ce complément dans les deux formulations', () => {
  const faits = { n: 3, titulaires: 0, jour: 'samedi', adversaire: 'Les Ormes',
    joueurs: 'Alex, Benoît, Camille', postes: 'troisième ligne', nations: 'France' };
  const annonce = courrier('doublon', 0, faits).corps;
  const bilan = courrier('doublon', 1, faits).corps;
  assert.match(annonce, /3 joueurs \(Alex, Benoît, Camille\)\. Postes touchés : troisième ligne\./);
  assert.match(bilan, /3 joueurs partis en sélection \(Alex, Benoît, Camille\)\. Ça touche surtout : troisième ligne\./);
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

test('La Réception affiche l’objet du moteur sans repasser le nom par l’accord des libellés', () => {
  const sujet = courrier('doublon', 0, { n: 1, adversaire: 'Sporting (s)' }).sujet;
  assert.equal(sujet, 'Doublon face à Sporting (s) : 1 international manque');
  // Le moteur est testé ci-dessus. Ces contrôles suivent le branchement GDScript sans lancer Godot.
  const lire = fichier => fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08', fichier), 'utf8');
  const liste = lire('reception_liste.gd');
  assert.match(liste, /var objet_deja_accorde := message\.has\("club_mail"\) or message\.has\("pack_subject"\)/);
  assert.match(liste, /var title := D\.text\(row, 36, 72, "" if objet_deja_accorde else subject,[^\r\n]*\r?\n\tif objet_deja_accorde:\r?\n\t\ttitle\.text = subject\r?\n\t\ttitle\.tooltip_text = subject/);
  assert.match(lire('reception_lettre.gd'), /C\.wrap\("" if objet_moteur else subject\.to_upper\(\), 42[^\r\n]*\r?\n\tif objet_moteur:\r?\n\t\ttitle\.text = subject\r?\n\t\ttitle\.uppercase = true/);
  assert.match(lire('reception_coupure_infirmerie.gd'), /var headline := C\.wrap\("", 54[^\r\n]*\r?\n\theadline\.text = str\(mail\.get\("sujet", message\.get\("subject", ""\)\)\)/);
});

test('La Réception reprend les noms du pack sans changer les courriers sauvegardés', () => {
  const vm = jeu.bridge.vm;
  const date = modele.meta.calendarToday;
  const adverse = modele.meta.champCatalogue.find(club => club.id !== modele.club.id);
  const quota = { id: 'mail-702', type: 'quota_amende', f: 1, vars: { ligue: 'la Premiership', feuilles: 26 },
    date, status: 'classe', choice: null, player: null };
  const doublon = { ...quota, id: 'mail-701', type: 'doublon', f: 0, vars: { n: 1, adversaire: adverse.name } };
  const digest = 'a'.repeat(64);
  const id = 'textes-reception-' + digest;
  const nomLigue = 'Ligue des Collines (s)';
  const dossier = path.join(vm.run('nativeDataDirectory'), 'packs', id);
  fs.mkdirSync(dossier, { recursive: true });
  fs.writeFileSync(path.join(dossier, 'manifest.json'), JSON.stringify({
    meta: { id, digest, databaseId: modele.meta.database.id, name: 'Pack de test', venueMediaVersion: 1, competitionIdentityVersion: 1 },
    clubs: { [adverse.id]: { name: 'Sporting (s)' } }, players: {}, competitions: { prem: { name: nomLigue } },
  }));
  vm.run(`S.clubMail.seq = 702; S.clubMail.mails = ${JSON.stringify([doublon, quota])}`);
  const boite = vm.run('JSON.stringify(S.clubMail)');
  const m = jeu.call('pack_select', { id, scope: 'career', mode: 'world-champ' });
  assert.equal(vm.run('JSON.stringify(S.clubMail)'), boite);
  assert.equal(m.leagues.find(ligue => ligue.id === 'prem').name, nomLigue);
  const mails = m.clubLife.clubMail.mails;
  assert.equal(mails.find(mail => mail.id === doublon.id).sujet, 'Doublon face à Sporting (s) : 1 international manque');
  const amende = mails.find(mail => mail.id === quota.id);
  assert.equal(amende.status, 'classe');
  assert.ok(amende.corps.includes(`Le quota de joueurs qualifiés de la ${nomLigue} n'a pas été atteint sur 26 journées`), amende.corps);
});
