'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { context } = require('./monde-harness.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { FILE: journalFile } = require('../native/engine/action-journal.cjs');

const q = JSON.stringify;
const fixture = 'CDWorldCareer.userFixture(S)';
const joue = id => `f.homeId===${id}||f.awayId===${id}`;
const pro = (clubId, id) => `S.clubs[${clubId}].players.find(p=>p.id===${q(id)})`;
const resultat = id => `S.history.filter(r=>r.fixtureId===${q(id)}).length`;
const lire = (run, expression) => JSON.parse(run(`JSON.stringify(${expression})`));

test('Régression purge : séance du dimanche en mandat de sélectionneur seul', () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  const { run } = jeu.bridge.vm;
  const dimanche = '2026-09-06';
  try {
    let depart = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'FRA', detailedLeagues: [] });
    // La partie commence le 13/07 et la sélection joue ses matchs d'été : celui du 18/07 se joue avant d'ouvrir le calendrier.
    while (depart.meta.calendarToday < '2026-07-18') depart = jeu.call('advance_day', { fromDate: depart.meta.calendarToday });
    const rencontre = depart.international.currentManagedFixture;
    assert.equal(rencontre?.date, '2026-07-18');
    jeu.call('national_play_match', { fromDate: rencontre.date, fixtureId: rencontre.id });
    run(`for(let i=0;i<6&&CDWorldCareer.calendarToday(S)<'2026-08-31';i++)finishRound();
      S.worldMode.day=6; S.national.career.date=${q(dimanche)};`);
    const m = jeu.call('snapshot');
    assert.equal(m.meta.calendarToday, dimanche);
    assert.equal(run('S.national.role.club'), false);
    assert.equal(run('S.trained'), false);
    const cas = lire(run, `(()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>f.date===${q(dimanche)}&&f.competitionId==='elite');
      const p=S.clubs[f.homeId].players.find(p=>!p.injury&&!p.suspension);
      p.suspension=p.injury=1;
      return {fixture:f.id,club:f.homeId,id:p.id};
    })()`);
    jeu.call('advance_day', { fromDate: dimanche });
    assert.equal(run(resultat(cas.fixture)), 1);
    const p = pro(cas.club, cas.id);
    assert.equal(run(`${p}.injury`), 0);
    console.log(`Dimanche après la séance : suspension=${run(`${p}.suspension`)} (attendu 0)`);
    assert.equal(run(`${p}.suspension`), 0, 'apte au coup d’envoi du dimanche');
  } finally { jeu.fermer(); }
});

test('Régression purge : vendredi du Championship avant la séance hebdomadaire du samedi', () => {
  const h = context(7, { club: 0, career: { detailedLeagues: [] } });
  const { run } = h;
  try {
    const vendredi = '2026-09-18', samedi = '2026-09-19';
    const match = `CDWorldCareer.fixtures(S).find(f=>f.date===${q(vendredi)}&&f.competitionId==='champ')`;
    for (let i = 0; i < 10 && !run(`!!(${match})`); i++) h.week();
    assert.equal(run(`${fixture}.date`), samedi, 'la séance du manager est le samedi');
    assert.equal(run('S.worldMode.day'), undefined);
    const cas = lire(run, `(()=>{
      const f=${match};
      const p=S.clubs[f.homeId].players.find(p=>!p.injury&&!p.suspension);
      p.suspension=p.injury=1;
      return {fixture:f.id,club:f.homeId,id:p.id};
    })()`);
    const p = pro(cas.club, cas.id);
    h.command('train', { mode: 'repos' });
    assert.equal(run(`${p}.injury`), 0, 'la séance du samedi guérit le joueur');
    h.command('save');
    run('delete S.clubMeetings'); // Comme à l’ouverture du harnais, pour son avance sans rendez-vous.
    h.week();
    assert.equal(run(resultat(cas.fixture)), 1);
    console.log(`Vendredi avant la séance du samedi : suspension=${run(`${p}.suspension`)} (attendu 1)`);
    assert.equal(run(`${p}.suspension`), 1, 'blessé au coup d’envoi du vendredi');
  } finally { h.close(); }
});

