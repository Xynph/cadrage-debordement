'use strict';
// Le début de partie se dit d'une seule voix (marque de journal `debutCoherent`, 02/01/2027), carrière Monde :
// objectif du choix du club égal à celui que la direction juge, trois visages différents, lettre d'arrivée sans « 1
// premiers », première lettre de l'ancien coéquipier dès le premier jour.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const fiche = { genre: 'h', prenom: 'Bastien', nom: 'Orvalle', naissance: '1981-03-14', nation: 'FRA', visage: { type: 'banque', id: 'manager-h15' },
  passe: 'pro', poste: 5, diplome: 'confirme', rugby: 'equilibre', caractere: 'calme', clubCoeur: null };
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')') ?? 'null');
const CLUB = 91;

test('Choix du club : l’objectif annoncé est celui de la carrière ; trois visages différents', () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, savePolicy: 'mois' });
  try {
    const catalogue = jeu.call('snapshot').meta.champCatalogue.filter(c => c.playable);
    assert.ok(catalogue.every(c => Number.isInteger(c.attente) && c.attente >= 1), 'chaque club jouable a son attente');
    for (const club of [CLUB, 29, 1]) {
      const faces = jeu.call('club_preview', { club }).meta.clubPreview.faces;
      const ids = [faces.best, faces.leader, faces.prospect].map(f => f.id ?? f.name);
      assert.equal(new Set(ids).size, 3, 'club ' + club + ' : ' + ids.join(', '));
    }
    const attendu = catalogue.find(c => c.id === CLUB).attente;
    jeu.call('new_career', { mode: 'world-champ', club: CLUB, manager: fiche, start: 'premiers-clubs' });
    assert.deepEqual(lire(jeu, "(S.nativeBoardCalendar.objectives||[]).filter(o=>o.type==='rank').map(o=>o.target)"), [attendu]);
  } finally { jeu.fermer(); }
});

test('Premier jour : lettre de l’ancien coéquipier, objectif dit « le top N », aucun « 1 premiers »', () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, savePolicy: 'mois' });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: CLUB, manager: fiche, start: 'premiers-clubs' }));
    const premier = m.meta.calendarToday;
    m = jeu.regler(jeu.call('advance_day', { fromDate: premier }));
    const mails = lire(jeu, "nativeSystems.domain('clubMail').project().mails");
    const passe = mails.find(x => x.type === 'passe_lettre'), arrivee = mails.find(x => x.type === 'arrivee_club');
    assert.ok(passe, 'lettre de l’ancien coéquipier reçue : ' + mails.map(x => x.type).join(', '));
    assert.ok(passe.date <= premier, passe.date + ' après le premier jour ' + premier);
    assert.ok(arrivee, 'lettre d’arrivée');
    const cible = arrivee.arrivee.objectif.rang;
    assert.match(arrivee.corps, cible === 1 ? /Objectif de la saison : le titre\./ : cible >= 14 ? /Objectif de la saison : \d+e ou mieux\./ : new RegExp('Objectif de la saison : le top ' + cible + '\\.'));
    for (const x of mails) assert.doesNotMatch(x.sujet + ' ' + x.corps, /\b1 premiers\b|les 1 /, x.type);
  } finally { jeu.fermer(); }
});
