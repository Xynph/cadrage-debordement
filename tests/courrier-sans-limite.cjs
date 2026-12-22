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
function jusquAuSoirDuMatch(jeu, m) {
  for (let i = 0; i < 80; i++) {
    m = jeu.regler(m);
    if (m.meta.calendarCadence?.matchReady && m.next) return M.jouerLeMatch(jeu, m);
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  return assert.fail('aucun match du manager en 80 jours');
}
// Jour par jour jusqu'à `fin`, match du manager compris.
function jouer(jeu, m, fin) {
  for (let i = 0; i < 80 && m.meta.calendarToday < fin; i++) {
    m = jeu.regler(m);
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  assert.ok(m.meta.calendarToday >= fin, 'carrière arrêtée le ' + m.meta.calendarToday);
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
    assert.deepEqual(marqueur(jeu), { version: 1 }, 'marqueur posé à la création');
    const creation = ligneCreation(dir);
    if (creation) assert.equal(creation.courrierSansLimite, true, 'marque sur la ligne de création du journal');
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').plafondJour(S)"), Infinity);
    // Le valideur de la carrière connaît le marqueur, et refuse autre chose que lui.
    vm(jeu, 'validateCareer(S)');
    const refus = code => vm(jeu, `(()=>{try{nativeSystems.domain('clubMail').validate({courrierSansLimite:${code}});return 'ok';}catch(e){return e.message;}})()`);
    assert.equal(refus('{version:1}'), 'ok');
    for (const code of ['true', '{version:2}', '{version:1,max:9}']) assert.match(refus(code), /sans limite invalide/, code);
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
      assert.deepEqual(marqueur(rejeu), { version: 1 }, 'marqueur gardé au rejeu');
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
    if (creation) assert.equal(creation.courrierSansLimite, undefined, 'aucune marque sur la ligne de création');
    assert.equal(vm(jeu, "nativeSystems.domain('clubMail').plafondJour(S)"), MAX);
    m = jusquAuSoirDuMatch(jeu, m);
    // La réception de demain rejouée sur deux copies de la carrière : sans marqueur, la tournée s'arrête au plafond ; avec le
    // marqueur, les mêmes mails d'abord, puis tous les autres candidats du jour. Le reste de la carrière est le même dans les
    // deux cas (recevoir un mail ne change rien au monde), la graine ne bouge pas. Essai refait chaque soir jusqu'à la veille
    // d'un jour chargé (le lundi du débrief).
    const graine = () => jeu.bridge.vm.seed();
    const essai = demain => JSON.parse(vm(jeu, `(()=>{const directs=new Set(${JSON.stringify([...DEPOTS_DIRECTS])}),sans=o=>JSON.stringify({...o,clubMail:null,courrierSansLimite:null});
      const essai=marque=>{const x=JSON.parse(JSON.stringify(S));if(marque)x.courrierSansLimite={version:1};nativeSystems.domain('clubMail').recevoir(x,'${demain}');
        return {monde:sans(x),types:x.clubMail.mails.filter(m=>m.date==='${demain}'&&!directs.has(m.type)).map(m=>m.type)};};
      const avec=essai(false),libre=essai(true);return JSON.stringify({memeMonde:avec.monde===libre.monde,avec:avec.types,libre:libre.types});})()`));
    let demain = null, r = null;
    for (let i = 0; i < 4 && !(r && r.libre.length > MAX); i++) {
      if (i) m = jouer(jeu, m, demain);
      demain = plus(m.meta.calendarToday, 1);
      const avant = graine();
      r = essai(demain);
      assert.equal(graine(), avant, 'réception : graine inchangée');
    }
    console.log('Le ' + demain + ' : ' + r.avec.length + ' mails avec la limite (' + r.avec.join(', ') + '), ' + r.libre.length + ' sans (' + r.libre.join(', ') + ')');
    assert.equal(r.avec.length, MAX, 'sans marqueur : la tournée du ' + demain + ' s’arrête au plafond');
    assert.ok(r.libre.length > MAX, 'avec le marqueur : plus de ' + MAX + ' mails le ' + demain + ' (' + r.libre.length + ')');
    assert.deepEqual(r.libre.slice(0, MAX), r.avec, 'mêmes premiers mails, les suivants en plus');
    assert.equal(r.memeMonde, true, 'seule la boîte diffère');
    // La vraie carrière continue : jamais plus de trois par jour, et la limite a bien joué.
    m = jouer(jeu, m, plus(demain, 1));
    const jours = tournee(jeu);
    for (const [d, l] of Object.entries(jours)) assert.ok(l.length <= MAX, d + ' : ' + l.length + ' mails de la tournée (' + l.join(', ') + ')');
    const [jour, types] = plusGrosJour(jours);
    console.log('Avec limite : ' + types.length + ' mails de la tournée le ' + jour + ' (' + types.join(', ') + ')');
    assert.equal(types.length, MAX, 'un jour au plafond');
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
