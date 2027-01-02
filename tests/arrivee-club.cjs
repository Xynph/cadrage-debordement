'use strict';
// Arrivée dans un club (native/engine/courrier-arrivee.cjs, marque de journal `arriveeClub`).
//   1. Textes : quatre tournures au moins par situation, courtes, sans nom réel de mécanisme, accords du manager.
//   2. Nouvelle carrière commencée l'été : calendrier long, deux lettres au plus par jour, arrêts de « Continuer ».
//   3. Nouvelle carrière commencée la veille : rien la veille ni le jour d'un match ; promesses tenues et rompues ; rechargement identique.
//   4. Sans la marque : ni lettre ni état ; carrière déjà commencée : rien.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const D = require('../native/engine/courrier-arrivee.json');
const MAILS = require('../native/engine/club-mail.json').types;
const { SIGNAL_SOURCE } = require('../native/engine/continuer.cjs');

const TYPES = D.calendrierVoix.map(c => c.type).concat('arrivee_bilan');
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const sha = t => crypto.createHash('sha256').update(t, 'utf8').digest('hex');
const vm = (jeu, code) => jeu.bridge.vm.run(code);
const lire = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')') ?? 'null');
const lettres = jeu => lire(jeu, "nativeSystems.domain('clubMail').project().mails").filter(m => m.type.startsWith('arrivee_'));
const signal = jeu => { const r = vm(jeu, SIGNAL_SOURCE); return typeof r === 'string' ? JSON.parse(r) : JSON.parse(JSON.stringify(r)); };
function jourSuivant(jeu, m) {
  if (m.meta.calendarCadence?.matchReady && m.next) return M.jouerLeMatch(jeu, m);
  if (m.live) return jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call));
  return jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
}
// Chaque fiche : message en texte, mot court, joueurs nommés partout, aucun niveau ni potentiel.
function controler(mails, matchs) {
  const parJour = {};
  for (const m of mails) {
    assert.ok(m.arrivee && typeof m.arrivee === 'object', m.type + ' : fiche');
    assert.ok(m.arrivee.mot && m.arrivee.mot.length <= D.mot && m.corps.includes(m.arrivee.mot), m.type + ' : mot ' + m.arrivee.mot);
    for (const t of [m.corps, m.sujet, m.expediteur]) assert.ok(t && !/undefined|null|NaN|\{|\}|\[|\|/.test(t), m.type + ' : ' + t);
    const fouille = x => { if (Array.isArray(x)) x.forEach(fouille); else if (x && typeof x === 'object') {
      for (const k of ['rating', 'niveau', 'potential', 'potentiel', 'note']) assert.equal(k in x, false, m.type + ' : ' + k);
      if (typeof x.joueur === 'string' && x.fait === undefined) assert.ok(x.nom && x.poste && x.age, m.type + ' : joueur sans identité ' + JSON.stringify(x));
      Object.values(x).forEach(fouille); } };
    fouille(m.arrivee);
    if (!['arrivee_club', 'arrivee_predecesseur'].includes(m.type)) for (const d of [m.date, plus(m.date, 1)]) assert.equal(matchs.includes(d), false, m.type + ' : match le ' + d);
    (parJour[m.date] ??= []).push(m.type);
  }
  for (const [d, l] of Object.entries(parJour)) assert.ok(l.length <= 2, d + ' : ' + l.join(', '));
  return parJour;
}

test('Textes : quatre tournures par situation, courtes, sans mot interdit ; types du courrier', () => {
  for (const [lettre, situations] of Object.entries(D.textes)) for (const [s, liste] of Object.entries(situations)) {
    assert.ok(new Set(liste).size >= 4 && new Set(liste).size === liste.length, lettre + '/' + s);
    for (const t of liste) {
      assert.ok(t.replace(/\[([^|\]]*)\|([^\]]*)\]/g, '$2').length <= D.mot - 10 || /\{/.test(t), lettre + '/' + s + ' : ' + t);
      assert.ok(!/fictif|généré|\bIA\b|pack|'/i.test(t), t);
      assert.match(t, /^[A-ZÀÉÊÇ{«]/, t); assert.match(t, /[.?!]$/, t);
    }
    assert.ok(liste.filter(t => !/\{(rang|places)\}/.test(t)).length >= 3, lettre + '/' + s + ' : repli sans chiffre');
  }
  for (const l of Object.values(D.sujets)) assert.ok(l.length >= 4);
  const gd = fs.readFileSync(path.join(__dirname, '../native/godot/ui/regle_courrier.gd'), 'utf8').match(/NON_BLOQUANTS := \[([^\]]*)\]/)[1];
  for (const t of TYPES) {
    const retient = ['arrivee_club', 'arrivee_effectif', 'arrivee_promesse'].includes(t);
    assert.equal(MAILS[t].sansArret === true, !retient, t);
    // Lettre de l'ancien coach : le moteur n'arrête pas le temps, mais la Réception la retient jusqu'à l'ouverture (regle_courrier.gd).
    assert.equal(gd.includes('"' + t + '"'), !retient && t !== 'arrivee_predecesseur', t + ' : regle_courrier.gd');
  }
});

test('Treize courriers : aucun double point', () => {
  const textes = v => typeof v === 'string' ? [v] : v && typeof v === 'object' ? Object.values(v).flatMap(textes) : [];
  for (const t of textes([D.textes, D.lettre])) assert.doesNotMatch(t.replace(/\{[a-z]+\}/g, 'X'), /(?<!\.)\.\.(?!\.)/, t);
});

test('Lettre du prédécesseur : 25 lettres entières, trous et replis, retour, longueur, aucune ancienne formule', () => {
  const avant = [globalThis.nativeArriveeData, globalThis.accordManager];
  globalThis.nativeArriveeData = D; globalThis.accordManager = (m, f) => f;
  try {
    const { composer } = require('../native/engine/courrier-arrivee.cjs').factory(), V = D.lettre.voix, faits = { club: 'Bourg Bresse XV', nom: 'Mahé Tixier', adv: 'Vienne Rhône Rugby', date: '2026-09-11' };
    const vues = new Map(), cles = new Map();
    for (let i = 0; i < 2000 && cles.size < 25; i++) for (const retour of [false, true]) {
      const cle = k => i + '|' + k, l = composer(cle, { retour, ...faits }), id = l.voix + ':' + l.rang;
      if (!cles.has(id)) { cles.set(id, { cle, retour }); vues.set(id, l); }
    }
    assert.equal(Object.keys(V).length, 5); assert.equal(vues.size, 25, '4 lettres et 1 retour par voix');
    assert.ok(Object.values(V).every(v => v.lettres.length === 4 && v.retour));
    for (const [id, { cle, retour }] of cles) {
      const v = V[vues.get(id).voix];
      for (const [nom, match] of [[true, true], [false, true], [true, false], [false, false]]) {
        const l = composer(cle, { retour, club: faits.club, nom: nom ? faits.nom : null, adv: match ? faits.adv : null, date: match ? faits.date : null });
        const source = retour ? v.retour : v.lettres[l.rang];
        assert.equal(l.voix + ':' + l.rang, id); assert.equal(l.signature, v.signature);
        // Une seule lettre, dans l'ordre, sans rien mélanger.
        assert.deepEqual(l.blocs, source.blocs.map(b => (typeof b === 'string' ? b : (b.selon === 'joueur' ? nom : match) ? b.texte : b.repli)
          .replaceAll('{club}', faits.club).replaceAll('{nom}', faits.nom).replace('{adv}', faits.adv).replace('{date}', 'vendredi 11 septembre').replace(/\[([^|\]]*)\|([^\]]*)\]/g, '$2')), id);
        const t = l.blocs.join(' ');
        assert.doesNotMatch(t, /\{|\}|\[|\]|\||undefined|null/, id);
        assert.doesNotMatch(t, /(?<!\.)\.\.(?!\.)|\b(ven|sam|dim|sept|oct|nov|déc)\.\s+\d|\d{1,2}\/\d{2}/, id);
        assert.doesNotMatch(t, /trois (conseils|choses)|celui d’avant|sans rancune, juste/i, id);
        const signes = l.blocs.join('').length + l.signature.length;
        assert.ok(signes >= 260 && signes <= 420, id + ' : ' + signes + ' signes');
      }
    }
  } finally { [globalThis.nativeArriveeData, globalThis.accordManager] = avant; }
});

