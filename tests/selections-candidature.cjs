'use strict';
// Postes de sélectionneur « logique FM » (décision de Léo du 07/12/2026), carrières Monde world-champ, règle du jeu
// (posteDirect: false, comme le jeu : aucune prise de poste sans offre) :
//  a. aucune offre au départ, en club comme en sélectionneur seul ; poste libre pris directement : refusé ;
//  b. postuler (un clic) : candidature envoyée, réponse par courrier 1 à 3 semaines plus tard ; réponse favorable = offre
//     acceptée avec les boutons existants ; offre expirée après 21 jours ;
//  c. refus : plus de candidature à ce poste de la saison ;
//  d. offres spontanées rares (≈ 1 saison sur 10 à 50 de réputation, 1 sur 5 à 72, 1 sur 3 à 84), jamais les 3 premiers
//     mois, au plus une par saison ;
//  e. journal coupé rejoué à l'identique ; ligne sans la marque `offresSelections` : règles d'avant (offres d'office).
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
const competitions = require('../native/engine/international-competitions.cjs');
const worldRanking = require('../native/engine/classement-mondial.json');

let racine;
const dossier = nom => { racine ??= fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-candidature-')); return path.join(racine, nom); };
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const JEU = { posteDirect: false };
const offres = model => model.international.jobs.filter(j => j.status === 'offre');
const poste = (model, nation) => model.international.jobs.find(j => j.nation === nation);
const national = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national)'));
const veille = d => new Date(Date.parse(d + 'T00:00:00Z') - 86400000).toISOString().slice(0, 10);
const jours = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);
function avancer(jeu, model, jusque) {
  for (let n = 0; n < 90 && model.meta.calendarToday < jusque; n++) {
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
const selectionneur = jeu => jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));

test('(a) aucune offre au départ ; poste libre pris sans offre : refusé', { timeout: 600000 }, () => {
  const departs = [[4242, 'club'], [99, 'club'], [4242, 'nation'], [901, 'nation']];
  for (const [seed, role] of departs) {
    const jeu = M.ouvrir({ seed, testVm: true, ...JEU });
    try {
      const model = role === 'club' ? jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' })) : selectionneur(jeu);
      const profil = national(jeu);
      assert.deepEqual(offres(model).map(j => j.nation), [], seed + ' ' + role + ' : aucune offre au départ');
      assert.equal(profil.offersAnnounced, undefined, seed + ' ' + role + ' : aucune offre annoncée');
      assert.ok(!profil.mail.some(m => m.id.startsWith('national-offer/')), seed + ' ' + role + ' : aucun courrier d’offre');
      const libre = model.international.jobs.find(j => ['vacant', 'interim'].includes(j.status));
      assert.ok(libre, seed + ' : un poste libre');
      const r = jeu.brut('national_take_job', { role: role === 'club' ? 'dual' : 'nation', nation: libre.nation, confirmed: true });
      assert.equal(r.ok, false, seed + ' ' + role + ' : prise de poste sans offre refusée');
      assert.match(r.error, /offre de la sélection est nécessaire/);
      assert.deepEqual(national(jeu), profil, 'refus sans effet');
    } finally { jeu.fermer(); }
  }
});

