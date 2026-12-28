'use strict';
// Départ serein (décision de Léo du 28/12/2026) : au premier jour, aucun club d'aucune division ne démarre avec une confiance
// « Fragile » ou « Menacé » (conseil_lettre.gd : « Solide » à partir de 70) ni avec des finances « Sous tension » ou « En danger »
// (finance_canvas.gd, verdict). Sans la règle, la carrière se crée comme avant. Mode Monde (`world-champ`).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const R = require('../native/engine/jauge-conseil.json').depart;
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { context } = require('./monde-harness.cjs');

const SOLIDE = 70;
// Verdict de l'écran Finances : en danger sous zéro ; sous tension si les salaires dépassent le budget du conseil, ou si la fin de
// saison prévue passe sous le matelas du club avec une marge de la semaine négative.
function verdict(f) {
  if (f.cash < 0 || f.fin < 0) return 'En danger';
  return f.reste < 0 || (f.fin < f.matelas && f.marge < 0) ? 'Sous tension' : 'Saine';
}

// Lecture du premier jour : confiance, place visée par le président, argent.
const JOUR = `(()=>{const f=nativeSystems.domain('clubStrategy').project().finance,o=S.nativeBoardCalendar?.objectives.find(x=>x.type==='rank');
  return {nom:S.clubs[S.club].name,trust:S.trust,cible:o?.target,taille:S.worldMode.leagues[CDWorldCareer.leagueId(S)].members.length,cash:f.cash,
  fin:f.previsionSaison?f.previsionSaison.fin:f.baseForecast,marge:f.weeklyIncome-f.weeklyCosts}})()`;
const attendu = d => (d.cible - 1) / (d.taille - 1) <= R.favoriJusqua ? R.favori : R.autre;

test('Premier jour : un club de chaque championnat, confiance « Solide » et finances saines', () => {
  const jeu = ouvrir({ testVm: true, leanModel: true, partieJoueur: true });
  try {
    const lire = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const clubs = lire('Object.values(S.worldMode.leagues).map(l=>l.members.at(-1))');
    // 97 (Albi, Nationale) : seul club des 114 dont la saison prévue finissait sous son matelas, avant la caisse de départ.
    for (const club of [0, 97, ...clubs]) {
      // Carrières créées à la suite dans le même dossier d'essai : ses copies de sécurité rempliraient leur quota.
      fs.rmSync(path.join(jeu.dataDir, 'PrototypeGodot', 'Copies-securite'), { recursive: true, force: true });
      const modele = jeu.call('new_career', { mode: 'world-champ', club }), d = lire(JOUR);
      assert.equal(d.trust, attendu(d), d.nom);
      assert.ok(d.trust >= SOLIDE, d.nom);
      assert.equal(verdict({ ...d, matelas: modele.finance.transferBudget?.matelas ?? 0, reste: modele.finance.salaryBudget?.reste ?? 0 }), 'Saine', d.nom);
    }
  } finally { jeu.fermer(); }
});

// Les quelque cent clubs, sans les créer un à un : le manager d'une même carrière est placé à chaque banc, le président fixe sa
// place visée comme à une arrivée, puis le départ s'applique.
test('Tous les clubs de toutes les divisions : confiance « Solide », plus haute chez les favoris', () => {
  const jeu = ouvrir({ testVm: true, leanModel: true, partieJoueur: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const lignes = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(Object.values(S.worldMode.leagues).flatMap(l=>l.members).map(id=>{
      S.club=id;delete S.nativeBoardCalendar;nativeSystems.domain('clubStrategy').presidentObjective();nativeSystems.domain('jaugeConseil').depart();
      const o=S.nativeBoardCalendar.objectives.find(x=>x.type==='rank');
      return {nom:S.clubs[id].name,trust:S.trust,cible:o.target,taille:S.worldMode.leagues[CDWorldCareer.leagueId(S)].members.length};}))`));
    assert.ok(lignes.length > 100, lignes.length + ' clubs');
    assert.deepEqual(lignes.filter(d => d.trust !== attendu(d) || d.trust < SOLIDE), []);
    assert.deepEqual([...new Set(lignes.map(d => d.trust))].sort(), [R.autre, R.favori]);
  } finally { jeu.fermer(); }
});

test('Sans la règle, la carrière se crée comme avant (confiance 60, aucune marque)', () => {
  const jeu = ouvrir({ testVm: true, leanModel: true, partieJoueur: true, departSerein: false });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    assert.equal(jeu.bridge.vm.run('S.trust'), 60);
    assert.equal(jeu.bridge.vm.run('S.departSerein===undefined'), true);
  } finally { jeu.fermer(); }
});

test('Renvoyé, le poste repris en cours de saison s’ouvre aussi « Solide »', () => {
  const c = context(4242, { club: 29, selections: true, career: { detailedLeagues: [] }, bridge: { dailyCalendar: true, mandatoryPress: false, renvoiManager: true, departSerein: true } });
  try {
    const D = "nativeSystems.domain('renvoiManager')", lire = code => JSON.parse(c.run('JSON.stringify((' + code + ')??null)'));
    c.run("S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
    assert.equal(c.run(D + ".renvoyer('confiance')"), true);
    c.run('nativeRenvoiReglages.postes.chance=100;S.renvoi.semaine=null;' + D + '.observe()');
    const offre = lire("S.clubMail.mails.find(m=>m.type==='renvoi_poste'&&m.status==='nouveau')");
    c.command('club_mail_reply', { id: offre.id, choice: 'prendre_poste' });
    assert.equal(c.run('S.club'), offre.club, 'nouveau club');
    assert.equal(c.run('S.trust'), R.autre);
  } finally { c.close(); }
});