test('Lettre du prédécesseur reçue avant ou après les voix : rechargée à l’identique, journal rejoué', { timeout: 900000 }, () => {
  const dossiers = [];
  const copie = () => { const d = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-voix-')); dossiers.push(d); return d; };
  try {
    for (const voix of [false, true]) {
      const dir = copie(), options = { testVm: true, deferredCommits: true, journal: true, savePolicy: 'mois', partieJoueur: true, arriveeClub: true };
      const jeu = M.ouvrir({ ...options, dataDir: dir, voixPredecesseur: voix }), coupe = copie();
      let attendu, mails;
      const empreinte = j => ({ etat: sha(JSON.stringify(lire(j, 'S'))), graine: j.bridge.vm.seed() });
      try {
        let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'premiers-clubs' }));
        for (let i = 0; i < 5; i++) m = jourSuivant(jeu, m);
        mails = lettres(jeu); attendu = empreinte(jeu);
        // Coupure : le dossier est copié avant la fermeture, la lettre n'est encore que dans le journal.
        fs.cpSync(dir, coupe, { recursive: true, filter: f => !f.endsWith('.lock') });
      } finally { jeu.fermer(); }
      const recue = mails.find(x => x.type === 'arrivee_predecesseur');
      assert.ok(recue, 'lettre reçue');
      // Le calendrier suit l'arrivée : la lettre le jour même avec la marque, trois jours après sans elle.
      const jours = Math.round((Date.parse(recue.date) - Date.parse(mails.find(z => z.type === 'arrivee_club').date)) / 86400000);
      assert.equal(jours, voix ? 0 : 3);
      if (voix) { assert.ok(D.lettre.voix[recue.arrivee.voix] && recue.arrivee.blocs.length >= 4); assert.equal(recue.arrivee.auteur, D.lettre.voix[recue.arrivee.voix].signature); assert.ok(D.sujets.arrivee_predecesseur_voix.includes(recue.sujet)); }
      else { assert.equal(recue.arrivee.blocs, undefined); assert.equal(recue.arrivee.auteur, null); assert.ok(D.textes.arrivee_predecesseur.ordinaire.includes(recue.arrivee.mot)); }
      // Reprise par le jeu d'aujourd'hui (sans option).
      const apres = M.ouvrir({ ...options, dataDir: coupe });
      try { assert.deepEqual(lettres(apres), mails, voix ? 'nouvelle lettre' : 'ancienne lettre'); assert.deepEqual(empreinte(apres), attendu); } finally { apres.fermer(); }
    }
  } finally { for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true }); }
});

