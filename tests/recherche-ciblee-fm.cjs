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
    // Décision de Léo (17/12/2026) : trouvé et jamais observé = aucune note (ni estimation, ni écart, ni conseil).
    assert.equal(r.noteEstimee, null, 'jamais observé : pas de note');
    assert.equal(r.mieux, null, 'jamais observé : pas de comparaison');
    assert.equal(r.conseil, null, 'jamais observé : pas de conseil tiré de la note');
    assert.equal(r.rating, undefined, 'jamais la vraie note');
    assert.equal(stades.has(r.playerId), false, 'trouvé = pas observé');
    assert.equal(r.suivi, null);
    assert.equal(r.trouveLe, '2026-07-20');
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

// Le recruteur choisit sur son estimation (erreur fixe par joueur, plus grande s'il est faible), jamais sur le vrai
// classement : sur trois graines de carrière et les quinze maillots, sa liste n'est jamais exactement triée par la vraie note.
// (Une seule partie : la graine de la carrière, seule source de l'erreur du recruteur, est changée le temps de la lecture.)
// Lu dans la partie de l'essai « note » ci-dessous : une VM de plus fait déborder la mémoire du processus d'essai.
function classementEstime(jeu) {
  const kendall = v => { let ok = 0, ko = 0; for (let i = 0; i < v.length; i++) for (let j = i + 1; j < v.length; j++) { if (v[i] > v[j]) ok++; else if (v[i] < v[j]) ko++; } return ok + ko ? (ok - ko) / (ok + ko) : 1; };
  let tries = 0, tete = 0, total = 0;
  const taus = [];
  const graineAvant = lire(jeu, 'S.careerVariation?.seed??null');
  for (const seed of [graineAvant, 7, 99]) {
    {
      jeu.bridge.vm.run(`S.careerVariation={...(S.careerVariation||{}),seed:${JSON.stringify(seed)}}`);
      const listes = lire(jeu, `(()=>{const R=nativeSystems.domain('rechercheCiblee'),out=[];for(let n=1;n<=15;n++){
        const job={id:'essai',family:0,maxAge:40,budget:10000000,maxWage:100000,status:'en-cours',week:0,
         cible:{position:n,role:'',minNote:0,minPotential:0,minAge:16,priority:'prioritaire',scouts:[],cycle:1},fm:{envoi:'2026-07-13',debut:null,retour:null,recu:null,resultats:[]}};
        out.push(R._tests.candidats(S,job).map(x=>x.note));}return out;})()`);
      for (const vraies of listes) {
        if (vraies.length < 10) continue;
        total++;
        if (vraies.every((v, i) => i === 0 || vraies[i - 1] >= v)) tries++;
        const top = vraies.slice().sort((a, b) => b - a).slice(0, 3);
        if (vraies.slice(0, 3).some((v, i) => v !== top[i])) tete++;
        taus.push(kendall(vraies));
      }
    }
  }
  jeu.bridge.vm.run(`S.careerVariation={...(S.careerVariation||{}),seed:${JSON.stringify(graineAvant)}}`);
  const moyen = taus.reduce((a, b) => a + b, 0) / taus.length;
  console.log('classement du recruteur : ' + total + ' listes, ' + tries + ' triées par la vraie note, ' + tete + ' têtes différentes, tau moyen ' + moyen.toFixed(2));
  assert.ok(total >= 20, 'des listes à comparer');
  assert.equal(tries, 0, 'aucune liste exactement triée par la vraie note');
  assert.ok(tete >= total / 3, 'ses trois premiers ne sont souvent pas les trois vrais meilleurs');
  assert.ok(moyen > 0.3 && moyen < 0.98, 'une estimation, ni le hasard ni la vérité : ' + moyen.toFixed(2));
}

// Courrier du recruteur après une recherche : ni « profils observés » ni « notes de match », pas de note.
function courrierSansNote(jeu) {
  const corps = (f, fm) => {
    const id = jeu.bridge.vm.run(`(()=>{const st=S.clubMail??={version:1,seq:0,last:null,mails:[],sent:{},suites:[],memo:{}},id='mail-'+(++st.seq);st.mails.push({id,type:'recruteur',date:CDWorldCareer.calendarToday(S),f:${f},player:null,status:'info',choice:null,
      vars:{n:3,joueur:'Jean ESSAI',poste:'Centre',age:24,note:null${fm ? ',fm:true' : ''}}});return id;})()`);
    const trouve = o => { if (!o || typeof o !== 'object') return null; if (o.id === id && typeof o.corps === 'string') return o; for (const k in o) { const r = trouve(o[k]); if (r) return r; } return null; };
    const m = trouve(jeu.call('snapshot'));
    assert.ok(m, 'courrier projeté');
    return m.sujet + '\n' + m.corps;
  };
  for (const f of [0, 1]) {
    const texte = corps(f, true);
    assert.doesNotMatch(texte, /profils? observés?|notes de match|matchs observés/i, texte);
    assert.match(texte, /Jean ESSAI/);
    assert.match(texte, /pas (encore )?de note|aucune note/i, texte);
  }
  // Ancienne mission (sans la marque de la recherche) : texte d'avant, inchangé.
  assert.match(corps(0, false), /profils? observés?|profil observé/);
}

