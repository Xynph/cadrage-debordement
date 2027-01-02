'use strict';
// Une façon de parler par personnage (club-mail-voix.json, courrier-arrivee.json, docs/voix-des-personnages.md, marque voixCourrier, 02/01/2027) :
//   a. données : six tournures au moins, courtes, sans trou inconnu, sans mot qui accorde le manager ;
//   b. chaque lettre se lit en entier ; le président écrit selon son tempérament, à l'arrivée comme ensuite ;
//   c. mêmes lettres, mêmes jours, même carrière avec et sans la marque ; journal coupé net rejoué à l'identique dans les deux cas.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const V = require('../native/engine/club-mail-voix.json');
const R = require('../native/engine/club-mail-routine.json');
const A = require('../native/engine/courrier-arrivee.json');
const TYPES = require('../native/engine/club-mail.json').types;
const M = require('./helpers/carriere-monde.cjs');

const POOLS = Object.entries(V).filter(([k]) => k !== '_doc').flatMap(([type, v]) => Array.isArray(v) ? [[type, '', v]] : Object.entries(v).map(([cas, l]) => [type, cas, l]));
const trous = t => [...t.matchAll(/\{([^}]+)\}/g)].map(x => x[1]);
const DU_MANAGER = /\b(tu es|tu seras|tu étais) (\p{L}+é|seul|prêt|sûr|content|arrivé|venu)\b|\b(être|es|sois)-?(en)? (seul|prêt|sûr|content)\b/iu;
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
const sha = t => crypto.createHash('sha256').update(t, 'utf8').digest('hex');

test('Données : six tournures au moins par lettre, plus courtes qu’avant, trous connus', () => {
  assert.ok(new Set(POOLS.map(p => p[0])).size >= 15);
  assert.deepEqual(Object.keys(V.president), ['jovial', 'ambitieux', 'bourru']);
  const moyenne = l => l.reduce((n, x) => n + x.corps.length, 0) / l.length;
  for (const [type, cas, pool] of POOLS) {
    const nom = type + (cas && ':' + cas), avant = TYPES[type].formulations, connus = new Set(avant.flatMap(f => trous(f.sujet + f.corps)));
    assert.ok(pool.length >= 6 && new Set(pool.map(f => f.corps)).size === pool.length && new Set(pool.map(f => f.sujet)).size === pool.length, nom);
    assert.ok(moyenne(pool) <= moyenne(avant) + 12, nom + ' : plus long qu’avant');
    for (const f of pool) {
      const t = f.sujet + ' ' + f.corps;
      for (const k of trous(t)) assert.ok(connus.has(k.replace(/_maj$/, '')), nom + ' : {' + k + '} inconnu');
      assert.doesNotMatch(t, /fictif|généré|\bIA\b|'|\bpack\b| {2}|\.\./i, t); assert.doesNotMatch(t, DU_MANAGER, t);
      assert.match(f.corps, /[.?!}]$/u, t);
    }
  }
  for (const [type, situations] of Object.entries(A.avant.textes)) for (const s of Object.keys(situations)) {
    assert.ok(A.textes[type][s].length >= 6, type + '/' + s);
    for (const t of A.textes[type][s]) assert.doesNotMatch(t, DU_MANAGER, t);
  }
  for (const k of Object.keys(A.avant.sujets)) assert.ok(A.sujets[k].length >= 6, k);
});

test('Plaisanteries : aucune sur un sujet grave, un texte sobre sur trois au moins, familles déclarées', () => {
  const lettres = (o, nom) => Array.isArray(o) ? [[nom, o]] : Object.entries(o).flatMap(([k, v]) => lettres(v, nom + ':' + k));
  const tout = [...['meteo', 'affluence', 'pelouse', 'rapport_centre', 'echos_mercato'].flatMap(k => lettres(R[k], k)), ...lettres(R.courrier, 'courrier'), ...POOLS.map(([t, c, p]) => [t + ':' + c, p])];
  for (const [nom, pool] of tout) {
    const sobres = pool.filter(f => !f.blague).length;
    assert.ok(sobres * 3 >= pool.length, nom + ' : ' + sobres + ' texte(s) sobre(s) sur ' + pool.length);
    if (/blessure|commotion|joker/.test(nom)) assert.equal(sobres, pool.length, nom + ' : aucune plaisanterie');
  }
  // Reçues plus de quarante fois par saison : quatorze textes, trois plaisanteries au plus.
  for (const k of ['seance_adjoint', 'kine_bilan']) { assert.ok(R.courrier[k].length >= 12, k); assert.ok(R.courrier[k].filter(f => f.blague).length <= 3, k); }
  // Le président ne dit pas sa confiance avec la même phrase d'une lettre à l'autre.
  const dites = Object.values(V.president).flat().map(f => f.corps.match(/[^.!?\n]*\{niveau(_maj)?\}/)[0].trim());
  assert.ok(new Set(dites).size >= 15, 'façons de dire la confiance : ' + new Set(dites).size);
});