// Sélectionneur seul (ENG), graine 4242, réputation 50 : JPN (chances faibles) refusé le 26/07, TGA (élevées) accepté le
// 20/07, URU (élevées) accepté le 21/07, offre jamais prise, expirée le 12/08.
test('(b, c) postuler, réponse 1 à 3 semaines plus tard, offre acceptée ; refus : plus de candidature de la saison ; offre expirée', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true, ...JEU });
  try {
    let model = selectionneur(jeu);
    const depart = model.meta.calendarToday;
    const occupe = model.international.jobs.find(j => j.status === 'en_place');
    assert.equal(jeu.brut('national_apply', { nation: occupe.nation }).ok, false, 'poste occupé : pas de candidature');
    for (const nation of ['JPN', 'TGA', 'URU']) {
      assert.ok(['vacant', 'interim'].includes(poste(model, nation)?.status), nation + ' libre');
      model = jeu.call('national_apply', { nation });
      assert.equal(poste(model, nation).candidature, 'envoyee', nation + ' : candidature envoyée');
    }
    assert.equal(jeu.brut('national_apply', { nation: 'JPN' }).ok, false, 'une seule réponse attendue par poste');
    const envoyees = national(jeu).candidatures;
    for (const c of envoyees) {
      assert.equal(c.envoi, depart);
      assert.ok(jours(c.envoi, c.reponse) >= 7 && jours(c.envoi, c.reponse) <= 21, c.nation + ' : réponse 1 à 3 semaines après (' + c.reponse + ')');
      assert.ok(!Object.keys(c).some(k => /proba|pourcent/i.test(k)));
    }
    const reponse = Object.fromEntries(envoyees.map(c => [c.nation, c.reponse]));
    // Veille de la première réponse : rien n'est arrivé.
    model = avancer(jeu, model, veille(Object.values(reponse).sort()[0]));
    assert.deepEqual(offres(model), [], 'aucune offre avant la réponse');
    model = avancer(jeu, model, reponse.JPN);
    const profil = national(jeu);
    const courrier = nation => profil.mail.find(m => m.nation === nation && m.action === 'national_job' && m.date === reponse[nation]);
    assert.match(courrier('TGA')?.id ?? '', /^national-offer\/2026\/TGA$/, 'courrier d’offre des Tonga daté de la réponse');
    assert.match(courrier('URU')?.id ?? '', /^national-offer\/2026\/URU$/);
    assert.match(courrier('JPN')?.title ?? '', /candidature refusée/, 'courrier de refus daté de la réponse');
    assert.deepEqual(offres(model).map(j => j.nation).sort(), ['TGA', 'URU'], 'réponses favorables : offres');
    assert.equal(poste(model, 'JPN').candidature, 'refusee');
    assert.match(jeu.brut('national_apply', { nation: 'JPN' }).error ?? '', /Candidature impossible/, 'refus : plus de candidature cette saison');
    // Offre acceptée avec les boutons existants (offre liée à l'offre affichée).
    const tga = poste(model, 'TGA');
    assert.ok(tga.offerId);
    model = jeu.call('national_take_job', { role: 'nation', nation: 'TGA', confirmed: true, offerId: tga.offerId });
    assert.equal(model.international.nation, 'TGA', 'poste pris sur l’offre');
    // Offre d'Uruguay jamais prise : expirée 21 jours après la réponse.
    const uru = poste(model, 'URU');
    model = avancer(jeu, model, national(jeu).offersAnnounced.find(o => o.nation === 'URU').expire);
    assert.equal(poste(model, 'URU').status, 'offre', 'offre encore valable le dernier jour');
    model = avancer(jeu, model, '2026-08-12');
    assert.notEqual(poste(model, 'URU').status, 'offre', 'offre expirée');
    assert.equal(poste(model, 'URU').candidature, 'expiree');
    const avant = national(jeu);
    model = jeu.call('national_take_job', { role: 'nation', nation: 'URU', confirmed: true, offerId: uru.offerId });
    assert.equal(model.international.nation, 'TGA', 'offre expirée : sans effet');
    assert.deepEqual(national(jeu), avant);
    assert.equal(jeu.brut('national_take_job', { role: 'nation', nation: 'URU', confirmed: true }).ok, false);
    assert.ok(!national(jeu).offersAnnounced.some(o => o.spontanee), 'aucune offre spontanée les 3 premiers mois');
  } finally { jeu.fermer(); }
});