test('Régression purge : reprise quotidienne sans état du match IA passé', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-purge-ancienne-'));
  const ouvrir = () => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, internationalCareer: false });
  let jeu = ouvrir();
  const run = code => jeu.bridge.vm.run(code);
  try {
    const vendredi = '2026-09-04';
    let m = M.creer(jeu, 0);
    while (m.meta.calendarToday < vendredi) {
      m = jeu.regler(m);
      m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
    }
    const cas = lire(run, `(()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>f.date===${q(vendredi)}&&f.homeId===19);
      const p=S.clubs[f.awayId].players.find(p=>!p.injury&&!p.suspension);
      p.suspension=p.injury=1;
      return {fixture:f.id,club:f.awayId,id:p.id};
    })()`);
    m = jeu.call('advance_day', { fromDate: vendredi });
    assert.equal(m.meta.calendarToday, '2026-09-05');
    run('delete S.worldMode.suspensionPurges');
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    m = jeu.call('snapshot');
    assert.equal(m.meta.calendarToday, '2026-09-05');
    const p = pro(cas.club, cas.id);
    assert.equal(run(`${p}.injury`), 1);
    m = M.jouerLeMatch(jeu, M.jusquAuMatch(jeu, m));
    assert.equal(run(`${p}.injury`), 0);
    M.jusquALaSemaineSuivante(jeu, m);
    assert.equal(run(resultat(cas.fixture)), 1);
    console.log(`Reprise sans état du vendredi : suspension=${run(`${p}.suspension`)} (attendu 1)`);
    assert.equal(run(`${p}.suspension`), 1, 'la purge commence avec le prochain match vérifiable');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Régression purge : le dernier match de suspension est une absence dans le bilan', () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, internationalCareer: false });
  const { run } = jeu.bridge.vm;
  try {
    let m = M.jusquAuMatch(jeu, M.creer(jeu, 0));
    m = jeu.call('train', { mode: 'repos' });
    const id = run('club().players.find(p=>S.doublons.ids.includes(p.id)&&!p.injury&&!p.suspension).id');
    const p = `player(${q(id)})`;
    run(`${p}.suspension=1;roleContratPoser(${p},'titulaire',false)`);
    m = M.jouerLeMatch(jeu, m);
    assert.equal(run(`${p}.suspension`), 0);
    M.jusquALaSemaineSuivante(jeu, m);
    const bilan = lire(run, `(()=>{
      const {minutes,etat}=roleContratTempsJeu(${p}).pastilles.at(-1);
      return [minutes,etat,S.doublons.rests[${q(id)}].at(-1)];
    })()`);
    console.log(`Bilan du suspendu : ${bilan.join(', ')} (attendu 0, absent, x)`);
    assert.deepEqual(bilan, [0, 'absent', 'x']);
  } finally { jeu.fermer(); }
});

test('Date de purge : blessé le vendredi en IA ou le dimanche avec le manager', () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, internationalCareer: false });
  const run = jeu.bridge.vm.run;
  try {
    let m = M.creer(jeu, 0);
    while (m.meta.calendarToday < '2026-09-04') {
      m = jeu.regler(m);
      m = jeu.call('advance_day', { fromDate: m.meta.calendarToday });
    }
    assert.equal(m.meta.calendarToday, '2026-09-04');
    assert.equal(run(`${fixture}.date`), '2026-09-06');
    const [ia, manager] = lire(run, `(()=>{
      const vendredi=CDWorldCareer.fixtures(S).find(f=>f.date==='2026-09-04'&&f.homeId===19);
      return [S.clubs[vendredi.awayId],club()].map(c=>{
        const p=c.players.find(p=>!p.injury&&!p.suspension);
        p.suspension=1;p.injury=c.id===S.club?2:1;
        return {club:c.id,id:p.id};
      });
    })()`).map(c => pro(c.club, c.id));
    assert.equal(run(`${ia}.injury`), 1, 'blessé le vendredi');
    m = M.jusquAuMatch(jeu, m);
    assert.equal(run('S.trained'), false, 'séance encore à jouer le dimanche');
    m = M.jouerLeMatch(jeu, m);
    assert.deepEqual(lire(run, `[${ia}.injury,${manager}.injury]`), [0, 1], 'la séance du dimanche guérit seulement le joueur IA');
    run(`${manager}.injury=0`); // Rétablissement après le match du dimanche et avant sa clôture.
    M.jusquALaSemaineSuivante(jeu, m);
    const compteurs = lire(run, `[${ia}.suspension,${manager}.suspension]`);
    console.log(`Blessés au match puis guéris : IA=${compteurs[0]}, manager=${compteurs[1]} (attendu 1, 1)`);
    assert.deepEqual(compteurs, [1, 1]);
  } finally { jeu.fermer(); }
});
