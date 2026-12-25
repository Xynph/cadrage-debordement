'use strict';
// Programme de pré-saison (décision de Léo du 25/12/2026, programme-presaison.cjs) :
//  1. calcul pur : phases dans l'ordre, durée qui suit la reprise et le championnat, vrais repos, amicaux et stage insérés ;
//  2. carrière Monde neuve : dès la reprise, le jour par jour dit les séances ; tous les clubs travaillent ; l'été continue
//     après « Effectuer la séance » ; un programme trop léger ou trop lourd se paie, celui du staff ne change rien ;
//  3. avancer d'une semaine d'un coup ou jour par jour : même groupe ; reprise par le journal : même carrière ;
//  4. carrière d'avant (sans la marque `preSaison`) : rien ne bouge avant l'ouverture, elle reçoit le programme à la saison suivante.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3072', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test, after } = require('node:test');
const { plan, REGLES } = require('../native/engine/programme-presaison.cjs');
const planning = require('../native/engine/calendar-planning.cjs');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const ORDRE = Object.keys(REGLES.phases);
const CAS = {
  'Élite, reprise tôt': { rep: '2026-07-13', fm: '2026-08-31', amicaux: ['2026-08-01', '2026-08-15', '2026-08-29'], stage: { date: '2026-07-20', id: 'equilibre' } },
  'Élite, reprise un jeudi': { rep: '2026-07-16', fm: '2026-08-31', amicaux: ['2026-08-01', '2026-08-15', '2026-08-29'], stage: null },
  'Élite, reprise tard': { rep: '2026-08-10', fm: '2026-08-31', amicaux: ['2026-08-22'], stage: null },
  'Premiership': { rep: '2026-07-20', fm: '2026-09-21', amicaux: ['2026-08-08', '2026-08-22', '2026-09-05', '2026-09-12'], stage: null },
  'Japon': { rep: '2026-09-21', fm: '2026-12-07', amicaux: ['2026-10-10', '2026-10-24', '2026-11-14', '2026-11-28'], stage: null },
  'Super Rugby': { rep: '2026-11-09', fm: '2027-02-08', amicaux: ['2026-11-28', '2026-12-19', '2027-01-09', '2027-01-23'], stage: null },
};
const jour = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);

test('phases : elles se suivent, commencent par la remise en route et finissent par la fraîcheur', () => {
  for (const [nom, ctx] of Object.entries(CAS)) {
    const semaines = plan.semaines(ctx), phases = semaines.map(s => s.phase).filter(p => p !== 'treve');
    assert.equal(phases[0], 'remise', nom);
    assert.equal(phases.at(-1), 'fraicheur', nom);
    assert.deepEqual(phases, [...phases].sort((a, b) => ORDRE.indexOf(a) - ORDRE.indexOf(b)), nom + ' : ordre');
    assert.equal(jour(semaines.at(-1).lundi, 7), ctx.fm, nom + ' : jusqu’à la semaine de la 1re journée');
    if (semaines.length >= 6) assert.deepEqual([...new Set(phases)], ORDRE.filter(p => p !== 'treve'), nom + ' : toutes les phases');
  }
  assert.ok(plan.semaines(CAS['Super Rugby']).filter(s => s.phase === 'physique').length > plan.semaines(CAS['Élite, reprise tôt']).filter(s => s.phase === 'physique').length, 'longue préparation : plus de travail physique');
  assert.deepEqual(plan.semaines(CAS['Super Rugby']).filter(s => s.phase === 'treve').map(s => s.lundi), ['2026-12-21', '2026-12-28'], 'coupure des fêtes');
  assert.equal(plan.semaines(CAS.Japon).some(s => s.phase === 'treve'), false);
});

test('séances : aucune avant la reprise, de vrais repos, un amical préparé et récupéré', () => {
  for (const [nom, ctx] of Object.entries(CAS)) for (const { lundi, phase } of plan.semaines(ctx)) {
    const liste = plan.seances(ctx, lundi), jours = new Set(liste.map(s => s.date));
    assert.ok(liste.every(s => s.date >= ctx.rep && s.date < ctx.fm), nom);
    assert.ok(7 - jours.size >= 1, nom + ' ' + lundi + ' : un vrai jour de repos au moins');
    if (phase !== 'treve' && lundi >= ctx.rep) assert.ok(jours.size >= 4, nom + ' ' + lundi + ' : une vraie semaine de travail');
    for (const s of liste) assert.ok(planning.CATALOGUE.some(x => x.kind === s.kind && x.label === s.label) || s.label === 'Tests physiques', s.label);
  }
  const ctx = CAS['Élite, reprise tôt'], toutes = plan.semaines(ctx).flatMap(s => plan.seances(ctx, s.lundi)), le = d => toutes.filter(s => s.date === d).map(s => s.label);
  assert.deepEqual(le('2026-07-13'), ['Tests physiques']);
  assert.deepEqual(plan.seances(CAS['Élite, reprise un jeudi'], '2026-07-13').map(s => [s.date, s.label])[0], ['2026-07-16', 'Tests physiques'], 'tests le jour de la reprise');
  assert.deepEqual(le('2026-08-14'), ['Mise en place légère']);
  assert.deepEqual(le('2026-08-15'), ['Activation']);
  assert.deepEqual(le('2026-08-16'), []);
  assert.deepEqual(le('2026-08-17'), ['Récupération']);
});

