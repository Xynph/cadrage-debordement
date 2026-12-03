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
    jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'FRA', detailedLeagues: [] });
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

test('Date de purge : international retenu le lendemain du match de club', () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  const { run } = jeu.bridge.vm;
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [], nationalRole: 'dual', nation: 'FRA' });
    const samedi = '2027-01-30', dimanche = '2027-01-31';
    run(`for(let i=0;i<30&&CDWorldCareer.userFixture(S)?.date!==${q(samedi)};i++)finishRound();
      S.worldMode.day=5; S.national.career.date=${q(samedi)}; delete S.clubMeetings;`);
    let m = jeu.call('snapshot');
    assert.equal(m.meta.calendarToday, samedi);
    assert.equal(m.meta.calendarCadence.matchReady, true);
    m = jeu.call('train', { mode: 'repos' });
    // Témoin sans suspension : la vraie sélection doit retenir le joueur dans les mêmes conditions.
    const makeNational = require('../native/engine/international-native.cjs');
    const { nationalFacts } = require('../native/engine/worker.cjs');
    const national = makeNational(run, jeu.bridge.vm.ctx, nationalFacts, true);
    const camp = `S.national.career.callups.find(c=>c.nation==='FRA'&&c.from===${q(dimanche)})`;
    const temoin = expression => {
      const avant = run('JSON.stringify(S.national)');
      try {
        national.advance(samedi);
        return lire(run, expression);
      } finally { run(`S.national=JSON.parse(${q(avant)})`); }
    };
    const id = temoin(`club().players.find(p=>!p.injury&&!p.suspension&&${camp}.playerIds.includes(p.id))?.id??null`);
    assert.ok(id, 'international du club retenu dans le témoin');
    const manager = `player(${q(id)})`;
    run(`${manager}.suspension=1`);
    m = M.jouerLeMatch(jeu, m);
    // Le match du manager est fini. Le témoin IA utilise l'effectif exact du samedi soir.
    const samediManager = run(`${manager}.suspension`);
    run(`${manager}.suspension=0`);
    const ia = temoin(`(()=>{
      const retenus=new Set(${camp}.playerIds);
      const autres=CDWorldCareer.fixtures(S).filter(f=>f.date===${q(samedi)}&&f.id!==${fixture}.id&&f.competitionId==='elite');
      const clubs=autres.flatMap(f=>[S.clubs[f.homeId],S.clubs[f.awayId]]);
      return clubs.flatMap(c=>c.players.filter(p=>!p.injury&&!p.suspension&&retenus.has(p.id))
        .map(p=>({club:c.id,id:p.id}))).at(0)??null;
    })()`);
    assert.ok(ia, 'international IA retenu dans le témoin');
    const joueurIA = pro(ia.club, ia.id);
    run(`${manager}.suspension=${samediManager};${joueurIA}.suspension=1`);
    const compteurs = () => lire(run, `[${manager}.suspension,${joueurIA}.suspension]`);
    const samediConfirme = compteurs();
    m = jeu.call('advance_day', { fromDate: samedi });
    const retenus = lire(run, `${q([id, ia.id])}.map(id=>${camp}.playerIds.includes(id))`);
    assert.equal(m.meta.calendarToday, dimanche);
    console.log(`Internationaux manager et IA : samedi=${samediConfirme}, dimanche=${compteurs()}, retenus=${retenus}`);
    assert.deepEqual([samediConfirme, compteurs(), retenus], [[0, 1], [0, 0], [true, true]]);
  } finally { jeu.fermer(); }
});