test('Tournures qui jugent : choisies sur les vrais chiffres, chaque situation a ses textes', () => {
  const { situations: X } = require('../native/engine/courrier-arrivee.cjs').factory(), T = D.textes;
  for (let clubs = 10; clubs <= 16; clubs++) for (let rang = 1; rang <= clubs; rang++) {
    const k = X.classement(rang, clubs, 8); assert.ok(T.arrivee_saison[k]);
    assert.equal(k, rang <= clubs / 3 ? 'haut' : rang > clubs * 2 / 3 ? 'bas' : 'milieu', rang + 'e sur ' + clubs);
  }
  assert.equal(X.classement(12, 14, 8), 'bas'); assert.equal(X.classement(1, 14, 1), 'debut'); assert.equal(X.classement(null, 14, 0), 'avant');
  assert.ok(T.arrivee_saison.debut && T.arrivee_saison.avant);
  const v = o => X.vestiaire({ tristes: 0, moral: 70, defaites: 0, victoires: 0, commence: true, ...o });
  for (const [o, k] of [[{ moral: 49 }, 'tendu'], [{ tristes: 3, moral: 90 }, 'tendu'], [{ defaites: 2, moral: 85 }, 'defaites'], [{ victoires: 3, moral: 55 }, 'normal'], [{ victoires: 2, moral: 65 }, 'bien'], [{ moral: 80 }, 'bien'], [{ commence: false }, 'avant'], [{}, 'normal']])
    { assert.equal(v(o), k, JSON.stringify(o)); assert.ok(T.arrivee_vestiaire[k]); }
  for (const [h, k] of [[30, 'froide'], [44, 'froide'], [45, 'tiede'], [64, 'tiede'], [65, 'chaude'], [null, 'tiede']]) { assert.equal(X.accueil(h), k); assert.ok(T.arrivee_accueil[k]); }
  for (const [b, c, k] of [[6, 95, 'infirmerie'], [2, 74, 'fatigue'], [3, 85, 'bien'], [5, 95, 'moyen'], [0, 80, 'moyen']]) { assert.equal(X.sante(b, c), k); assert.ok(T.arrivee_sante[k]); }
  for (const [e, n, k] of [['fragile', 0, 'caisse'], ['saine', 8, 'fins'], ['riche', 4, 'quelques'], ['correcte', 3, 'calme']]) { assert.equal(X.contrats(e, n), k); assert.ok(T.arrivee_contrats[k]); }
  for (const [l, k] of [[[16, 17, 17], 'jeunes'], [[16, 17, 18], 'prets'], [[19, 20, 21], 'prets']]) { assert.equal(X.centre(l), k); assert.ok(T.arrivee_centre[k]); }
  for (const [n, k] of [[.3, 'fort'], [.5, 'moyen'], [.9, 'faible']]) { assert.equal(X.effectif(n), k); assert.ok(T.arrivee_effectif[k]); }
  for (const [r, k] of [[3, 'solide'], [13, 'faible']]) { assert.equal(X.ligne(r, 14), k); assert.ok(T.conseil_ligne[k]); }
});

