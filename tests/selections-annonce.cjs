'use strict';
// Annonce de la liste du sélectionneur (22/12/2026) : dix jours avant le rassemblement, courrier et groupe retouchable ; le
// premier jour confirme la liste, forfaits remplacés à leur poste. Carrière sans l'annonce : rien ne change.
// Module international seul (vm légère, sans carrière complète), comme tests/native-international-mail.cjs.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const vm = require('node:vm');
const createNativeInternational = require('../native/engine/international-native.cjs');

const DEBUT = '2027-01-31', ANNONCE = '2027-01-21';
const joueur = (n, extra = {}) => ({ id: 'club:' + n, name: 'Joueur ' + n, pos: 'Talonneur', fam: 1, age: 26, rating: 90 - n, condition: 100, injury: 0,
  primaryPosition: 2, primaryPositions: [2], secondaryPositions: [], positionRatings: { 2: 90 - n }, qualifiedFrontRowPositions: [2], ...extra });
const PLUS = date => new Date(Date.parse(date) + 86400000).toISOString().slice(0, 10);

function ouvrir({ annonceListe = true, date = '2027-01-15', role = 'dual', nation = 'FRA', effectif = 6, profile } = {}) {
  const players = Array.from({ length: effectif }, (_, n) => joueur(n));
  const facts = { nations: { FRA: ['France', 'fr'] }, players: Object.fromEntries(players.map(p => [p.id, { seniorNation: 'FRA', seniorCaps: 5 }])) };
  const ctx = vm.createContext({
    S: { club: 0, clubs: [{ id: 0, players }], phase: 'league', worldMode: { day: 0 }, ...(profile ? { national: profile } : {}) },
    CDWorldCareer: { active: () => true, calendarToday: () => date, nextOpening: () => '2027-08-16' },
    roleNote: p => p.rating,
    nativePositionAptitudes: { project: p => Object.fromEntries(['primaryPosition', 'primaryPositions', 'secondaryPositions', 'positionRatings', 'qualifiedFrontRowPositions'].map(key => [key, p[key]])) },
  });
  const inter = createNativeInternational(source => vm.runInContext(source, ctx), ctx, facts, true, undefined, { posteDirect: true });
  inter.initialize(42, { nationalRole: role, ...(role === 'club' ? {} : { nation }) }, { annonceListe });
  const jeu = {
    inter, players, lire: inter.read,
    camp: () => inter.read().career.callups.find(c => c.nation === 'FRA' && c.from === DEBUT) ?? null,
    jusqua(cible) { while (inter.read().career.date < cible) { inter.advance(inter.read().career.date); date = PLUS(date); inter.validate(inter.read()); } },
    projeter() { const model = { club: { id: 0 }, meta: { calendarToday: date } }; inter.project(model); return model.international; },
    echanger: (sortant, entrant) => inter.command('national_set_groupe', { sortant, entrant }),
  };
  return jeu;
}
const annonces = jeu => jeu.lire().mail.filter(m => m.id.startsWith('annonce/'));

test('la liste sort dix jours avant le rassemblement, avec un seul courrier', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-20');
  assert.equal(jeu.lire().annonce, null);
  assert.throws(() => jeu.inter.groupe(), /Aucun rassemblement/);
  jeu.jusqua(ANNONCE);
  const { annonce } = jeu.lire();
  assert.equal(annonce.from, DEBUT);
  assert.equal(annonce.playerIds.length, 30);
  assert.equal(jeu.camp(), null, 'aucun joueur parti avant le rassemblement');
  assert.deepEqual(jeu.projeter().annonce, annonce);
  jeu.jusqua('2027-01-30');
  assert.equal(annonces(jeu).length, 1);
  assert.equal(annonces(jeu)[0].date, ANNONCE);
  assert.match(annonces(jeu)[0].body, /30 joueurs.*31 janvier 2027/);
});

test('la liste retouchée est celle du premier jour', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-24');
  const groupe = jeu.inter.groupe();
  assert.deepEqual(groupe.convoques.map(p => p.id), jeu.lire().annonce.playerIds);
  assert.ok(groupe.convoques.every(p => !p.joue));
  const entrant = groupe.candidats[0].id, sortant = groupe.convoques.find(p => p.fam === groupe.candidats[0].fam).id;
  assert.throws(() => jeu.echanger(sortant, sortant), /ne peut pas être appelé/);
  const carriere = jeu.lire().career;
  jeu.echanger(sortant, entrant);
  assert.deepEqual(jeu.lire().career, carriere, 'la carrière internationale ne bouge pas avant le premier jour');
  const choisis = jeu.lire().annonce.playerIds;
  assert.ok(choisis.includes(entrant) && !choisis.includes(sortant) && choisis.length === 30);
  jeu.jusqua(DEBUT);
  assert.deepEqual(jeu.camp().playerIds, choisis);
  assert.equal(jeu.lire().annonce, null);
  assert.doesNotMatch(jeu.lire().mail.find(m => m.id.startsWith('camp/')).body, /Forfait/);
});