test('Date de purge : multiplex, sauvegarde intermédiaire et rejeu du journal', () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-purge-journal-'));
  const actif = path.join(racine, 'actif'), reprise = path.join(racine, 'reprise');
  const dossier = dir => path.join(dir, 'PrototypeGodot');
  const ouvrir = dataDir => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false,
    internationalCareer: false, journal: true, savePolicy: 'mois' });
  const etat = jeu => ({
    carriere: createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex'),
    graine: jeu.bridge.vm.seed(),
  });
  let jeu = ouvrir(actif);
  const run = code => jeu.bridge.vm.run(code);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 6, start: 'veille' }));
    m = M.jusquAuMatch(jeu, m);
    const match = run(`${fixture}.id`);
    const cas = lire(run, `(()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>f.competitionId==='elite'&&f.date==='2026-09-06');
      const p=club().players.find(p=>!p.injury&&!p.suspension);
      const ia=buildSheet(S.clubs[f.homeId]).lineup[0];
      p.suspension=2;S.clubs[f.homeId].players.find(p=>p.id===ia).suspension=1;
      return {id:p.id,ia,iaClub:f.homeId,iaMatch:f.id};
    })()`);
    const joueur = `player(${q(cas.id)})`, ia = pro(cas.iaClub, cas.ia);
    m = M.jouerLeMatch(jeu, m, { delegue: false });
    const compteurs = [run(`${joueur}.suspension`), run(`${ia}.suspension`)];
    m = skipMatchTalk(jeu.call('delegate'), jeu.call);
    const direct = m.live.direct.journee.matchs.find(f => f.id === cas.iaMatch);
    assert.ok(direct?.fini, 'rencontre du multiplex arrivée au résultat');
    m = skipMatchTalk(jeu.call('finish_round'), jeu.call);
    compteurs.push(run(`${joueur}.suspension`));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir(actif);
    m = jeu.call('snapshot');
    assert.equal(m.meta.calendarCadence.resultConfirmed, true);
    compteurs.push(run(`${joueur}.suspension`));
    m = M.jusquALaSemaineSuivante(jeu, m);
    compteurs.push(run(`${joueur}.suspension`), run(`${ia}.suspension`));
    const officiel = lire(run, `S.history.find(r=>r.fixtureId===${q(cas.iaMatch)}).score`);
    assert.deepEqual(officiel, [direct.home.score, direct.away.score]);
    assert.equal(run("nativeSystems.domain('multiplex').counters().divergences"), 0, 'le moteur retrouve le résultat montré');
    assert.equal(run(resultat(match)), 1);
    assert.equal(run(resultat(cas.iaMatch)), 1);
    assert.equal(run('S.worldMode.suspensionPurges'), undefined, 'la clôture vide les purges de la semaine');
    const reference = etat(jeu);
    const journal = fs.readFileSync(path.join(dossier(actif), journalFile), 'utf8').trim().split('\n');
    assert.ok(journal.slice(1).some(l => JSON.parse(l).c === 'advance_day'), 'jours à rejouer après confirmation');
    fs.cpSync(actif, reprise, { recursive: true });
    fs.rmSync(path.join(dossier(reprise), 'profil.lock'), { force: true });
    jeu.fermer();
    jeu = ouvrir(reprise);
    const { notice } = jeu.call('snapshot').meta.autosave;
    assert.equal(notice.alert, false, notice.text);
    assert.equal(notice.replayed, notice.total);
    assert.deepEqual(etat(jeu), reference, 'même carrière et même graine après le rejeu');
    console.log(`Multiplex et reprise : compteurs ${compteurs.join(', ')}, ${notice.replayed} actions rejouées à état et graine identiques`);
    assert.deepEqual(compteurs, [2, 1, 1, 1, 1, 0], 'match seul : une purge, confirmée sur disque et au rejeu');
  } finally {
    jeu.fermer();
    fs.rmSync(racine, { recursive: true, force: true });
  }
});