test('Chaque lettre se lit en entier ; le président garde la même façon de parler', { timeout: 300000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    const vars = { joueur: 'Aubin Escande', poste: 'Pilier gauche', age: 24, prochain: 'Aurillac', adversaire: 'Aurillac', acheteur: 'Agen', classement: '3e sur 14 au classement', forme: 'V-D-V', niveau: 'solide', message: 'Le projet avance.', salaire: '1 200', parcours: '4 matchs disputés cette saison',
      montant: '90 000 €', valeur: '100 000 €', delai: 'jusqu’à la fin de la semaine prochaine', origine: 'Ils sont venus le chercher.', n: 4, liste: 'Aubin Escande (pilier gauche)', relais: ' Je trancherai en mars.', etat: 'satisfait', bilan: '2 victoire(s) sur les 3 derniers matchs', condition: 88, 'chargés': 3, match: '28/08',
      minutes: 40, motif: 'évaluation HIA non concluante pendant le match', jours: 12, retour: '30/09', antecedents: 'C’est sa première commotion.', limite: '31/03', integration: 'il a trouvé sa place, les gars l’apprécient.', fm: false };
    const LIMITES = { president: [{ niveau: 'entamée', message: 'Il va falloir réagir vite.' }, { niveau: 'réelle mais conditionnelle' }], tests_physiques: [{ 'chargés': 0 }, { 'chargés': 1 }], contrats: [{ n: 1 }], temps_de_jeu: [{ minutes: 0 }] };
    const lettres = POOLS.flatMap(([type, cas, pool]) => pool.flatMap((_, t) => [{}, ...(LIMITES[type] || [])].map(x => ({ type, t, vars: { ...vars, ...x, ...(cas ? { cas } : {}) } }))));
    const lues = JSON.parse(jeu.bridge.vm.run(`(()=>{const L=${JSON.stringify(lettres)},D=nativeSystems.domain('clubMail'),J=CDWorldCareer.calendarToday(S);D.recevoir(S,J);const st=S.clubMail,garde=st.mails,out=[];
      for(let i=0;i<L.length;i+=80){st.mails=L.slice(i,i+80).map((x,k)=>({id:'mail-'+(k+1),type:x.type,date:J,f:0,t:x.t,vars:x.vars,player:null,status:'info',choice:null}));
        const p=D.project(S).mails;for(const m of st.mails){const y=p.find(z=>z.id===m.id);out.push({type:m.type,cas:m.vars.cas||'',sujet:y.sujet,corps:y.corps});}}
      st.mails=garde;return JSON.stringify(out)})()`));
    assert.equal(lues.length, lettres.length);
    for (const x of lues) {
      if (process.env.CD_LIRE_LETTRES) console.log(`[${x.type} ${x.cas}] ${x.sujet}\n   ${x.corps.replace(/\n+/g, ' / ')}`);
      assert.doesNotMatch(x.sujet + x.corps, /\{|\}|undefined|NaN| {2}|\b[dD]e [AEIOU]|\.\.|,\.|: \.|\(s\)/, x.type + ' : ' + x.corps);
    }
    // Tempérament du président : celui de la direction du club ; un président prudent parle comme un bourru.
    for (const [traits, ton] of [[{ patience: 20, prudence: 50, ambition: 50 }, 'bourru'], [{ patience: 80, prudence: 50, ambition: 50 }, 'jovial'], [{ patience: 50, prudence: 30, ambition: 80 }, 'ambitieux'], [{ patience: 50, prudence: 80, ambition: 30 }, 'bourru']]) {
      const r = lire(jeu, `(()=>{const garde=JSON.stringify(S);try{Object.assign(S.clubDirections.clubs[S.club].president.traits,${JSON.stringify(traits)});S.round=5;
        let j='2026-09-01';S.clubMail=null;delete S.clubMail;const D=nativeSystems.domain('clubMail');let m=null;
        for(let i=0;i<60&&!m;i++){j=new Date(Date.parse(j+'T00:00:00Z')+86400000).toISOString().slice(0,10);D.recevoir(S,j);m=S.clubMail.mails.find(x=>x.type==='president')}
        return m?{cas:m.vars.cas,t:m.t}:null}finally{S=JSON.parse(garde)}})()`);
      assert.ok(r, 'lettre du président reçue'); assert.equal(r.cas, ton); assert.ok(Number.isInteger(r.t));
    }
    // Confiance entamée : jamais une plaisanterie, quelle que soit la suite des lettres ; sinon jamais deux de la même famille en une semaine.
    const suite = confiance => lire(jeu, `(()=>{const garde=JSON.stringify(S);try{S.round=5;S.trust=${confiance};let j='2026-09-01';delete S.clubMail;const D=nativeSystems.domain('clubMail'),vus=new Map();
      for(let i=0;i<150;i++){j=new Date(Date.parse(j+'T00:00:00Z')+86400000).toISOString().slice(0,10);D.recevoir(S,j);for(const m of S.clubMail.mails)vus.set(m.id,{type:m.type,date:m.date,t:m.t,cas:m.vars.cas,niveau:m.vars.niveau})}
      return [...vus.values()]}finally{S=JSON.parse(garde)}})()`);
    const texte = m => { const p = V[m.type] ?? R.courrier[m.type]; return (Array.isArray(p) ? p : p?.[m.cas])?.[m.t]; };
    const basse = suite(20).filter(m => m.type === 'president');
    assert.ok(basse.length >= 2, 'lettres du président : ' + basse.length);
    for (const m of basse) { assert.equal(m.niveau, 'entamée'); assert.equal(texte(m).blague, undefined, texte(m).corps); }
  } finally { jeu.fermer(); }
});