test('Carrière commencée l’été : présentation du club jour après jour, arrêts du premier jour et de la promesse', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'premiers-clubs' }));
    const j0 = m.meta.calendarToday, vus = {};
    assert.deepEqual(lettres(jeu).map(x => x.type).sort(), ['arrivee_club', 'arrivee_predecesseur']);
    assert.deepEqual(signal(jeu).boite.map(x => x.type).filter(t => t.startsWith('arrivee_')), ['arrivee_club'], 'le président retient « Continuer », pas la lettre');
    for (let i = 0; i < 10; i++) {
      m = jourSuivant(jeu, m);
      const s = signal(jeu); vus[m.meta.calendarToday] = [...s.courrier, ...s.boite].map(x => x.type).filter(t => t.startsWith('arrivee_'));
    }
    const L = lettres(jeu), ecart = x => Math.round((Date.parse(x.date) - Date.parse(j0)) / 86400000);
    assert.deepEqual(Object.fromEntries(L.map(x => [x.type, ecart(x)])), Object.fromEntries(D.calendrierVoix.map(c => [c.type, c.long])), 'calendrier long');
    controler(L, lire(jeu, 'S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>f.date)'));
    assert.ok(vus[plus(j0, 1)].includes('arrivee_effectif'), 'Gabi, le lendemain, retient toujours « Continuer »');
    assert.ok(vus[plus(j0, 2)].includes('arrivee_promesse'), 'la promesse arrête « Continuer »');
    assert.equal(Object.values(vus).flat().some(t => !['arrivee_club', 'arrivee_effectif', 'arrivee_promesse'].includes(t)), false);
    // Mêmes personnes que le reste du courrier : directeur sportif et président de la direction du club.
    const dir = lire(jeu, 'S.clubDirections.clubs[S.club]'), contrats = L.find(x => x.type === 'arrivee_contrats'), fiche = t => L.find(x => x.type === t).arrivee;
    assert.deepEqual(contrats.arrivee.directeur, { id: dir.director.id, nom: dir.director.name }); assert.equal(contrats.expediteur, dir.director.name + ', directeur sportif');
    assert.deepEqual(fiche('arrivee_club').president, { id: dir.president.id, nom: dir.president.name });
    // Pas encore de match : ni points ni rang ; centre : la tournure suit l'âge des trois jeunes.
    assert.equal(fiche('arrivee_saison').points, null); assert.equal(fiche('arrivee_saison').rang, null);
    assert.ok(D.textes.arrivee_centre[fiche('arrivee_centre').pepites.some(p => p.age >= 18) ? 'prets' : 'jeunes'].includes(fiche('arrivee_centre').mot));
    const promesse = L.find(x => x.type === 'arrivee_promesse');
    assert.equal(promesse.classe, 'savoir', 'sans réponse après sept jours : classée'); assert.equal(promesse.status, 'classe');
    assert.equal(lire(jeu, 'S.arriveeClub.promesse').fin, 'sans_reponse');
    // Accords : mêmes lettres pour une manager.
    vm(jeu, "S.identiteManager={...(S.identiteManager||{}),genre:'f'}");
    vm(jeu, "S.arriveeClub.envoyes={};S.arriveeClub.promesse=null;S.arriveeClub.vu=null;S.arriveeClub.retour=true;nativeSystems.domain('arriveeClub').observe('advance_day')");
    const retour = lettres(jeu).find(x => x.type === 'arrivee_club');
    assert.equal(retour.arrivee.situation, 'retour'); assert.ok(D.accroches_retour.includes(retour.arrivee.accroche));
  } finally { jeu.fermer(); }
});