test('Monde : 2 → 1 → 0, blessure, IA détaillée, reprise, sauvegarde et import', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-suspendu-purge-'));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier);
  const ancienne = path.join(__dirname, 'fixtures', 'monde-champ-102-main-690a7ced4.json.gz');
  fs.writeFileSync(path.join(dossier, 'donnees.json'), zlib.gunzipSync(fs.readFileSync(ancienne)));
  const ouvrir = () => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, internationalCareer: false });
  let jeu = ouvrir();
  const run = code => jeu.bridge.vm.run(code);
  const rouvrir = () => { jeu.fermer(); jeu = ouvrir(); return jeu.call('snapshot'); };
  try {
    let m = M.jusquAuMatch(jeu, jeu.call('snapshot'));
    assert.equal(run('CDWorldCareer.edition(S).mode'), 'world-champ');
    assert.equal(m.club.id, 102, 'la carrière de main est lisible');
    m = jeu.call('auto_lineup');
    const titulaire = `player(${q(m.lineup[0])})`;
    const premier = run(`${fixture}.id`);
    const adversaire = run(`${fixture}.homeId===S.club?${fixture}.awayId:${fixture}.homeId`);
    const ia = pro(adversaire, run(`S.clubs[${adversaire}].players.find(p=>!p.injury).id`));
    const blesse = pro(adversaire, run(`S.clubs[${adversaire}].players.filter(p=>!p.injury)[1].id`));
    assert.equal(run(`${titulaire}.injury`), 0);
    run(`${titulaire}.suspension=2; ${blesse}.suspension=1; ${blesse}.injury=2; ${ia}.suspension=1;`);
    jeu.call('save');
    m = rouvrir();
    assert.equal(run(`${titulaire}.suspension`), 2, 'ancienne partie avec reliquat au rechargement');
    assert.ok(!m.selection.slots[0].eligibleIds.includes(run(`${titulaire}.id`)));

    m = M.jouerLeMatch(jeu, m, { delegue: false });
    assert.ok(m.live && !m.live.finished);
    assert.equal(run(resultat(premier)), 0);
    assert.equal(run(`${titulaire}.suspension`), 2, 'coup d’envoi sans purge');
    m = rouvrir();
    assert.ok(!m.live, 'réouverture avant le coup d’envoi d’un match interrompu');
    assert.equal(run(`${titulaire}.suspension`), 2);

    m = M.jouerLeMatch(jeu, m);
    assert.equal(m.meta.calendarCadence.resultConfirmed, true);
    assert.equal(run(`${blesse}.injury>0`), true, 'toujours blessé à la rencontre');
    assert.match(jeu.brut('finish_round').error, /déjà confirmé/u);
    m = rouvrir();
    assert.equal(m.meta.calendarCadence.resultConfirmed, true, 'résultat confirmé retrouvé sur disque');
    run(`${blesse}.injury=0`); // Rétablissement après le match, avant son inscription au calendrier.
    m = M.jusquALaSemaineSuivante(jeu, m);
    assert.equal(run(resultat(premier)), 1, 'premier résultat officiel enregistré une fois');
    assert.equal(run(`${blesse}.suspension`), 1, 'la blessure empêche la purge');
    const reliquat = run(`${titulaire}.suspension`);
    console.log(`Premier résultat officiel : titulaire 2 → ${reliquat}, blessé 1 → ${run(`${blesse}.suspension`)}`);
    assert.equal(reliquat, 1, 'un match purgé');
    assert.equal(run(`${ia}.suspension`), 0, 'adversaire IA en simulation détaillée');

    jeu.call('save');
    const texte = jeu.call('export').meta.exportText;
    m = rouvrir();
    assert.equal(run(`${titulaire}.suspension`), 1, 'reliquat retrouvé sur disque');
    m = jeu.call('import', { text: texte });
    assert.equal(run(`${titulaire}.suspension`), 1, 'reliquat retrouvé à l’import');
    assert.equal(run(resultat(premier)), 1);
    m = M.jusquAuMatch(jeu, m);
    assert.equal(run(`${titulaire}.suspension`), 1, 'aucune purge avant le deuxième match');
    const second = run(`${fixture}.id`);
    m = M.jouerLeMatch(jeu, m, { delegue: false });
    for (let i = 0; i < 20 && m.live && !m.live.finished; i++) {
      if (m.live.paused) m = jeu.call('pause', { paused: false });
      m = skipMatchTalk(jeu.call('tick', { steps: 120 }), jeu.call);
    }
    assert.equal(run('S.live?.finished'), true, 'fin du deuxième match en direct');
    if (!m.meta.calendarCadence.resultConfirmed) m = skipMatchTalk(jeu.call('finish_round'), jeu.call);
    assert.equal(m.meta.calendarCadence.resultConfirmed, true);
    m = M.jusquALaSemaineSuivante(jeu, m);
    assert.equal(run(resultat(second)), 1);
    assert.equal(run(`${titulaire}.suspension`), 0, 'deuxième match purgé en direct');
    const id = run(`${titulaire}.id`);
    assert.ok(m.selection.slots[0].eligibleIds.includes(id), 'le titulaire redevient éligible');
    assert.equal(jeu.call('set_lineup', { slot: 0, playerId: id }).lineup[0], id, 'le manager peut l’aligner');
    console.log('Reprise et import : 1 conservé, deuxième résultat 1 → 0, titulaire sélectionnable');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Monde : libération internationale à la date du match et purge de l’IA rapide', () => {
  const h = context(7, { club: 102, career: { detailedLeagues: [] } });
  try {
    const { run } = h;
    for (let i = 0; i < 10 && !run('CDWorldCareer.fixtures(S).some(f=>CDLeagueDetail.quickFixture(S,f))'); i++) h.week();
    assert.equal(run('CDWorldCareer.fixtures(S).some(f=>CDLeagueDetail.quickFixture(S,f))'), true);
    const cas = JSON.parse(run(`JSON.stringify((()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>CDLeagueDetail.quickFixture(S,f));
      const c=S.clubs[f.homeId], inscrits=CDWorldJapanQuota.activeClub(S,c.id)?CDWorldJapanQuota.registrationIds(S,c):null;
      const [a,b]=c.players.filter(p=>!p.injury&&(!inscrits||inscrits.has(p.id)));
      a.suspension=b.suspension=1;
      S.national={role:{club:true,nation:'FRA'},career:{callups:[{nation:'FRA',from:f.date,through:f.date,playerIds:[a.id]}]}};
      return {fixture:f.id, date:f.date, club:c.id, libere:a.id, apte:b.id};
    })())`));
    assert.equal(run(`!!CDWorldCareer.clubReleaseOn(S,${q(cas.libere)},${q(cas.date)})`), true);
    assert.equal(run(`CDWorldCareer.clubReleaseOn(S,${q(cas.apte)},${q(cas.date)})`), null);
    run('CDWorldCareer.finishWeek()');
    assert.equal(run(resultat(cas.fixture)), 1);
    const libere = pro(cas.club, cas.libere), apte = pro(cas.club, cas.apte);
    console.log(`IA rapide : libéré 1 → ${run(`${libere}.suspension`)}, apte 1 → ${run(`${apte}.suspension`)}`);
    assert.equal(run(`${libere}.suspension`), 1);
    assert.equal(run(`${apte}.suspension`), 0);
    run('delete S.national');
  } finally { h.close(); }
});