test('(d) offres spontanées : rares, selon la réputation, jamais les 3 premiers mois, au plus une par saison', { timeout: 600000 }, () => {
  const ids = [...new Set(competitions.COMPETITION_IDS.map(id => competitions.createEdition(id)).flatMap(e => e.teams.map(t => t.id)))];
  const teams = ids.map(id => ({ id, name: id }));
  const rankings = selections.worldRankings(worldRanking.nations, Object.fromEntries(worldRanking.nations.map(r => [r.id, r.points ?? 0])), teams);
  const suivant = d => new Date(Date.parse(d + 'T00:00:00Z') + 86400000).toISOString().slice(0, 10);
  const part = (reputation, debut = '2026-07-01') => {
    let avec = 0, saisons = 0;
    for (let seed = 1; seed <= 150; seed++) for (const year of [2027, 2028]) {
      saisons++;
      let n = 0;
      for (let d = year + '-07-01'; d <= (year + 1) + '-06-30'; d = suivant(d)) {
        const jobs = selections.jobBoard({ teams, rankings, seed, date: d, reputation, offres: false });
        if (selections.offreSpontanee({ jobs, seed, date: d, reputation, debut })) n++;
      }
      assert.ok(n <= 1, 'au plus une offre spontanée par saison');
      if (n) avec++;
    }
    return avec / saisons;
  };
  const mesures = { 50: part(50), 72: part(72), 84: part(84) };
  assert.ok(mesures[50] >= 0.05 && mesures[50] <= 0.15, 'réputation 50 : ' + mesures[50]);
  assert.ok(mesures[72] >= 0.14 && mesures[72] <= 0.27, 'réputation 72 : ' + mesures[72]);
  assert.ok(mesures[84] >= 0.27 && mesures[84] <= 0.44, 'réputation 84 : ' + mesures[84]);
  // Jamais les 3 premiers mois : carrière commencée le jour même du tirage.
  for (let seed = 1; seed <= 150; seed++) for (const year of [2027, 2028]) {
    for (let d = year + '-07-01'; d <= (year + 1) + '-06-30'; d = suivant(d)) {
      const jobs = selections.jobBoard({ teams, rankings, seed, date: d, reputation: 95, offres: false });
      if (!selections.offreSpontanee({ jobs, seed, date: d, reputation: 95, debut: '2020-01-01' })) continue;
      const debut = new Date(Date.parse(d + 'T00:00:00Z') - 80 * 86400000).toISOString().slice(0, 10);
      assert.equal(selections.offreSpontanee({ jobs, seed, date: d, reputation: 95, debut }), null, 'pas d’offre 80 jours après le début');
    }
  }
  // Poste choisi : libre, sans candidature, exigence au moins 10 sous la réputation.
  const jobs = [{ nation: 'A', status: 'vacant', tier: 1, reputationRequired: 70 }, { nation: 'B', status: 'en_place', tier: 2, reputationRequired: 40 },
    { nation: 'C', status: 'interim', tier: 3, reputationRequired: 50, candidature: 'refusee' }, { nation: 'D', status: 'vacant', tier: 4, reputationRequired: 61 }];
  for (let seed = 1; seed <= 400; seed++) {
    const year = 2027;
    for (let d = year + '-09-01'; d <= (year + 1) + '-05-31'; d = suivant(d)) {
      const choisi = selections.offreSpontanee({ jobs, seed, date: d, reputation: 72, debut: '2020-01-01' });
      if (choisi) assert.equal(choisi.nation, 'D');
    }
  }

  // Dans la carrière : tirage forcé chaque jour (crochet sur le module) ; une offre, et une seule pour la saison.
  const reel = selections.offreSpontanee;
  const jeu = M.ouvrir({ seed: 99, testVm: true, ...JEU });
  try {
    let model = selectionneur(jeu);
    selections.offreSpontanee = args => args.jobs.find(j => ['vacant', 'interim'].includes(j.status)) ?? null;
    model = avancer(jeu, model, '2026-07-15');
    const recues = national(jeu).offersAnnounced.filter(o => o.spontanee);
    assert.equal(recues.length, 1, 'une seule offre spontanée dans la saison');
    assert.ok(offres(model).some(j => j.nation === recues[0].nation && j.offerId), 'offre spontanée acceptable');
    assert.ok(national(jeu).mail.some(m => m.id === 'national-offer/2026/' + recues[0].nation && m.date === '2026-07-14'));
  } finally { selections.offreSpontanee = reel; jeu.fermer(); }
});