test('Carrière commencée la veille : rien autour d’un match, promesses jugées, rechargement identique', { timeout: 900000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-arrivee-')), options = { dataDir: dir, testVm: true, deferredCommits: true, journal: true, savePolicy: 'mois', partieJoueur: true, arriveeClub: true };
  let jeu = M.ouvrir(options);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
    const j0 = m.meta.calendarToday;
    assert.ok(lire(jeu, 'S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>f.date)').includes(plus(j0, 1)), 'on est bien la veille d’un match');
    assert.deepEqual(lettres(jeu).map(x => [x.type, x.date]).sort(), [['arrivee_club', j0], ['arrivee_predecesseur', j0]], 'l’accueil n’attend pas');
    for (let i = 0; i < 20 && !lettres(jeu).some(x => x.type === 'arrivee_promesse'); i++) m = jourSuivant(jeu, m);
    const lettre = lettres(jeu).find(x => x.type === 'arrivee_promesse');
    assert.equal(lettre.classe, 'decision'); assert.equal(lettre.status, 'nouveau');
    assert.deepEqual(lettre.reponses.map(r => r.id), [...lettre.arrivee.options.map(o => o.id), 'rien']);
    assert.deepEqual(lettre.reponses.filter(r => r.id !== 'rien').map(r => r.effets), lettre.arrivee.options.map(o => 'Tenue : ' + o.tenue + ' · sinon ' + o.rompue));
    assert.deepEqual(lettre.reponses.map(r => r.id), ['ecoute', 'jeunes', 'domicile', 'rien'], 'mutations fermées : gagner chez nous');
    // Ne rien promettre : réponse de Gabi aussi, aucun effet, aucun bilan, même bien après trente jours.
    assert.equal(lettre.adjoint, 'rien'); assert.equal(lettre.reponses.at(-1).disponible, true); assert.equal(lettre.reponses.at(-1).genre, 'neutre');
    for (const choix of ['rien', 'deleguer']) {
      const r = lire(jeu, `(()=>{const garde=JSON.stringify(S),C=nativeSystems.domain('clubMail'),A=nativeSystems.domain('arriveeClub'),net=()=>{const c={...S};delete c.clubMail;delete c.arriveeClub;return JSON.stringify(c);};
        try{const t0=net(),rep=C.execute('club_mail_reply',{id:'${lettre.id}',choice:'${choix}'}).clubMailReply,m=S.clubMail.mails.find(x=>x.id==='${lettre.id}');
        S.arriveeClub.jour='2026-01-01';S.arriveeClub.vu=null;S.arriveeClub.envoyes=Object.fromEntries(nativeArriveeData.calendrierVoix.map(c=>[c.type,'2026-08-01']));A.observe('advance_day');A.validate(S);C.validate(S);
        return {meme:t0===net(),rep,choix:m.choice,delegue:m.delegue===true,fin:S.arriveeClub.promesse.fin,bilan:S.clubMail.mails.some(x=>x.type==='arrivee_bilan')};}finally{S=JSON.parse(garde);}})()`);
      assert.equal(r.meme, true, choix + ' : aucun effet'); assert.equal(r.choix, 'rien'); assert.equal(r.fin, 'sans_promesse'); assert.equal(r.bilan, false);
      assert.equal(r.delegue, choix === 'deleguer'); assert.ok(D.textes.sans_promesse.ordinaire.includes(r.rep.resultat), r.rep.resultat);
    }
    // Chaque choix sur une copie de la carrière : rien ne change avant le verdict, puis exactement l'effet annoncé.
    const essai = (choix, prepare) => lire(jeu, `(()=>{const garde=JSON.stringify(S),A=nativeSystems.domain('arriveeClub'),j=()=>({moral:S.morale,confiance:S.trust,supporters:S.pressRelations?.fanTrust});
      try{const m=S.clubMail.mails.find(x=>x.type==='arrivee_promesse');${choix === 'garder' ? "{const o=m.arrivee.options[2];o.id='garder';o.joueurs=S.clubs[S.club].players.slice(0,3).map(p=>p.id);o.fiches=[];delete o.match;}" : ''}
      S.morale=60;S.trust=50;const t0=j();nativeSystems.domain('clubMail').execute('club_mail_reply',{id:m.id,choice:'${choix}'});const t1=j(),p=S.arriveeClub.promesse;
      const jour=p.le;p.le='2026-08-01';p.dejaJoues=[];p.echeance=jour;S.arriveeClub.vu=null;S.arriveeClub.envoyes=Object.fromEntries(nativeArriveeData.calendrierVoix.map(c=>[c.type,jour]));
      (${prepare})(p);A.observe('advance_day');const b=S.clubMail.mails.find(x=>x.type==='arrivee_bilan');A.validate(S);nativeSystems.domain('clubMail').validate(S);return {t0,t1,t2:j(),bilan:b?.arrivee??null,fin:S.arriveeClub.promesse.fin};}
      finally{S=JSON.parse(garde);}})()`);
    const jauges = { ecoute: 'moral', jeunes: 'supporters', garder: 'confiance', domicile: 'confiance' };
    const verdict = (choix, tenue, prepare) => {
      const r = essai(choix, prepare), j = jauges[choix];
      assert.deepEqual(r.t1, r.t0, choix + ' : promettre ne change rien');
      assert.equal(r.fin, tenue ? 'tenue' : 'rompue', choix); assert.equal(r.bilan.tenue, tenue); assert.equal(r.bilan.choix, choix);
      assert.deepEqual(r.bilan.effet, { jauge: j, valeur: tenue ? 2 : -2 });
      assert.deepEqual(r.t2, { ...r.t0, [j]: r.t0[j] + (tenue ? 2 : -2) }, choix + ' : seul l’effet affiché');
      assert.ok(r.bilan.texte && r.bilan.detail.length, choix); return r.bilan;
    };
    const cle = '{season:S.season,week:S.economy.week+1,choice:"ecouter"}';
    verdict('ecoute', true, `p=>{for(const id of p.joueurs){const q=S.clubs[S.club].players.find(x=>x.id===id);ensureSatisfaction(q);q.satisfaction.coachMeeting=${cle};}}`);
    assert.equal(verdict('ecoute', false, `p=>{const q=S.clubs[S.club].players.find(x=>x.id===p.joueurs[0]);ensureSatisfaction(q);q.satisfaction.coachMeeting=${cle};}`).detail.filter(d => d.fait).length, 1);
    verdict('garder', true, 'p=>{}');
    verdict('garder', false, 'p=>{S.clubs[S.club].players=S.clubs[S.club].players.filter(q=>q.id!==p.joueurs[1]);}');
    verdict('garder', false, 'p=>{venteEtat(true).accords.push({id:"accord-99",clubId:S.club,playerId:p.joueurs[0],joueur:"X"});}');
    verdict('jeunes', false, 'p=>{}');
    // Pas encore de match à domicile depuis la promesse : le verdict attend.
    assert.equal(essai('domicile', 'p=>{}').bilan, null);
    // Vrai parcours : promesse d'un jeune, match joué ; un titulaire tenu pour un jeune du centre montre que la feuille du match est lue.
    m = jeu.regler(jeu.call('club_mail_reply', { id: lettre.id, choice: 'jeunes' }));
    assert.equal(lettres(jeu).find(x => x.id === lettre.id).status, 'repondu');
    assert.throws(() => jeu.call('club_mail_reply', { id: lettre.id, choice: 'ecoute' }));
    const temoin = lire(jeu, 'S.lineup[0]'), le = m.meta.calendarToday;
    for (let i = 0; i < 20 && !(lire(jeu, '(S.history||[]).filter(r=>r.pair.includes(S.club)).length') >= 2 && !m.live); i++) {
      if (m.meta.calendarCadence?.matchReady) vm(jeu, `S.arriveeClub.promesse.centre.push(S.lineup.find(Boolean))`);
      m = jourSuivant(jeu, m);
    }
    const suivi = lire(jeu, 'S.arriveeClub.promesse');
    assert.ok(suivi.jeune?.minutes > 0 && suivi.jeune.nom, 'entrée en jeu relevée : ' + JSON.stringify(suivi.jeune) + temoin);
    const d = lire(jeu, `(()=>{const g=JSON.stringify(S);try{const p=S.arriveeClub.promesse;p.choix='domicile';p.jeune=null;p.echeance='${le}';S.arriveeClub.vu=null;nativeSystems.domain('arriveeClub').observe('advance_day');const b=S.clubMail.mails.find(x=>x.type==='arrivee_bilan');return {match:p.match??b?.arrivee.detail[0],bilan:b?.arrivee??null};}finally{S=JSON.parse(g);}})()`);
    assert.ok(Number.isFinite(d.match.pour) && d.match.nom, 'résultat à domicile relevé');
    if (d.bilan) assert.equal(d.bilan.tenue, d.match.pour > d.match.contre);
    controler(lettres(jeu), lire(jeu, 'S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).map(f=>f.date)'));
    const sa = lettres(jeu).find(x => x.type === 'arrivee_saison');
    if (sa) { const ligne = lire(jeu, '(()=>{const r=CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)),i=r.findIndex(x=>x.clubId===S.club);return {rang:i+1,points:r[i].points};})()');
      assert.ok(Number.isInteger(sa.arrivee.points) && Number.isInteger(sa.arrivee.rang), 'points et rang : ' + JSON.stringify(ligne)); assert.ok(sa.corps.includes(sa.arrivee.points + ' point')); }
    // Rechargement : on revient à la dernière sauvegarde et le journal rejoue la suite. Le témoin posé à la main n'y est pas : retiré des deux côtés.
    const empreinte = () => { const s = lire(jeu, 'S'); if (s.arriveeClub.promesse) { delete s.arriveeClub.promesse.centre; delete s.arriveeClub.promesse.jeune; } return { texte: sha(JSON.stringify(s)), graine: jeu.bridge.vm.seed() }; };
    const avant = empreinte(), mails = lettres(jeu); jeu.fermer(); jeu = M.ouvrir(options);
    assert.deepEqual(empreinte(), avant); assert.deepEqual(lettres(jeu), mails);
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Sans la marque : ni lettre ni état ; une carrière déjà commencée ne reçoit rien ensuite', { timeout: 600000 }, () => {
  const sans = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: false });
  let texte;
  try {
    sans.regler(sans.call('new_career', { mode: 'world-champ', club: 29, start: 'premiers-clubs' }));
    assert.equal(lire(sans, 'S.arriveeClub??null'), null); assert.equal(lettres(sans).length, 0);
    texte = sans.call('export').meta.exportText;
  } finally { sans.fermer(); }
  const avec = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true });
  try {
    let m = avec.regler(avec.call('import', { text: texte }));
    for (let i = 0; i < 3; i++) m = jourSuivant(avec, m);
    assert.equal(lire(avec, 'S.arriveeClub??null'), null); assert.equal(lettres(avec).length, 0);
  } finally { avec.fermer(); }
});

test('Club créé et fondé cette saison : pas de lettre d’un ancien coach, les autres courriers gardent leur jour', { timeout: 600000 }, () => {
  const { fiche } = require('./helpers/club-cree.cjs');
  const jours = annee => {
    const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true });
    try {
      let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'premiers-clubs', clubCree: fiche(29, { annee }) }));
      for (let i = 0; i < 4; i++) m = jourSuivant(jeu, m);
      return Object.fromEntries(lettres(jeu).map(x => [x.type, x.date]));
    } finally { jeu.fermer(); }
  };
  const ancien = jours(1907), neuf = jours(2026);
  assert.ok(ancien.arrivee_predecesseur, 'club ancien : la lettre arrive');
  delete ancien.arrivee_predecesseur;
  assert.deepEqual(neuf, ancien);
});