test('Monde : transfert, semaine sans match, phases finales et intersaison', () => {
  const h = context(7, { club: 102, career: { detailedLeagues: [] } });
  try {
    const { run } = h;
    h.toMatch();
    const acheteur = run(`S.clubs.find(c=>c.id!==S.club&&!CDWorldJapanQuota.activeClub(S,c.id)
      &&!CDWorldCareer.fixtures(S).some(f=>${joue('c.id')})
      &&S.worldMode.fixtures.some(f=>f.week===S.round+1&&(${joue('c.id')}))).id`);
    const vendu = run('club().players.find(p=>!p.injury&&!p.espoirLoan).id');
    const vente = `{clubId:S.club,buyer:${acheteur},playerId:${q(vendu)},fee:50000,joueur:player(${q(vendu)}).name}`;
    run(`player(${q(vendu)}).suspension=1`);
    assert.equal(run(`venteExecuterPaye(${vente})`), true);
    assert.equal(run(`!!player(${q(vendu)})`), false);
    const compteur = `${pro(acheteur, vendu)}.suspension`;
    assert.equal(run(compteur), 1, 'le joueur arrive suspendu');
    h.week();
    assert.equal(run(compteur), 1, 'match de l’ancien club, semaine sans match du nouveau');
    const suivant = run(`CDWorldCareer.fixtures(S).find(f=>${joue(acheteur)}).id`);
    h.week();
    assert.equal(run(resultat(suivant)), 1);
    assert.equal(run(compteur), 0, 'match du nouveau club');
    console.log('Transfert : compteur 1 au départ et pendant l’exemption, 0 après le match du nouveau club');

    const finale = `CDWorldCareer.fixtures(S).find(f=>f.phase==='final'&&f.competitionId==='jlo-d1')`;
    while (run("S.phase!=='ended'") && !run(`!!(${finale})`)) h.week(1, { validate: false });
    const japon = JSON.parse(run(`JSON.stringify((()=>{
      const f=${finale},c=S.clubs[f.homeId],quota=CDWorldJapanQuota;
      const categories=CDWorldCareer.edition(S).registry.japanCategories;
      let inscrits=quota.registrationIds(S,c),nonInscrit=c.players.find(p=>!inscrits.has(p.id)&&!p.injury);
      const categoriesInitiales=[];
      if(!nonInscrit){
        // Quatre joueurs de catégorie C pour trois inscriptions possibles, sur le même effectif.
        const candidats=c.players.filter(p=>!p.injury&&quota.classified(S,p).category==='A-1').slice(-4);
        for(const p of candidats){
          categoriesInitiales.push([p.id,categories[p.id]??null]);
          categories[p.id]={category:'C',basis:'estimated'};
        }
        inscrits=quota.registrationIds(S,c);
        nonInscrit=candidats.find(p=>!inscrits.has(p.id));
      }
      const joueur=c.players.find(p=>inscrits.has(p.id)&&!p.injury);
      joueur.suspension=1;
      nonInscrit.suspension=1;
      return {fixture:f.id,club:c.id,apte:joueur.id,nonInscrit:nonInscrit.id,categoriesInitiales};
    })())`));
    try { h.week(1, { validate: false }); }
    finally {
      run(`{
        const categories=CDWorldCareer.edition(S).registry.japanCategories;
        for(const [id,initial] of ${q(japon.categoriesInitiales)}) {
          if(initial===null)delete categories[id];
          else categories[id]=initial;
        }
      }`);
    }
    assert.equal(run(resultat(japon.fixture)), 1);
    assert.equal(run(`${pro(japon.club, japon.apte)}.suspension`), 0, 'finale du Japon');
    assert.equal(run(`${pro(japon.club, japon.nonInscrit)}.suspension`), 1, 'non inscrit');
    console.log('Finale du Japon : inscrit 1 → 0, non inscrit 1 → 1');

    h.season();
    const reste = run('club().players.find(p=>p.age<26&&p.contractEnd>S.season+1).id');
    run(`player(${q(reste)}).suspension=2`);
    assert.equal(h.command('next_season', { confirmed: true }).meta.season, 2);
    assert.equal(run(`player(${q(reste)}).suspension`), 2, 'l’intersaison conserve le reliquat');
    assert.equal(run('S.history.length'), 0);
    console.log('Intersaison : compteur 2 → 2');
  } finally { h.close(); }
});
