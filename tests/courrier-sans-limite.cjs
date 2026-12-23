'use strict';
// Courrier sans limite par jour. Décision de Léo (22/12/2026) : « on peut retirer la limite ».
// Une carrière créée depuis porte S.courrierSansLimite (posé à la création, marque « courrierSansLimite » sur la ligne
// new_career du journal) : plus aucun plafond de mails par jour (club-mail.cjs plafondJour). Une carrière commencée avant
// (sans marqueur) garde cadence.maxParJour, y compris rouverte par le jeu à jour : le marqueur suit la carrière, pas le jeu.
// Carrière Monde jouée jour par jour sur les premiers jours de championnat, comme tests/club-mail.cjs.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { recevoirDeuxBoites } = require('./helpers/courrier-deux-boites.cjs');

const MAX = DATA.cadence.maxParJour;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
// Dépôts directs : ils n'ont jamais compté dans le plafond (même liste que tests/club-mail.cjs).
const DEPOTS_DIRECTS = new Set(['point_crise', 'adieux', 'debut_jeune', 'cap_joueur', 'bilan_championnat', 'imprevu_verdict', 'imprevu_facture', 'dilemme_suite', 'depart_suivi']);
const sha = texte => crypto.createHash('sha256').update(texte, 'utf8').digest('hex');
const ouvrir = (dir, options = {}) => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false, journal: true, savePolicy: 'semaine', ...options });
const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const etat = jeu => ({ texte: sha(vm(jeu, 'JSON.stringify(S)')), graine: jeu.bridge.vm.seed() });
const marqueur = jeu => json(jeu, 'S.courrierSansLimite ?? null');
// Mails de la tournée ordinaire, par jour.
const tournee = jeu => {
  const jours = {};
  for (const [type, date] of json(jeu, '(S.clubMail?.mails||[]).map(m=>[m.type,m.date])')) if (!DEPOTS_DIRECTS.has(type)) (jours[date] ??= []).push(type);
  return jours;
};
const plusGrosJour = jours => Object.entries(jours).sort((a, b) => b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1))[0] || ['', []];
const ligneCreation = dir => {
  const lignes = [];
  const fouiller = d => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); if (e.isDirectory()) fouiller(p); else if (e.name === 'journal-actions.jsonl') lignes.push(...fs.readFileSync(p, 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l))); } };
  fouiller(dir);
  return lignes.find(l => l.c === 'new_career') || null;
};
function creer(jeu) {
  return jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
}
// Jour par jour jusqu'au soir du premier match du manager, joué : le lendemain (débrief, blessés, tour des championnats,
// rivaux…) compte plus de candidats que de places dans la tournée.
function jusquAuSoirDuMatch(jeu, m, chaqueJour = () => {}) {
  for (let i = 0; i < 80; i++) {
    m = jeu.regler(m);
    chaqueJour(m);
    if (m.meta.calendarCadence?.matchReady && m.next) return M.jouerLeMatch(jeu, m);
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  return assert.fail('aucun match du manager en 80 jours');
}
// Jour par jour jusqu'à `fin`, match du manager compris.
function jouer(jeu, m, fin, chaqueJour = () => {}) {
  for (let i = 0; i < 80 && m.meta.calendarToday < fin; i++) {
    m = jeu.regler(m);
    chaqueJour(m);
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  assert.ok(m.meta.calendarToday >= fin, 'carrière arrêtée le ' + m.meta.calendarToday);
  chaqueJour(m);
  return m;
}
// Arrêt imprévu : copie du profil avec son journal, puis réouverture (le journal est rejoué).
function rouvrir(dir, options, controle) {
  const copie = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-sans-limite-rejeu-'));
  try {
    fs.cpSync(dir, copie, { recursive: true });
    fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    const rejeu = ouvrir(copie, options);
    try {
      const snap = rejeu.call('snapshot');
      assert.ok(snap.meta.autosave?.notice?.replayed > 0, 'actions reprises du journal : ' + JSON.stringify(snap.meta.autosave?.notice));
      controle(rejeu, snap);
    } finally { rejeu.bridge.close(); }
  } finally { fs.rmSync(copie, { recursive: true, force: true }); }
}

test('Carrière nouvelle : marqueur posé à la création, plus de trois courriers le même jour, journal rejoué à l’identique', { timeout: 1500000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-sans-limite-'));
  const jeu = ouvrir(dir, { courrierSansLimite: true });
  try {
    let m = creer(jeu);
    assert.deepEqual(marqueur(jeu), { version: 2 }, 'marqueur posé à la création');
    const creation = ligneCreation(dir);
    if (creation) assert.deepEqual([creation.courrierSansLimite, creation.courrierSansPlafond], [true, true], 'marques sur la ligne de création du journal');
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').plafondJour(S)"), Infinity);
    // Le valideur de la carrière connaît le marqueur, et refuse autre chose que lui.
    vm(jeu, 'validateCareer(S)');
    const refus = code => vm(jeu, `(()=>{try{nativeSystems.domain('clubMail').validate({courrierSansLimite:${code}});return 'ok';}catch(e){return e.message;}})()`);
    for (const code of ['{version:1}', '{version:2}']) assert.equal(refus(code), 'ok', code);
    for (const code of ['true', '{version:3}', '{version:2,max:9}']) assert.match(refus(code), /sans limite invalide/, code);
    m = jusquAuSoirDuMatch(jeu, m);
    m = jouer(jeu, m, plus(m.meta.calendarToday, 2));
    const [jour, types] = plusGrosJour(tournee(jeu));
    console.log('Sans limite : ' + types.length + ' mails de la tournée le ' + jour + ' (' + types.join(', ') + ')');
    assert.ok(types.length > MAX, 'plus de ' + MAX + ' mails de la tournée le même jour : ' + types.length + ' le ' + jour);
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').validate(S)"), true, 'boîte valide');
    vm(jeu, 'validateCareer(S)');
    // Le jeu rouvert SANS l'option (elle ne sert qu'à la création) : même carrière, marqueur toujours là.
    const reference = etat(jeu);
    rouvrir(dir, {}, rejeu => {
      assert.deepEqual(marqueur(rejeu), { version: 2 }, 'marqueur gardé au rejeu');
      assert.deepEqual(etat(rejeu), reference, 'carrière rejouée identique');
    });
  } finally {
    jeu.fermer();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test('Carrière commencée avant : jamais plus de trois par jour, même rouverte par le jeu à jour ; seul le marqueur lève la limite', { timeout: 1500000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-avec-limite-'));
  const jeu = ouvrir(dir);
  try {
    let m = creer(jeu);
    assert.equal(marqueur(jeu), null, 'aucun marqueur');
    const creation = ligneCreation(dir);
    if (creation) assert.deepEqual([creation.courrierSansLimite, creation.courrierSansPlafond], [undefined, undefined], 'aucune marque sur la ligne de création');
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').plafondJour(S)"), MAX);
    // Chaque jour, le même courrier est aussi reçu par deux boîtes à part, sans et avec le marqueur, dans le même monde : la limite
    // s'arrête à trois, le marqueur la lève, et rien d'autre que la boîte ne change. Suivi jusqu'au premier jour chargé (d'ordinaire
    // le lundi du débrief), au plus deux semaines après le premier match.
    let charge = null;
    const suivre = m => {
      if (charge) return;
      const r = recevoirDeuxBoites(jeu, m.meta.calendarToday, { monde: true });
      if (!r) return;
      const [avec, libre] = [r.avec, r.sans].map(l => l.map(x => x.type).filter(type => !DEPOTS_DIRECTS.has(type)));
      assert.equal(r.memeGraine, true, r.jour + ' : graine inchangée');
      assert.deepEqual(r.ecartsMonde, [], r.jour + ' : seule la boîte diffère');
      assert.ok(avec.length <= MAX, r.jour + ' : ' + avec.length + ' mails avec la limite');
      if (libre.length > MAX) charge = { jour: r.jour, avec, libre };
    };
    m = jusquAuSoirDuMatch(jeu, m, suivre);
    const archive = plus(m.meta.calendarToday, 2);
    for (let i = 0; i < 14 && !charge; i++) m = jouer(jeu, m, plus(m.meta.calendarToday, 1), suivre);
    assert.ok(charge, 'un jour à plus de ' + MAX + ' mails sans la limite');
    console.log('Le ' + charge.jour + ' : ' + charge.avec.length + ' mails avec la limite (' + charge.avec.join(', ') + '), ' + charge.libre.length + ' sans (' + charge.libre.join(', ') + ')');
    assert.equal(charge.avec.length, MAX, 'sans marqueur : la tournée du ' + charge.jour + ' s’arrête au plafond');
    const restants = [...charge.libre];
    for (const type of charge.avec) { const i = restants.indexOf(type); assert.ok(i >= 0, type + ' reçu aussi sans la limite'); restants.splice(i, 1); }
    // La vraie carrière, au moins jusqu'à ce que le résultat du match soit archivé : jamais plus de trois par jour, et la limite a joué.
    m = jouer(jeu, m, [plus(charge.jour, 1), archive].sort().at(-1));
    const jours = tournee(jeu);
    for (const [d, l] of Object.entries(jours)) assert.ok(l.length <= MAX, d + ' : ' + l.length + ' mails de la tournée (' + l.join(', ') + ')');
    const [jour, types] = plusGrosJour(jours);
    console.log('Avec limite : ' + types.length + ' mails de la tournée le ' + jour + ' (' + types.join(', ') + ')');
    assert.equal(types.length, MAX, 'un jour au plafond');
    // Convocation de discipline (décision du 23/12/2026) : son déclencheur ne se présente qu'un jour. Sixième carton jaune posé sur une
    // copie de la carrière, plafond de la semaine de sa catégorie déjà rempli par des courriers sans décision : avec la limite elle
    // se perd, sans la limite elle arrive.
    const demain = plus(m.meta.calendarToday, 1);
    const convocation = (marque, plein) => vm(jeu, `(()=>{const x=JSON.parse(JSON.stringify(S)),b=x.clubMail,r=[...x.history].reverse().find(r=>r.pair?.includes(x.club)&&r.stats);
      r.stats[r.pair.indexOf(x.club)].yellows=${DATA.types.discipline.seuils.cartons}*((b.memo.cartons||0)+1);b.mails=b.mails.filter(m=>m.type!=='discipline'&&m.date<'${plus(demain, -7)}');
      if(${marque})x.courrierSansLimite={version:1};
      if(${plein})for(let i=0;i<${DATA.cadence.semaine.competition};i++)b.mails.push({id:'mail-'+(++b.seq),type:'rivaux',date:'${demain}',f:0,vars:{},player:null,status:'lu',choice:null});
      nativeSystems.domain('clubMail').recevoir(x,'${demain}');return b.mails.filter(m=>m.type==='discipline'&&m.date==='${demain}').length;})()`);
    assert.deepEqual({ place: convocation(false, false), plein: convocation(false, true), sansLimite: convocation(true, true) }, { place: 1, plein: 0, sansLimite: 1 }, 'convocation de discipline du ' + demain);
    // Deux lettres du même joueur le même jour (retour de blessure et dixième match, posés sur une copie) : la seconde se perdait, sauf
    // dans une carrière nouvelle (version 2, 23/12/2026).
    const memeJoueur = version => JSON.parse(vm(jeu, `(()=>{const x=JSON.parse(JSON.stringify(S)),b=x.clubMail,p=x.clubs[x.club].players.find(p=>!(p.injury>0)&&p.dev);
      b.mails=b.mails.filter(m=>m.date<'${plus(demain, -7)}');b.memo.injured=[p.id];b.memo.apps={[p.id]:9};p.dev.appearances=10;x.courrierSansLimite={version:${version}};
      nativeSystems.domain('clubMail').recevoir(x,'${demain}');return JSON.stringify(b.mails.filter(m=>m.player===p.id&&m.date==='${demain}').map(m=>m.type));})()`));
    assert.deepEqual(memeJoueur(1).filter(type => type === 'jalon'), [], 'version 1 : jalon perdu derrière une autre lettre du joueur');
    assert.deepEqual(memeJoueur(2).filter(type => ['retour_blesse', 'jalon'].includes(type)), ['retour_blesse', 'jalon'], 'version 2 : les deux lettres le ' + demain);
    // Le jeu à jour rouvre cette carrière (option de création active) : rien ne change, toujours pas de marqueur, et le
    // jour suivant reste sous la limite.
    const reference = etat(jeu);
    rouvrir(dir, { courrierSansLimite: true }, (rejeu, snap) => {
      assert.equal(marqueur(rejeu), null, 'ancienne carrière : aucun marqueur au rejeu');
      assert.deepEqual(etat(rejeu), reference, 'carrière rejouée identique');
      jouer(rejeu, snap, plus(snap.meta.calendarToday, 1));
      assert.equal(marqueur(rejeu), null);
      for (const [d, l] of Object.entries(tournee(rejeu))) assert.ok(l.length <= MAX, d + ' : ' + l.length + ' mails de la tournée après réouverture');
    });
  } finally {
    jeu.fermer();
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
