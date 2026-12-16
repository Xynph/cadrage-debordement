'use strict';
// Recherche ciblée « comme FM » (16/12/2026, maquettes captures/recrutement-clair/tour2) : réponse à date fixe, avant-saison
// comprise ; deux recruteurs = deux recherches en même temps (choix provisoire) ; joueurs trouvés en note estimée, pas
// observés (choix provisoire) ; résultats rattachés à leur recherche et gardés ; écarter et supprimer ; courrier nominatif ;
// aucun doublon ; critères salaire, origine et type. Base des joueurs (commande en lecture base_joueurs). Carrière Monde.
// Journal : marque `rechercheFM` (sans elle, l'ancienne recherche, rejouée à l'identique).
process.env.CD_HARNAIS_COURRIER_LU = '1';
const { test } = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const CLUB = 29;
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')'));
const courriers = (jeu, re) => lire(jeu, 'S.manager.inbox').filter(m => re.test(m.title));
const jusquAu = (jeu, model, jour) => {
  while (model.meta.calendarToday < jour) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  return model;
};
const base = { maxAge: 35, budget: 10000000, maxWage: 100000, confirmed: true, minNote: 0, minPotential: 0, minAge: 18 };
const centre = scouts => ({ ...base, family: 7, position: 12, priority: 'prioritaire', scouts });
const ailier = scouts => ({ ...base, family: 6, position: 11, priority: 'standard', scouts });
const rc = model => model.clubLife.rechercheCiblee;
const recherche = (model, id) => rc(model).recherches.find(r => r.id === id);

function preparer(t) {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-recherche-fm-'));
  let jeu = ouvrir({ testVm: true, dataDir });
  t.after(() => { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); });
  const model = jeu.regler(jeu.call('new_career', { club: CLUB, mode: 'world-champ' }));
  return { get jeu() { return jeu; }, model, recharger() { jeu.fermer(); jeu = ouvrir({ testVm: true, dataDir }); return jeu.call('snapshot'); } };
}

test('avant-saison : deux recruteurs, deux recherches en même temps, réponse au jour annoncé, joueurs nommés et estimés', t => {
  const partie = preparer(t);
  let { model } = partie, jeu = partie.jeu;
  assert.equal(model.meta.calendarToday, '2026-07-13');
  const scouts = rc(model).recruteurs.map(x => x.id);
  assert.ok(scouts.length >= 2, 'deux recruteurs au club');
  assert.equal(rc(model).capacite, scouts.length > 4 ? 4 : scouts.length, 'capacité = nombre de recruteurs');
  assert.equal(rc(model).previsions.prioritaire, '2026-07-20');
  model = jeu.call('scout_mission', centre([scouts[0]]));
  model = jeu.call('scout_mission', ailier([scouts[1]]));
  const [b, a] = rc(model).recherches;
  assert.deepEqual([a.maillot, a.statut, a.envoi, a.debut, a.retour], [12, 'en-cours', '2026-07-13', '2026-07-13', '2026-07-20']);
  assert.deepEqual([b.maillot, b.statut, b.envoi, b.retour], [11, 'en-cours', '2026-07-13', '2026-07-27'], 'la 2e ne fait pas la queue');
  assert.equal(rc(model).enCours, 2);
  assert.match(courriers(jeu, /^Recherche confiée/).map(m => m.body).join('|'), /20 juillet/, 'la confirmation annonce le vrai jour');
  model = jusquAu(jeu, model, '2026-07-19');
  assert.equal(recherche(model, a.id).statut, 'en-cours', 'dimanche : rien encore');
  model = jusquAu(jeu, model, '2026-07-20');
  const finie = recherche(model, a.id);
  assert.deepEqual([finie.statut, finie.recu], ['terminee', '2026-07-20']);
  assert.ok(finie.resultats.length >= 1 && finie.resultats.length <= 3, 'Prioritaire : 3 joueurs au plus');
  const stades = lire(jeu, '[...nativeKnowledge.stages(S)]').reduce((m, [k, v]) => m.set(k, v), new Map());
  for (const r of finie.resultats) {
    assert.ok(Number.isInteger(r.noteEstimee) && r.noteEstimee >= 15 && r.noteEstimee <= 99, 'note estimée');
    assert.equal(r.rating, undefined, 'jamais la vraie note');
    assert.equal(stades.has(r.playerId), false, 'trouvé = pas observé');
    assert.equal(r.suivi, null);
    assert.equal(r.trouveLe, '2026-07-20');
    assert.ok(['recommande', 'jeune-a-suivre', 'a-observer', 'complement'].includes(r.conseil));
  }
  const lettre = courriers(jeu, /^Recherche ciblée/)[0];
  for (const r of finie.resultats) assert.ok(lettre.body.includes(r.nom), 'le courrier nomme ' + r.nom);
  // Rechargement : la recherche en cours et les résultats restent.
  model = partie.recharger(); jeu = partie.jeu;
  assert.deepEqual(recherche(model, a.id).resultats.map(r => r.playerId), finie.resultats.map(r => r.playerId));
  assert.equal(recherche(model, b.id).statut, 'en-cours');
  model = jusquAu(jeu, model, '2026-07-27');
  const ailes = recherche(model, b.id);
  assert.equal(ailes.statut, 'terminee');
  const ids = finie.resultats.map(r => r.playerId);
  assert.ok(ailes.resultats.every(r => !ids.includes(r.playerId)), 'aucun doublon d’une recherche à l’autre');
  // Écarter, puis remettre ; supprimer.
  const x = finie.resultats[0].playerId;
  model = jeu.call('recherche_ecarter', { id: a.id, playerId: x });
  assert.equal(recherche(model, a.id).resultats.find(r => r.playerId === x).ecarte, true);
  model = jeu.call('recherche_ecarter', { id: a.id, playerId: x, ecarte: false });
  assert.equal(recherche(model, a.id).resultats.find(r => r.playerId === x).ecarte, false);
  assert.equal(jeu.brut('recherche_ecarter', { id: a.id, playerId: 'inconnu' }).ok, false);
  model = jeu.call('recherche_supprimer', { id: a.id });
  assert.equal(recherche(model, a.id), undefined);
  // Même recherche relancée : jamais les joueurs déjà trouvés (même supprimés).
  model = jeu.call('scout_mission', centre([scouts[0]]));
  const relance = rc(model).recherches[0];
  model = jusquAu(jeu, model, '2026-08-03');
  const r2 = recherche(model, relance.id);
  assert.equal(r2.statut, 'terminee');
  assert.ok(r2.resultats.every(r => !ids.includes(r.playerId)), 'aucun joueur déjà trouvé');
  // On l'observe ensuite avec la commande existante.
  if (r2.resultats.length) {
    const p = r2.resultats[0].playerId;
    model = jeu.call('observe_player', { playerId: p, confirmed: true, context: { season: model.meta.season, week: model.meta.week, club: CLUB } });
    assert.ok(model.meta.calendarToday);
  }
});

