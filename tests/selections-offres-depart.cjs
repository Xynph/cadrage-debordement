'use strict';
// Offres de poste de sélectionneur (décisions du directeur du 07/12/2026), carrières Monde world-champ :
//  a. sélectionneur seul à la création : réputation de 50 (et non celle du club bouche-trou), aucune offre hors de portée,
//     toujours au moins une offre (offre garantie : poste ouvert le plus accessible, annoncé et figé) ;
//  b. manager de club nommé sélectionneur seul : réputation du club gardée (chances inchangées), après sauvegarde et
//     reprise ; reprise d'un club : réputation du club ;
//  c. offre acceptée : aucune autre nation promue offre à sa place (double poste et sélection seule) ;
//  d. ancienne partie (sans réputation gardée ni marque `garde`) : comportement d'avant ; journal sans la marque
//     `offresSelections` rejoué à l'identique avec les règles d'avant.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');
const selections = require('../native/engine/international-selections.cjs');

let racine;
const dossier = nom => { racine ??= fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-offres-depart-')); return path.join(racine, nom); };
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const offres = model => model.international.jobs.filter(j => j.status === 'offre');
const national = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national)'));
function avancer(jeu, model, jusque) {
  for (let n = 0; n < 60 && model.meta.calendarToday < jusque; n++) {
    model = jeu.regler(model);
    const cur = model.international?.currentManagedFixture;
    if (cur && cur.result === null && ['nation', 'dual'].includes(model.international.role)) {
      if (model.international.feuille?.mode !== 'vides') model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
      model = jeu.call('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id });
      continue;
    }
    if (model.meta.calendarCadence?.matchReady && model.next) { model = M.jouerLeMatch(jeu, model); continue; }
    model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  }
  return jeu.regler(model);
}
const clubAu15 = (seed, dataDir) => {
  const jeu = M.ouvrir({ seed, testVm: true, ...(dataDir ? { dataDir } : {}) });
  const model = avancer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' })), '2026-07-15');
  return { jeu, model };
};

test('(a) sélectionneur seul : réputation 50 à la création, offres à portée, au moins une offre', { timeout: 600000 }, () => {
  for (const seed of [4242, 99, 901]) {
    const jeu = M.ouvrir({ seed, testVm: true });
    try {
      const model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' });
      assert.equal(model.international.managerReputation, 50, seed + ' : réputation du débutant');
      const liste = offres(model);
      assert.ok(liste.length >= 1, seed + ' : au moins une offre');
      for (const job of liste) assert.ok(job.reputationRequired <= 50, seed + ' : offre hors de portée ' + job.nation + ' (' + job.reputationRequired + ')');
      const figees = national(jeu).offersAnnounced.map(o => o.nation).sort();
      assert.deepEqual(figees, liste.map(j => j.nation).sort(), seed + ' : offres annoncées et figées à la création');
    } finally { jeu.fermer(); }
  }
  // Aucun poste à portée (tableau des postes rendu inaccessible pendant la création) : une offre garantie, la plus accessible.
  const jobBoard = selections.jobBoard;
  let ouverts = null;
  selections.jobBoard = args => { const rows = jobBoard({ ...args, reputation: -1000 }); ouverts ??= rows.filter(r => r.status !== 'en_place'); return rows; };
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model;
    try { model = jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }); } finally { selections.jobBoard = jobBoard; }
    const attendue = ouverts.slice().sort((a, b) => a.reputationRequired - b.reputationRequired || a.tier - b.tier || (a.nation < b.nation ? -1 : 1))[0];
    const liste = offres(model);
    assert.deepEqual(liste.map(j => j.nation), [attendue.nation], 'une seule offre garantie : le poste ouvert le plus accessible');
    assert.ok(liste[0].offerId, 'offre garantie acceptable depuis l’onglet Offres');
    const profil = national(jeu);
    assert.deepEqual(profil.offersAnnounced.map(o => o.nation), [attendue.nation], 'offre garantie figée');
    assert.ok(profil.mail.some(m => m.id === 'national-offer/2026/' + attendue.nation), 'courrier de l’offre garantie');
    // Reste offre les jours suivants (valeurs figées), même hors de portée.
    model = avancer(jeu, model, '2026-07-16');
    assert.ok(offres(model).some(j => j.nation === attendue.nation), 'offre garantie toujours affichée');
  } finally { jeu.fermer(); }
});