test('Avec ou sans la marque : mêmes lettres, même carrière ; journal coupé net rejoué à l’identique', { timeout: 900000 }, () => {
  const dossiers = [], bilans = [], copie = () => { const d = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-voixc-')); dossiers.push(d); return d; };
  // Hors textes : tout ce que la marque a le droit de changer est retiré.
  const nu = s => { const c = structuredClone(s); for (const m of c.clubMail.mails) { delete m.t; delete m.verdict; if (m.type === 'president') delete m.vars.cas; if (m.arrivee) { delete m.arrivee.mot; delete m.arrivee.accroche; delete m.vars.mot; delete m.vars.sujet; } } delete c.clubMail.memo.tours; return c; };
  try {
    for (const voix of [false, true]) {
      const dir = copie(), coupe = copie(), options = { testVm: true, deferredCommits: true, journal: true, savePolicy: 'mois', partieJoueur: true, arriveeClub: true, mandatoryPress: false };
      const jeu = M.ouvrir({ ...options, dataDir: dir, voixCourrier: voix });
      let etat, graine, lus;
      const mails = j => lire(j, `nativeSystems.domain('clubMail').project(S).mails.map(m=>[m.id,m.sujet,m.corps])`);
      try {
        let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }));
        for (let i = 0; i < 6; i++) { const r = jeu.brut('advance_day', { fromDate: m.meta.calendarToday }); if (!r.ok) break; m = jeu.regler(r.model); }
        etat = lire(jeu, 'S'); graine = jeu.bridge.vm.seed(); lus = mails(jeu);
        fs.cpSync(dir, coupe, { recursive: true, filter: f => !f.endsWith('.lock') });
      } finally { jeu.fermer(); }
      bilans.push(nu(etat));
      const arrivee = etat.clubMail.mails.find(x => x.type === 'arrivee_club');
      assert.ok(arrivee, 'lettre du président à l’arrivée');
      assert.ok((voix ? A.textes : A.avant.textes).arrivee_club[arrivee.arrivee.situation].some(t => t.split('{')[0] === arrivee.arrivee.mot.slice(0, t.split('{')[0].length)), arrivee.arrivee.mot);
      const apres = M.ouvrir({ ...options, dataDir: coupe });
      try { assert.deepEqual(mails(apres), lus); assert.equal(sha(JSON.stringify(lire(apres, 'S'))), sha(JSON.stringify(etat))); assert.equal(apres.bridge.vm.seed(), graine); } finally { apres.fermer(); }
    }
    assert.deepEqual(bilans[1], bilans[0], 'la marque ne change que des textes');
  } finally { for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true }); }
});