test('capacité : un seul recruteur envoyé par recherche, la 3e attend une place libre et annonce son vrai jour', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  const scouts = rc(model).recruteurs.map(x => x.id), n = Math.min(4, scouts.length);
  for (let i = 0; i < n; i++) model = jeu.call('scout_mission', { ...ailier([scouts[i]]), position: i % 2 ? 14 : 11 });
  assert.equal(rc(model).enCours, n);
  if (n < 4) {
    model = jeu.call('scout_mission', centre([scouts[0]]));
    const attente = rc(model).recherches[0];
    assert.equal(attente.statut, 'en-attente');
    assert.equal(attente.retour, '2026-08-03', 'place libre le 27 juillet, puis une semaine');
    assert.match(courriers(jeu, /^Recherche confiée/)[0].body, /3 août/, 'courrier le plus récent');
  }
  while (rc(model).recherches.length < 4) model = jeu.call('scout_mission', centre([scouts[0]]));
  assert.equal(jeu.brut('scout_mission', centre([scouts[0]])).ok, false, '4 recherches au plus');
});

test('critères : salaire, origine, type ; joker refusé sans blessé', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  const scouts = rc(model).recruteurs.map(x => x.id);
  const types = Object.fromEntries(rc(model).types.map(x => [x.id, x]));
  assert.equal(types.joker.ouvert, false, 'aucun blessé : joker fermé');
  assert.equal(jeu.brut('scout_mission', { ...centre([scouts[0]]), types: ['joker'] }).ok, false, 'joker refusé sans blessé');
  assert.equal(jeu.brut('scout_mission', { ...centre([scouts[0]]), origine: 'martiens' }).ok, false);
  assert.equal(jeu.brut('scout_mission', { ...centre([scouts[0]]), types: [] }).ok, false);
  model = jeu.call('scout_mission', { ...centre([scouts[0]]), maxWage: 6000, origine: 'etrangers', types: ['transfert'] });
  const id = rc(model).recherches[0].id;
  assert.deepEqual(rc(model).recherches[0].criteres.types, ['transfert']);
  model = jusquAu(jeu, model, '2026-07-20');
  const res = recherche(model, id).resultats;
  assert.ok(res.length >= 1, 'des étrangers sous contrat à moins de 6 000 €');
  const nations = lire(jeu, JSON.stringify(res.map(r => r.playerId)) + '.map(id=>nativeFacts.origin(id,S.clubs.flatMap(c=>c.players).find(p=>p.id===id)))');
  for (const [i, r] of res.entries()) {
    assert.ok(r.salaire <= 6000, 'salaire maximum tenu');
    assert.notEqual(r.clubId, null, 'transfert : sous contrat');
    assert.notEqual(nations[i], 'FRA', 'étranger');
    assert.ok(r.voies.includes('transfert'));
  }
});