test('(b) club nommé sélectionneur seul : réputation gardée, après reprise ; reprise d’un club : réputation du club', { timeout: 600000 }, () => {
  const dataDir = dossier('b');
  let { jeu, model } = clubAu15(4242, dataDir);
  let nation, chances, reputation;
  try {
    reputation = model.international.managerReputation;
    assert.ok(reputation > 60, 'club 102 : réputation de club (' + reputation + ')');
    nation = offres(model)[0].nation;
    chances = new Map(model.international.jobs.filter(j => j.chance && j.nation !== nation).map(j => [j.nation, j.chance]));
    model = jeu.call('national_take_job', { role: 'nation', nation, confirmed: true, offerId: offres(model)[0].offerId });
    assert.equal(model.international.role, 'nation');
    assert.equal(model.international.managerReputation, reputation, 'réputation gardée après la nomination');
    assert.equal(national(jeu).reputationGardee, reputation, 'réputation mémorisée dans le profil');
    for (const job of model.international.jobs) if (chances.has(job.nation) && job.chance) {
      assert.equal(job.chance, chances.get(job.nation), 'chances inchangées : ' + job.nation);
    }
    model = avancer(jeu, model, '2026-07-18');
    assert.equal(model.international.managerReputation, reputation, 'réputation gardée les jours suivants');
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  jeu = M.ouvrir({ seed: 4242, testVm: true, dataDir });
  try {
    model = jeu.call('snapshot');
    assert.equal(model.international.role, 'nation');
    assert.equal(model.international.managerReputation, reputation, 'réputation gardée après sauvegarde et reprise');
    // Reprise d'un club (mandat de club rendu) : la réputation du club redevient la source.
    jeu.bridge.vm.run('S.national.role.club=true');
    const club = jeu.bridge.vm.run('Math.max(0,Math.min(100,Math.round(managerMobilityProfile())))');
    assert.equal(jeu.call('snapshot').international.managerReputation, club, 'réputation du club repris');
  } finally { jeu.bridge.close(); }
});

test('(c) offre acceptée : aucune autre nation promue à sa place', { timeout: 900000 }, () => {
  for (const role of ['dual', 'nation']) {
    let { jeu, model } = clubAu15(77);
    try {
      const avant = offres(model);
      assert.equal(avant.length, 3, role + ' : trois offres avant la décision');
      const prise = avant[0];
      model = jeu.call('national_take_job', { role, nation: prise.nation, confirmed: true, offerId: prise.offerId });
      const permises = new Set(avant.map(j => j.nation));
      for (const jour of ['2026-07-15', '2026-07-20', '2026-07-27']) {
        if (jour > '2026-07-15') model = avancer(jeu, model, jour);
        const promues = offres(model).filter(j => !permises.has(j.nation)).map(j => j.nation);
        assert.deepEqual(promues, [], role + ' ' + model.meta.calendarToday + ' : nation promue offre');
        assert.ok(!national(jeu).offersAnnounced.some(o => !permises.has(o.nation)), role + ' : aucune offre nouvelle annoncée');
      }
      assert.equal(national(jeu).offersAnnounced.find(o => o.nation === prise.nation).garde, true, 'offre acceptée marquée');
    } finally { jeu.fermer(); }
  }
});

// Partie journalisée (club 102, graine 77) : nommé sélectionneur seul sur une offre le 15/07, avance au 22/07, coupée avant
// sa prochaine sauvegarde complète. `ancien` : drapeau de rejeu posé avant chaque commande (comme main l'aurait jouée).
function partieCoupee(dir, ancien) {
  const jeu = E.ouvrir(path.join(dir, 'partie'), { savePolicy: 'mois', deferredCommits: false });
  try {
    if (ancien) {
      const handle = jeu.bridge.handle;
      jeu.bridge.handle = function () { jeu.bridge.vm.run('globalThis.nativeAncienOffresSelections=true'); return handle.apply(this, arguments); };
    }
    let model = avancer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' })), '2026-07-15');
    jeu.call('save');
    const prise = offres(model)[0];
    model = jeu.call('national_take_job', { role: 'nation', nation: prise.nation, confirmed: true, offerId: prise.offerId });
    model = avancer(jeu, model, '2026-07-22');
    const out = { empreinte: E.empreinte(jeu), national: jeu.bridge.vm.run('JSON.stringify(S.national)'), reputation: model.international.managerReputation,
      offres: offres(model).map(j => j.nation), coupe: path.join(dir, 'coupe') };
    E.couper(path.join(dir, 'partie'), out.coupe);
    out.lignes = E.lignes(out.coupe);
    return out;
  } finally { jeu.bridge.close(); }
}
const actions = partie => partie.lignes.filter(l => typeof l.c === 'string');
const reprendre = dir => {
  const jeu = E.ouvrir(dir);
  try { const m = jeu.call('snapshot'); return { n: m.meta.autosave.notice, e: E.empreinte(jeu), national: jeu.bridge.vm.run('JSON.stringify(S.national)') }; }
  finally { jeu.bridge.close(); }
};

test('(d) ancienne partie : comportement d’avant, journal rejoué à l’identique', { timeout: 1800000 }, () => {
  const neuve = partieCoupee(dossier('d-neuve'), false);
  assert.ok(actions(neuve).length >= 3 && actions(neuve).every(l => l.offresSelections === true), 'lignes marquées offresSelections');
  // La nomination (national_take_job) est suivie d'une sauvegarde complète (worker.cjs, SYNC_COMMANDS) : les jours d'après,
  // offres annoncées comprises, sont rejoués depuis le journal.
  assert.ok(!neuve.lignes.some(l => l.c === 'national_take_job'), 'nomination dans la sauvegarde complète');
  const b = reprendre(neuve.coupe);
  assert.deepEqual([b.n?.replayed, b.n?.alert], [actions(neuve).length, false], b.n?.text);
  assert.deepEqual([b.e, b.national], [neuve.empreinte, neuve.national], 'reprise identique à la partie continue');

  // Partie jouée avec les règles d'avant, journal sans la marque (lignes de main) : rejouée à l'identique.
  const main = partieCoupee(dossier('d-main'), true);
  assert.equal(main.reputation, 50, 'règles d’avant : réputation 50 sans club');
  assert.ok(!JSON.parse(main.national).reputationGardee, 'règles d’avant : aucune réputation gardée');
  assert.ok(!JSON.parse(main.national).offersAnnounced.some(o => o.garde), 'règles d’avant : offre acceptée sans marque');
  assert.notEqual(main.national, neuve.national, 'les nouvelles règles changent les offres');
  fs.writeFileSync(path.join(E.profil(main.coupe), 'journal-actions.jsonl'), main.lignes.map(l => { const { offresSelections, ...reste } = l; return JSON.stringify(reste) + '\n'; }).join(''));
  const c = reprendre(main.coupe);
  assert.deepEqual([c.n?.replayed, c.n?.alert], [actions(main).length, false], c.n?.text);
  assert.deepEqual([c.e, c.national], [main.empreinte, main.national], 'lignes sans marque : partie identique aux règles d’avant');

  // Ancienne partie poursuivie avec cette version (aucune réputation gardée, offre acceptée sans marque) : comme avant.
  const jeu = E.ouvrir(main.coupe);
  try {
    let model = jeu.call('snapshot');
    assert.equal(model.international.managerReputation, 50, 'ancienne partie : réputation 50');
    model = avancer(jeu, model, '2026-07-24');
    assert.equal(model.international.managerReputation, 50);
    assert.ok(!jeu.bridge.vm.run('JSON.stringify(S.national.offersAnnounced)').includes('garde'), 'ancienne offre acceptée inchangée');
  } finally { jeu.bridge.close(); }
});