test('note : jamais observé = aucune note ni ordre tiré de la note ; observé = note estimée ; le recruteur classe sur son estimation, courrier sans note', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  classementEstime(jeu);
  const scouts = rc(model).recruteurs.map(x => x.id);
  model = jeu.call('scout_mission', centre([scouts[0]]));
  const id = rc(model).recherches[0].id;
  model = jusquAu(jeu, model, '2026-07-20');
  let res = recherche(model, id).resultats;
  assert.ok(res.length >= 2, 'au moins deux joueurs trouvés');
  // L'ordre d'une même réponse ne suit pas la note (le nom à date égale) : il ne trahit rien.
  const avant = (a, b) => (a.nom < b.nom ? -1 : a.nom > b.nom ? 1 : 0);
  assert.deepEqual(res.map(r => r.nom), res.slice().sort(avant).map(r => r.nom), 'à date égale : par nom');
  // Aucune trace de la note dans ce que l'écran lit pour un joueur jamais observé : résultat, marché, base, courrier.
  const marche = m => [...(m.market || []), ...(m.clubLife?.interclubMarket?.candidates || [])];
  const inconnu = marche(model).find(p => p.id === res[0].playerId);
  assert.ok(inconnu, 'le joueur trouvé est dans les listes du marché');
  for (const k of ['rating', 'ratingRange', 'potential', 'potentialRange', 'noteEstimee', 'niveauCalcule']) assert.ok(inconnu[k] == null, 'marché, jamais observé : pas de ' + k);
  const courrier = lire(jeu, 'S.manager.inbox').find(m => /^Recherche ciblée/.test(m.title));
  assert.doesNotMatch(JSON.stringify(courrier), /"note"\s*:\s*\d/, 'courrier : pas de note');
  // Observé ensuite (commande existante) : note estimée, écart et conseil.
  const cible = res[0].playerId;
  model = jeu.call('observe_player', { playerId: cible, confirmed: true, context: { season: model.meta.season, week: model.meta.week, club: CLUB } });
  for (let i = 0; i < 21 && !recherche(model, id).resultats.find(r => r.playerId === cible).suivi; i++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  res = recherche(model, id).resultats;
  const vu = res.find(r => r.playerId === cible);
  assert.ok(['observed', 'deep'].includes(vu.suivi), 'observé');
  assert.ok(Number.isInteger(vu.noteEstimee) && vu.noteEstimee >= 0 && vu.noteEstimee <= 100, 'observé : note estimée');
  assert.ok(Number.isInteger(vu.mieux), 'observé : comparaison');
  assert.ok(['recommande', 'jeune-a-suivre', 'a-observer', 'complement'].includes(vu.conseil), 'observé : conseil');
  for (const r of res.filter(x => x.suivi === null)) assert.deepEqual([r.noteEstimee, r.mieux, r.conseil], [null, null, null], 'les autres : toujours rien');
  const connu = marche(model).find(p => p.id === cible);
  assert.ok(connu?.ratingRange, 'marché, observé : fourchette du staff');
  // Même base que la lettre de l'écran (milieu de la fourchette du staff) : « mieux / moins bien » ne contredit pas la lettre.
  assert.equal(vu.noteEstimee, Math.round((connu.ratingRange.min + connu.ratingRange.max) / 2), 'note estimée = milieu de la fourchette montrée');
  const b = jeu.call('base_joueurs').baseJoueurs;
  assert.ok(b.lignes.find(l => l[0] === cible)[b.colonnes.indexOf('suivi')] >= 1, 'base : observé');
  courrierSansNote(jeu);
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

test('base des joueurs : une ligne par joueur, aucune note pour les non observés, compacte et rapide', t => {
  const partie = preparer(t), jeu = partie.jeu;
  let { model } = partie;
  const t0 = Date.now(); const b = jeu.call('base_joueurs').baseJoueurs; const ms = Date.now() - t0;
  const poids = JSON.stringify(b).length;
  console.log('base_joueurs : ' + b.lignes.length + ' lignes, ' + poids + ' octets, ' + ms + ' ms');
  // Décision de Léo (17/12/2026) : plus de note estimée d'un joueur jamais observé ; la note d'un observé vient de la
  // connaissance du staff (fourchette du marché), comme sur sa fiche.
  assert.deepEqual(b.colonnes, ['id', 'club', 'nation', 'jiff', 'blesse', 'suivi']);
  assert.ok(b.lignes.every(l => l.length === b.colonnes.length), 'aucune colonne en plus');
  const total = lire(jeu, 'S.clubs.reduce((n,c)=>n+c.players.length,0)+managerPool().length');
  assert.ok(b.lignes.length >= total - 5 && b.lignes.length <= total, 'tous les joueurs, une fois');
  assert.equal(new Set(b.lignes.map(l => l[0])).size, b.lignes.length);
  assert.ok(poids < 450000, 'poids raisonnable');
  const nous = new Set(lire(jeu, 'S.clubs[S.club].players.map(p=>p.id)'));
  for (const l of b.lignes) {
    assert.ok(l[1] === null || b.clubs[l[1]], 'club connu');
    assert.ok(typeof l[2] === 'string' && b.nations[l[2]], 'nation nommée');
    assert.ok(nous.has(l[0]) ? l[5] === 2 : [0, 1, 2].includes(l[5]), 'suivi : 0 jamais observé, 1 observé, 2 bien connu');
  }
  assert.ok(Object.values(b.clubs).every(c => c.nom && typeof c.championnat === 'string'));
  // Lecture seule : rien n'a changé.
  assert.equal(jeu.call('snapshot').meta.calendarToday, model.meta.calendarToday);
});

test('journal : marque écrite pour les commandes et les jours avancés, ancienne recherche sans elle', t => {
  const worker = fs.readFileSync(path.join(__dirname, '..', 'native', 'engine', 'worker.cjs'), 'utf8');
  assert.equal(worker.match(/rechercheFM:true/g)?.length, 2);
  assert.ok(require('../native/engine/journal-marques.cjs').MARQUES.some(m => m.ancien === 'nativeAncienneRechercheFM' && m.marque === 'rechercheFM'), 'marque au registre du rejeu');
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