test('un blessé de la liste est remplacé au premier jour, à son poste, et le courrier le dit', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-24');
  const avant = jeu.lire().annonce.playerIds, blesse = jeu.players.find(p => avant.includes(p.id));
  blesse.injury = 6;
  assert.equal(jeu.inter.groupe().convoques.find(p => p.id === blesse.id).blesse, true, 'le blessé se voit dans la liste');
  jeu.jusqua(DEBUT);
  const { playerIds } = jeu.camp();
  assert.equal(playerIds.length, 30);
  assert.equal(new Set(playerIds).size, 30);
  assert.ok(!playerIds.includes(blesse.id));
  assert.deepEqual(playerIds.filter(id => avant.includes(id)), avant.filter(id => id !== blesse.id), 'les autres gardent leur place');
  const courrier = jeu.lire().mail.find(m => m.id.startsWith('camp/'));
  assert.ok(courrier.body.includes(' Forfait : ' + blesse.name + ', remplacé par '), courrier.body);
  assert.equal(courrier.forfaits, undefined);
});

test('un joueur sorti du jeu après l’annonce est remplacé tout de suite : la liste garde ses 30 lignes', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-24');
  const avant = jeu.lire().annonce.playerIds, parti = jeu.players.find(p => avant.includes(p.id));
  jeu.players.splice(jeu.players.indexOf(parti), 1);
  jeu.jusqua('2027-01-25');
  const apres = jeu.lire().annonce.playerIds;
  assert.equal(apres.length, 30);
  assert.equal(new Set(apres).size, 30);
  assert.ok(!apres.includes(parti.id));
  assert.deepEqual(apres.filter(id => avant.includes(id)), avant.filter(id => id !== parti.id), 'les autres gardent leur place');
  assert.equal(jeu.inter.groupe().convoques.length, 30, 'trente lignes à l’écran');
  jeu.jusqua(DEBUT);
  assert.deepEqual(jeu.camp().playerIds, apres);
});

test('la liste annoncée ne pèse pas la condition du jour : un cadre fatigué en est', () => {
  const lister = fatigue => {
    const jeu = ouvrir({ effectif: 40 });
    if (fatigue) jeu.players[5].condition = 30;
    jeu.jusqua(ANNONCE);
    return jeu.lire().annonce.playerIds;
  };
  assert.ok(lister(true).includes('club:5'), 'le cadre fatigué reste dans la liste');
  assert.deepEqual([...lister(true)].sort(), [...lister(false)].sort(), 'même liste, fatigue du jour ou non');
});

test('une carrière sans l’annonce garde le comportement d’avant', () => {
  const jeu = ouvrir({ annonceListe: false });
  jeu.jusqua('2027-01-30');
  assert.equal('annonce' in jeu.lire(), false);
  assert.equal(jeu.projeter().annonce, undefined);
  assert.throws(() => jeu.inter.groupe(), /Aucun rassemblement/);
  assert.equal(annonces(jeu).length, 0);
  jeu.jusqua(DEBUT);
  assert.equal(jeu.camp().playerIds.length, 30);
});

test('sans retouche ni forfait, la liste annoncée est celle que le staff aurait faite le premier jour', () => {
  const avec = ouvrir(), sans = ouvrir({ annonceListe: false });
  avec.jusqua(DEBUT); sans.jusqua(DEBUT);
  assert.deepEqual(avec.lire().career, sans.lire().career);
});

test('quitter la sélection retire la liste, un manager de club n’en a pas', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-24');
  jeu.inter.command('national_leave_job', { confirmed: true });
  assert.equal(jeu.lire().annonce, null);
  jeu.jusqua(DEBUT);
  assert.equal(jeu.camp().playerIds.length, 30, 'le staff compose la liste');
  const club = ouvrir({ role: 'club' });
  club.jusqua(DEBUT);
  assert.equal(club.lire().annonce, null);
  assert.equal(annonces(club).length, 0);
});

test('une liste abîmée dans la sauvegarde est refusée', () => {
  const jeu = ouvrir();
  jeu.jusqua('2027-01-24');
  const profil = jeu.lire();
  jeu.inter.validate(profil);
  for (const [quoi, faux] of [['doublon', a => { a.playerIds[1] = a.playerIds[0]; }], ['autre sélection', a => { a.nation = 'ENG'; }],
    ['date passée', a => { a.from = '2027-01-24'; }], ['champ en trop', a => { a.x = 1; }], ['taille', a => { a.playerIds.pop(); }]]) {
    const copie = structuredClone(profil);
    faux(copie.annonce);
    assert.throws(() => jeu.inter.validate(copie), /Profil international invalide/, quoi);
  }
});