// Club 102, graine 4242 (réputation 72) : en avant-saison, la carrière internationale reste datée de l'ouverture (17/08)
// mais candidature, réponse et offre suivent le jour du jeu ; l'offre se prend en double poste sans tirage de la graine.
test('(f) avant-saison d’un club : réponse au jour du jeu, offre prise en double poste', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true, ...JEU });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    assert.ok(model.meta.preseason, 'avant-saison');
    const today = model.meta.calendarToday;
    assert.ok(national(jeu).career.date > today, 'sélections datées de l’ouverture');
    model = jeu.call('national_apply', { nation: 'TGA' });
    const { envoi, reponse } = national(jeu).candidatures[0];
    assert.equal(envoi, today, 'candidature datée du jour du jeu');
    model = avancer(jeu, model, veille(reponse));
    assert.equal(poste(model, 'TGA').candidature, 'envoyee');
    model = avancer(jeu, model, reponse);
    assert.ok(model.meta.preseason && model.meta.calendarToday === reponse, 'toujours en avant-saison');
    const offre = poste(model, 'TGA');
    assert.equal(offre.status, 'offre', 'réponse favorable reçue au jour du jeu');
    assert.ok(model.international.mail.some(m => m.id === offre.offerId && m.date === reponse), 'courrier d’offre visible ce jour');
    const graine = jeu.bridge.vm.seed();
    model = jeu.call('national_take_job', { nation: 'TGA', role: 'dual', confirmed: true, offerId: offre.offerId });
    assert.equal(model.international.nation, 'TGA');
    assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage de la graine');
  } finally { jeu.fermer(); }
});

// Partie journalisée (sélectionneur seul ENG, graine 4242) : candidatures le 13/07, avance au 27/07 (réponses des Tonga, de
// l'Uruguay et du Japon), coupée avant sa sauvegarde complète suivante. `ancien` : drapeau de rejeu d'avant posé avant
// chaque commande (règles d'avant, comme main), carrière de club 102 nommée sur une offre d'office.
function partieCoupee(dir, ancien) {
  const jeu = E.ouvrir(path.join(dir, 'partie'), { savePolicy: 'mois', deferredCommits: false, ...JEU });
  try {
    let model;
    if (ancien) {
      const handle = jeu.bridge.handle;
      jeu.bridge.handle = function () { jeu.bridge.vm.run('globalThis.nativeAncienOffresSelections=true'); return handle.apply(this, arguments); };
      model = avancer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' })), '2026-07-15');
      const prise = offres(model)[0];
      model = jeu.call('national_take_job', { role: 'nation', nation: prise.nation, confirmed: true, offerId: prise.offerId });
    } else {
      model = selectionneur(jeu);
      for (const nation of ['JPN', 'TGA', 'URU']) model = jeu.call('national_apply', { nation });
    }
    jeu.call('save');
    model = avancer(jeu, model, ancien ? '2026-07-22' : '2026-07-27');
    const out = { empreinte: E.empreinte(jeu), national: jeu.bridge.vm.run('JSON.stringify(S.national)'), offres: offres(model).map(j => j.nation),
      coupe: path.join(dir, 'coupe'), copie: path.join(dir, 'copie') };
    E.couper(path.join(dir, 'partie'), out.coupe);
    E.couper(path.join(dir, 'partie'), out.copie);
    out.lignes = E.lignes(out.coupe);
    return out;
  } finally { jeu.bridge.close(); }
}
const actions = partie => partie.lignes.filter(l => typeof l.c === 'string');
const reprendre = dir => {
  const jeu = E.ouvrir(dir, JEU);
  try { const m = jeu.call('snapshot'); return { n: m.meta.autosave.notice, e: E.empreinte(jeu), national: jeu.bridge.vm.run('JSON.stringify(S.national)') }; }
  finally { jeu.bridge.close(); }
};