test('équilibre : le programme du staff ne gonfle pas la progression ; trop ou trop peu se paie', () => {
  const { moyenneStaff } = require('../native/engine/choix-formation.json').entrainement.progression;
  for (const [nom, ctx] of Object.entries(CAS)) {
    const e = plan.semaines(ctx).filter(s => s.phase !== 'treve').map(s => plan.effets(plan.seances(ctx, s.lundi), planning.REPETITION));
    const moyenne = e.reduce((n, x) => n + (x.avants + x.arrieres) / 2, 0) / e.length;
    assert.ok(Math.abs(moyenne - moyenneStaff) <= 1.5, nom + ' : ' + moyenne.toFixed(2));
    assert.ok(e.at(-1).fatigue < Math.max(...e.map(x => x.fatigue)), nom + ' : la dernière semaine allège');
  }
  const rien = plan.ecart({ physique: 0, jeu: 0 });
  assert.ok(Object.values(rien).every(v => v === 0 || Object.is(v, -0)));
  const leger = plan.ecart({ physique: -12, jeu: -12 }), lourd = plan.ecart({ physique: 12, jeu: 12 });
  assert.ok(leger.gap > 0 && leger.risk > 0 && leger.auto < 0 && leger.fatigue === 0);
  assert.ok(lourd.fatigue > 0 && lourd.risk > 0 && lourd.auto > 0);
  assert.ok(leger.auto + lourd.auto < 0, 'négliger le jeu coûte plus que le surcharger ne rapporte');
});

const racines = [];
after(() => { for (const r of racines) fs.rmSync(r, { recursive: true, force: true }); });
const dossier = dir => path.join(dir, 'PrototypeGodot');
const CARRIERE = { mode: 'world-champ', club: 6, start: 'premiers-clubs' };
const lire = (jeu, x) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + x + ')'));
const GROUPE = 'S.clubs[S.club].players.map(p=>[p.id,p.condition,p.physicalLoad?.fatigue??0,p.injury,p.dev?.xp??0])';
const charge = (jeu, id) => lire(jeu, `(()=>{const P=S.clubs[${id}].players;return P.reduce((n,p)=>n+(p.physicalLoad?.fatigue??0),0)/P.length})()`);
const empreinte = jeu => ({ etat: jeu.call('export', { proof: true }).meta.exportRoundTripSha256, graine: jeu.bridge.vm.seed() });
const jusquau = (jeu, model, date) => {
  model = jeu.regler(model);
  while (model.meta.calendarToday < date) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  return model;
};