test('rapport d’un joueur sous contrat dans un autre club : pas annoncé « disparu »', t => {
  const partie = preparer(t), jeu = partie.jeu;
  const p = lire(jeu, 'S.clubs.find(c=>c.id!==S.club&&c.players.length).players.map(p=>({id:p.id,club:S.clubs.find(c=>c.players.includes(p)).id}))[0]');
  jeu.bridge.vm.run(`S.manager.reports.unshift({id:'report-9002',mission:'mission-9002',playerId:${JSON.stringify(p.id)},name:'x',pos:'Centre',family:7,age:25,note:60,potential:60,salary:5000,price:100000,grade:'B',week:S.economy.week,season:S.season,cible:{connu:false,club:${p.club},maillot:12}})`);
  const rapport = jeu.call('snapshot').decisions.recruitment.reports.find(r => r.playerId === p.id);
  assert.equal(rapport.assessment.available, true, 'sous contrat ailleurs : identifié');
  assert.doesNotMatch(rapport.assessment.availability, /plus identifié/);
});

test('base des joueurs : une ligne par joueur, note estimée stable, compacte et rapide', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  const t0 = Date.now(); const b = jeu.call('base_joueurs').baseJoueurs; const ms = Date.now() - t0;
  const poids = JSON.stringify(b).length;
  console.log('base_joueurs : ' + b.lignes.length + ' lignes, ' + poids + ' octets, ' + ms + ' ms');
  assert.deepEqual(b.colonnes, ['id', 'club', 'nation', 'jiff', 'blesse', 'noteEstimee', 'suivi']);
  const total = lire(jeu, 'S.clubs.reduce((n,c)=>n+c.players.length,0)+managerPool().length');
  assert.ok(b.lignes.length >= total - 5 && b.lignes.length <= total, 'tous les joueurs, une fois');
  assert.equal(new Set(b.lignes.map(l => l[0])).size, b.lignes.length);
  assert.ok(poids < 450000, 'poids raisonnable');
  const nous = new Set(lire(jeu, 'S.clubs[S.club].players.map(p=>p.id)'));
  for (const l of b.lignes) {
    assert.ok(l[1] === null || b.clubs[l[1]], 'club connu');
    assert.ok(typeof l[2] === 'string' && b.nations[l[2]], 'nation nommée');
    if (nous.has(l[0])) assert.equal(l[5], null, 'nos joueurs : pas d’estimation');
  }
  const autres = b.lignes.filter(l => l[1] !== null && !nous.has(l[0]));
  assert.ok(autres.every(l => Number.isInteger(l[5])), 'autres clubs : note estimée');
  assert.ok(Object.values(b.clubs).every(c => c.nom && typeof c.championnat === 'string'));
  // Même estimation que l'onglet Prêts.
  const prets = jeu.call('prets_entrants_sheet').pretsEntrantsSheet;
  const parId = new Map(b.lignes.map(l => [l[0], l]));
  for (const c of (prets.candidats || []).slice(0, 10)) if (c.noteEstimee !== undefined) assert.equal(parId.get(c.playerId)[5], c.noteEstimee, 'même note estimée que les Prêts');
  // Lecture seule : rien n'a changé.
  assert.equal(jeu.call('snapshot').meta.calendarToday, model.meta.calendarToday);
});

test('journal : marque écrite pour les commandes et les jours avancés, ancienne recherche sans elle', t => {
  const worker = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'worker.cjs'), 'utf8');
  assert.equal(worker.match(/rechercheFM:true/g)?.length, 2);
  assert.match(worker, /nativeAncienneRechercheFM=replay\.rechercheFM!==true/);
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  const scouts = rc(model).recruteurs.map(x => x.id);
  jeu.bridge.vm.run('globalThis.nativeAncienneRechercheFM=true');
  model = jeu.call('scout_mission', centre([scouts[0]]));
  model = jeu.call('scout_mission', ailier([scouts[1]]));
  assert.deepEqual(lire(jeu, 'S.manager.missions.map(j=>j.status)'), ['active', 'queued'], 'ancienne file : une à la fois');
  assert.equal(rc(model).recherches.length, 0);
  // Mission ancienne en cours : elle finit comme avant, même sans la marque ensuite.
  jeu.bridge.vm.run('delete globalThis.nativeAncienneRechercheFM');
  model = jusquAu(jeu, model, '2026-07-20');
  assert.equal(lire(jeu, 'S.manager.missions[0].status'), 'done');
  assert.ok(lire(jeu, 'S.manager.reports.filter(r=>r.cible).length') >= 1, 'ancien rapport');
});