test('(e) journal coupé rejoué à l’identique ; ligne sans marque : règles d’avant', { timeout: 1800000 }, () => {
  const neuve = partieCoupee(dossier('e-neuve'), false);
  assert.ok(actions(neuve).length >= 5 && actions(neuve).every(l => l.offresSelections === true), 'lignes marquées offresSelections : ' +
    JSON.stringify(actions(neuve).map(l => l.c + (l.offresSelections ? '' : ' (sans marque)'))));
  const profil = JSON.parse(neuve.national);
  assert.deepEqual(profil.candidatures.map(c => c.nation + ':' + c.resultat), ['JPN:refusee', 'TGA:acceptee', 'URU:acceptee'], 'réponses dans le journal');
  const b = reprendre(neuve.coupe);
  assert.deepEqual([b.n?.replayed, b.n?.alert], [actions(neuve).length, false], b.n?.text);
  assert.deepEqual([b.e, b.national], [neuve.empreinte, neuve.national], 'reprise identique à la partie continue');

  // Règles d'avant (lignes de main) : offres d'office, aucune candidature ; journal sans la marque rejoué à l'identique.
  const main = partieCoupee(dossier('e-main'), true);
  const ancien = JSON.parse(main.national);
  assert.ok(ancien.offersAnnounced.length >= 1 && !ancien.candidatures, 'règles d’avant : offres d’office');
  assert.ok(!ancien.offersAnnounced.some(o => o.expire), 'règles d’avant : offres sans échéance');
  fs.writeFileSync(path.join(E.profil(main.coupe), 'journal-actions.jsonl'), main.lignes.map(l => { const { offresSelections, ...reste } = l; return JSON.stringify(reste) + '\n'; }).join(''));
  const c = reprendre(main.coupe);
  assert.deepEqual([c.n?.replayed, c.n?.alert], [actions(main).length, false], c.n?.text);
  assert.deepEqual([c.e, c.national], [main.empreinte, main.national], 'lignes sans marque : partie identique aux règles d’avant');
  // Lignes de la partie neuve privées de la marque : rejouées avec les règles d'avant, la partie diverge (aucune réponse).
  fs.writeFileSync(path.join(E.profil(neuve.copie), 'journal-actions.jsonl'), neuve.lignes.map(l => { const { offresSelections, ...reste } = l; return JSON.stringify(reste) + '\n'; }).join(''));
  const d = reprendre(neuve.copie);
  assert.ok(JSON.parse(d.national).candidatures.every(c => !c.resultat), 'sans la marque : aucune réponse de candidature');
});

// Le jeu lance le moteur comme un programme (engine_bridge.gd). Aucune variable d'environnement n'y ouvre la prise
// directe d'un poste ; seul l'argument du harnais le fait, et le jeu livré (sans « editor ») ne le pose jamais.
test('(g) moteur lancé comme dans le jeu : poste libre refusé sans candidature, même avec les variables de harnais', { timeout: 900000 }, () => {
  const { spawnSync } = require('node:child_process');
  const worker = path.join(__dirname, '../native/engine/worker.cjs');
  const session = (profil, commandes, args = []) => {
    const input = commandes.map((commande, i) => JSON.stringify({ id: i + 1, ...commande })).join('\n') + '\n';
    const r = spawnSync(process.execPath, ['--max-old-space-size=2048', worker, '--data-dir', dossier(profil), ...args], {
      input, encoding: 'utf8', maxBuffer: 256 * 1024 * 1024, timeout: 600000,
      env: { ...process.env, CD_GODOT_SEED: '4242', CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_HARNAIS_POSTE_DIRECT: '1' },
    });
    assert.equal(r.status, 0, r.stderr);
    return r.stdout.trim().split('\n').map(ligne => JSON.parse(ligne));
  };
  // Sélectionneur seul : aucun rendez-vous de club n'interrompt la commande.
  const creation = { command: 'new_career', payload: { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' } };
  const fin = { command: 'shutdown', payload: {} };
  const cree = session('jeu/PrototypeGodot', [creation, fin])[0];
  assert.equal(cree.ok, true, cree.error);
  const libre = cree.model.international.jobs.find(job => ['vacant', 'interim'].includes(job.status));
  const prise = { command: 'national_take_job', payload: { nation: libre.nation, role: 'nation', confirmed: true } };
  const refus = session('jeu/PrototypeGodot', [prise, fin])[0];
  assert.equal(refus.ok, false, 'le jeu ne laisse pas prendre un poste sans offre');
  assert.match(refus.error, /offre de la sélection est nécessaire/);
  const harnais = session('harnais/PrototypeGodot', [creation, prise, fin], ['--harnais-poste-direct']);
  assert.equal(harnais[1].ok, true, harnais[1].error);
  const pont = fs.readFileSync(path.join(__dirname, '../native/godot/engine_bridge.gd'), 'utf8');
  assert.match(pont, /if OS\.has_feature\("editor"\) and OS\.get_environment\("CD_HARNAIS_POSTE_DIRECT"\) == "1":\s+arguments\.append\("--harnais-poste-direct"\)/);
  assert.equal(pont.split('--harnais-poste-direct').length, 2, 'l’argument n’est posé qu’à cet endroit');
});