test('carrière neuve : un vrai programme dès la reprise, réglable, avec de vraies conséquences', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-presaison-')); racines.push(racine);
  const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
  const options = { seed: 4242, testVm: true, preSaison: true, choixFormation: true, journal: true, deferredCommits: true, savePolicy: 'mois', mandatoryPress: false };
  const jeu = M.ouvrir({ ...options, dataDir: partie });
  let avant;
  try {
    let model = jeu.regler(jeu.call('new_career', CARRIERE));
    // Congés jusqu'au 16 juillet.
    assert.equal(model.calendarPlanning.preSaison.reprise, '2026-07-16');
    assert.deepEqual(model.clubLife.clubSupport.training.ete, { reprise: '2026-07-16' });
    assert.deepEqual(model.clubLife.weekProgram.days.map(d => d.kind), ['repos', 'repos', 'repos', 'seance', 'seance', 'repos', 'repos']);
    assert.match(jeu.brut('train', { mode: 'normal' }).error, /congés/);
    assert.match(jeu.brut('calendar_session_add', { date: '2026-07-14', kind: 'strength', label: 'Force' }).error ?? '', /congés/);
    model = jusquau(jeu, model, '2026-07-20');
    assert.equal(model.clubLife.clubSupport.training.ete, undefined);
    assert.equal(model.clubLife.weekProgram.phase.id, 'physique');
    const kinds = model.clubLife.weekProgram.days.map(d => d.kind);
    const prevues = new Set(model.calendarPlanning.sessions.map(s => s.date));
    model.clubLife.weekProgram.days.forEach(d => assert.equal(d.kind === 'repos', !prevues.has(d.date), d.date + ' : repos seulement sans séance'));
    assert.equal(kinds.filter(k => k === 'repos').length, 2, 'deux vrais jours de repos');
    assert.ok(charge(jeu, 6) > 0 && charge(jeu, 5) > 0, 'première semaine : nous et un club géré travaillons');
    assert.equal(charge(jeu, 60), 0, 'club du Pacifique : encore en congés');
    // Internationaux encore absents : aucun travail.
    const absents = model.clubLife.reprise.internationals.filter(p => p.status.startsWith('en congés')).map(p => p.id);
    assert.ok(absents.length > 0);
    const etat = Object.fromEntries(lire(jeu, GROUPE).map(x => [x[0], x]));
    for (const id of absents) assert.equal(etat[id][2], 0, 'international en congés : aucune charge');
    assert.deepEqual(model.clubLife.reprise.options, [], 'le groupe a repris : la date ne se choisit plus');
    assert.match(jeu.brut('reprise_choose', { date: '2026-08-03' }).error, /ne peut plus être modifiée/);
    // « Effectuer la séance » : la semaine se joue, l'été continue, une seule fois.
    const gene = lire(jeu, "(()=>{const p=S.clubs[S.club].players.find(p=>!p.injury&&!p.medicalV68);p.injury=1;return p.id})()");
    model = jeu.regler(jeu.call('auto_lineup'));
    model = jeu.call('train', { mode: 'normal' });
    assert.equal(model.meta.calendarToday, '2026-07-20');
    assert.equal(model.meta.trained, true);
    const suivi = p => lire(jeu, `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(gene)}).${p}`);
    assert.equal(suivi('injury'), 0, 'blessé d’une semaine : soigné par la semaine d’entraînement');
    assert.equal(suivi('medicalV68.stage'), 'reprise', 'l’infirmerie le suit comme en saison');
    const fait = lire(jeu, GROUPE);
    model = jusquau(jeu, model, '2026-07-27');
    assert.deepEqual(lire(jeu, GROUPE), fait, 'semaine déjà jouée : rien de plus au changement de semaine');
    assert.equal(model.meta.trained, false);
    assert.equal(lire(jeu, 'S.reprise.travail??null'), null, 'programme du staff suivi : aucun écart');
    // Sauvegarde et journal : on coupe ici, plus bas on compare.
    // Programme allégé par le manager : le travail manque à la 1re journée.
    for (const s of model.calendarPlanning.sessions.filter(s => s.date >= '2026-07-27' && s.date <= '2026-08-02')) {
      const r = jeu.brut('calendar_session_remove', { sessionId: s.sourceId ?? s.id });
      assert.equal(r.ok, true, r.error); model = r.model;
    }
    assert.equal(model.clubLife.weekProgram.days.some(d => d.kind === 'seance'), false);
    model = jusquau(jeu, model, '2026-08-03');
    const ecart = lire(jeu, 'S.reprise.travail');
    assert.ok(ecart.physique < -2 && ecart.jeu < -1, JSON.stringify(ecart));
    assert.ok(lire(jeu, 'CDPreSaison.ecart(S.reprise).gap') > 0);
    assert.equal(JSON.stringify(model).includes('"travail"'), false, 'l’écran n’en sait rien');
    // Amical : le jour dit le match, la veille reste légère.
    model = jusquau(jeu, model, '2026-08-10');
    const samedi = model.clubLife.weekProgram.days[5];
    assert.deepEqual([samedi.kind, samedi.amical], ['match', true]);
    assert.equal(model.calendarPlanning.camps.semaines[0].jours[5].match.amical, true);
    fs.cpSync(partie, coupure, { recursive: true });
    fs.rmSync(path.join(dossier(coupure), 'profil.lock'), { force: true });
    avant = empreinte(jeu);
    // Ouverture du calendrier : le programme continue jusqu'à la semaine de la 1re journée.
    model = jusquau(jeu, model, '2026-08-24');
    assert.equal(model.meta.preseason, undefined);
    assert.equal(model.clubLife.weekProgram.phase.id, 'fraicheur');
    model = jusquau(jeu, model, '2026-08-31');
    const semaine = model.clubLife.weekProgram.days;
    assert.equal(semaine[5].kind, 'match');
    assert.ok(semaine.filter(d => d.kind === 'seance').length >= 3, 'semaine de la 1re journée : séances dites');
  } finally { jeu.bridge.close(); }
  const lignes = fs.readFileSync(path.join(dossier(coupure), J.FILE), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
  assert.ok(lignes.filter(l => l.c !== 'new_career' && l.c !== 'next_season').every(l => l.preSaison === undefined));
  const reprise = M.ouvrir({ ...options, preSaison: false, dataDir: coupure });
  try {
    reprise.call('snapshot');
    assert.deepEqual(empreinte(reprise), avant, 'reprise par le journal : même carrière');
  } finally { reprise.bridge.close(); }
});

test('une semaine d’un coup ou jour par jour : même groupe', { timeout: 900000 }, () => {
  const jouer = (avance) => {
    const jeu = M.ouvrir({ seed: 99, testVm: true, preSaison: true, mandatoryPress: false });
    try { avance(jeu, jeu.regler(jeu.call('new_career', { ...CARRIERE, club: 5 }))); return lire(jeu, 'S.clubs.map(c=>c.players.map(p=>[p.id,p.condition,p.physicalLoad?.fatigue??0,p.injury,p.dev?.xp??0]))'); } finally { jeu.fermer(); }
  };
  const lent = jouer((jeu, m) => jusquau(jeu, m, '2026-08-03'));
  const vite = jouer((jeu, m) => { for (let i = 0; i < 3; i++) m = jeu.regler(jeu.call('reprise_advance', { fromDate: m.meta.calendarToday, until: 'semaine' })); assert.equal(m.meta.calendarToday, '2026-08-03'); });
  assert.deepEqual(vite, lent);
});

test('partie déjà commencée : le programme arrive à « Nouvelle saison », une blessure longue guérit à sa date', { timeout: 900000 }, () => {
  const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');
  const jeu = M.ouvrir({ seed: 4242, testVm: true, preSaison: true, mandatoryPress: false, internationalCareer: false });
  try {
    jeu.regler(jeu.call('new_career', { ...CARRIERE, club: 9 }));
    // Partie d'avant : ni marque ni séance d'été.
    jeu.bridge.vm.run('delete S.preSaison');
    cloreSaison(code => jeu.bridge.vm.run(code));
    const blesses = lire(jeu, '[S.club,5].map(id=>{const p=[...S.clubs[id].players].filter(p=>p.age<27).sort((a,b)=>b.rating-a.rating)[0];p.injury=26;delete p.commotion;return [id,p.id]})');
    const semaines = lire(jeu, "Math.floor((Date.parse(CDWorldCareer.nextOpening(S))-Date.parse(CDWorldCareer.calendarToday(S)))/604800000)");
    let model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(lire(jeu, 'S.preSaison'), 1);
    assert.equal(model.meta.season, 2);
    assert.ok(model.meta.preseason, 'été vécu dès la reprise du club');
    assert.equal(model.calendarPlanning.preSaison.reprise, model.meta.calendarToday);
    assert.ok(model.clubLife.weekProgram.days.filter(d => d.kind === 'seance').length >= 3, 'séances dès la première semaine');
    const ouverture = model.meta.preseason.opening;
    for (let i = 0; i < 12 && model.meta.preseason; i++) model = jeu.regler(jeu.call('reprise_advance', { fromDate: model.meta.calendarToday, until: 'semaine' }));
    assert.ok(model.meta.calendarToday >= ouverture);
    for (const [club, id] of blesses) {
      const reste = lire(jeu, `S.clubs[${club}].players.find(p=>p.id===${JSON.stringify(id)})?.injury??null`);
      if (reste !== null) assert.equal(reste, Math.max(0, 26 - semaines), 'soin compté une seule fois, club ' + club);
    }
  } finally { jeu.fermer(); }
});

test('carrière d’avant : aucune séance avant l’ouverture', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true, mandatoryPress: false });
  try {
    let model = jeu.regler(jeu.call('new_career', CARRIERE));
    assert.equal(lire(jeu, 'S.preSaison??null'), null);
    assert.equal(model.calendarPlanning.preSaison, undefined);
    const avant = lire(jeu, GROUPE);
    model = jusquau(jeu, model, '2026-07-27');
    assert.deepEqual(lire(jeu, GROUPE), avant);
    assert.equal(model.clubLife.weekProgram.sessionDay, null);
    assert.match(jeu.brut('train', { mode: 'normal' }).error, /ouverture/);
  } finally { jeu.fermer(); }
});
