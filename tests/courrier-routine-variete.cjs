'use strict';
// Courrier de routine varié (club-mail-routine.json, marque varieteRoutine, demande de Léo du 30/12/2026) :
//   a. données : assez de tournures, toutes différentes, courtes, variables connues ;
//   b. sur les rencontres d'une saison (recevoir la veille de chacune), une tournure ne revient qu'une fois les autres servies ;
//   c. même partie, mêmes textes ; validation de la carrière acceptée ;
//   d. ligne de journal d'avant la marque : anciennes tournures, aucune mémoire écrite.
//   e. lettres qui reviennent le plus (`courrier`, `mots`, marque varieteCourrier, même jour) : huit tournures au moins, chacune lue
//      telle qu'elle s'affiche, avec tous ses faits ; sans la marque, les formulations de club-mail.json.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/club-mail-routine.json');
const M = require('./helpers/carriere-monde.cjs');

test('Données : tournures en nombre, différentes et lisibles sur une page', () => {
  const pools = { ...Object.fromEntries(Object.entries(R.meteo).map(([k, v]) => ['meteo:' + k, v])), pelouse: R.pelouse,
    ...Object.fromEntries(Object.entries(R.affluence).map(([k, v]) => ['affluence:' + k, v])), rivaux: R.rivaux, echos_mercato: R.echos_mercato, rapport_centre: R.rapport_centre };
  const connues = new Set(['adversaire', 'quand', 'vent', 'pelouse', 'public', 'capacite', 'taux', 'liste', 'rang', 'arrivee', 'n', 'n_s']);
  for (const [nom, pool] of Object.entries(pools)) {
    // Rare (déluge, grand vent, forte chaleur) ou mensuel (centre) : six ; le reste, qui revient toutes les semaines : huit au moins.
    assert.ok(pool.length >= (/deluge|grandvent|chaleur|centre/.test(nom) ? 6 : 8), nom + ' : ' + pool.length);
    assert.equal(new Set(pool.map(f => f.sujet)).size, pool.length, nom + ' : objets différents');
    for (const f of pool) {
      const texte = [f.sujet, f.corps, f.avant, f.apres].filter(Boolean).join(' ');
      for (const [, v] of texte.matchAll(/\{([^}]+)\}/g)) assert.ok(connues.has(v), nom + ' : ' + v);
      assert.doesNotMatch(texte, /fictif|généré|\bIA\b|undefined|\bde \{adversaire\}|\bà \{adversaire\}|'/, texte);
      assert.ok(texte.length <= 260, nom + ' trop long : ' + texte);
      if (/\{public\}|\{taux\}/.test(texte)) assert.equal(f.public, true, 'chiffre du public sans condition : ' + texte);
    }
  }
  for (const [cas, pool] of Object.entries(R.affluence)) assert.ok(pool.filter(f => !f.public).length >= 8, cas + ' : tournures sans chiffre');
});

test('Page du matin : liste fermée, seulement des lettres que le moteur classe en routine', () => {
  const source = require('node:fs').readFileSync(require('node:path').join(__dirname, '../native/godot/ui/immersive08/reception_matin.gd'), 'utf8');
  const page = JSON.parse(source.match(/^const ROUTINE := (\[.*\])$/m)[1]), types = require('../native/engine/club-mail.json').types;
  assert.deepEqual(page, ['meteo', 'pelouse', 'affluence', 'rivaux', 'echos_mercato', 'rapport_centre', 'tour_championnats', 'article', 'arbitre', 'anniversaire']);
  for (const type of page) {
    assert.equal(types[type].nature, 'routine', type);
    assert.doesNotMatch(types[type].expediteur, /président|conseil/i, type);
  }
});

const HEBDO = Object.entries(R.courrier).flatMap(([type, v]) => Array.isArray(v) ? [[type, '', v]] : Object.entries(v).map(([cas, l]) => [type, cas, l]));
// Faits que chaque tournure du type doit garder.
const FAITS = { blessure: ['joueur', 'cause', 'blessure_bas', 'duree', 'retour', 'conseil', 'impact', 'infirmerie'], kine_bilan: ['liste'], retour_blesse: ['joueur'], anniversaire: ['joueur'],
  analyse_video: ['score'], seance_adjoint: ['mode', 'condition'], analyste: ['adversaire', 'faiblesse'], arbitre: ['arbitre', 'tendances', 'resume', 'conseil'], article: ['titre', 'score', 'adversaire'],
  plan_adverse: ['adversaire', 'titre_bas', 'raison', 'confiance', 'conseil'], moral_groupe: ['humeur', 'moral'], entraineur_avants: ['melees', 'melees_total', 'touches', 'touches_total'], entraineur_arrieres: [],
  tour_championnats: ['carton', 'leader', 'serie'], bilan_match: ['adversaire', 'score', 'un', 'deux', 'trois', 'axe'] };

test('Lettres hebdomadaires : huit tournures au moins, toutes différentes, tous les faits gardés', () => {
  const types = require('../native/engine/club-mail.json').types;
  assert.deepEqual(Object.keys(R.courrier).sort(), Object.keys(FAITS).sort());
  for (const [type, cas, pool] of HEBDO) {
    const nom = type + (cas && ':' + cas);
    assert.ok(types[type], nom);
    assert.ok(pool.length >= (cas === 'nul' ? 4 : 8), nom + ' : ' + pool.length);
    assert.ok(new Set(pool.map(f => f.sujet)).size >= pool.length - 1, nom + ' : objets différents');
    assert.equal(new Set(pool.map(f => f.corps)).size, pool.length, nom);
    for (const f of pool) {
      const texte = f.sujet + ' ' + f.corps;
      assert.doesNotMatch(texte, /fictif|généré|\bIA\b|'|\{(limite|delai|echeance)\}/, texte);
      for (const k of [...FAITS[type], ...(cas === 'surprise' ? ['surprise'] : [])]) assert.match(texte, new RegExp('\\{' + k.replace('_bas', '(_bas)?') + '(_maj)?\\}'), nom + ' sans {' + k + '} : ' + texte);
    }
  }
  for (const [nom, listes] of Object.entries(R.mots)) for (const [cas, liste] of Object.entries(listes)) {
    assert.ok(liste.filter(x => !x.si).length >= (/rechute|confiance|titrenul/.test(nom + cas) ? 5 : 6), nom + ':' + cas);
    assert.equal(new Set(liste.map(x => x.t || x)).size, liste.length, nom + ':' + cas);
  }
});

const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const saison = (avant, types = ['meteo', 'pelouse'], matchs = Infinity) => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    if (avant) jeu.bridge.vm.run(`globalThis.${avant}=true`);
    const depart = lire(jeu, 'CDWorldCareer.calendarToday(S)'), recevoir = j => jeu.bridge.vm.run(`nativeSystems.domain('clubMail').recevoir(S,'${j}')`);
    recevoir(depart);
    const dates = lire(jeu, `S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&f.date>'${plus(depart, 1)}').map(f=>f.date).sort()`).slice(0, matchs);
    const recus = new Map();
    for (const date of dates) {
      recevoir(plus(date, -1));
      for (const m of lire(jeu, `S.clubMail.mails.filter(m=>${JSON.stringify(types)}.includes(m.type))`)) recus.set(m.id, m);
    }
    const valide = jeu.bridge.vm.run(`nativeSystems.domain('clubMail').validate(S)`);
    const projetes = lire(jeu, `nativeSystems.domain('clubMail').project(S).mails.filter(m=>['meteo','pelouse'].includes(m.type)).map(m=>({type:m.type,sujet:m.sujet,corps:m.corps}))`);
    return { recus: [...recus.values()], projetes, valide, tours: lire(jeu, 'S.clubMail.memo.tours??null') };
  } finally { jeu.fermer(); }
};

test('Lettres hebdomadaires : chaque tournure se lit en entier, chaque fait y est dit', { timeout: 200000 }, () => {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
  try {
    M.creer(jeu);
    const vars = { joueur: 'Aubin Escande', poste: 'Pilier gauche', adversaire: 'Aurillac', prochain: 'Aurillac', classement: '3e sur 14 au classement', forme: 'V-D-V', score: '24-17', blessure: 'Entorse du genou', blessure_bas: 'entorse du genou',
      cause: 'Il est sorti touché sur le terrain d’Aurillac (24-17, le 18/10).', duree: '3 semaines', retour: '08/11', conseil: 'Un avis', impact: 'Il manquera le prochain match contre Aurillac (25/10) : prévois son remplaçant dans la composition.', infirmerie: 'Aubin Escande (entorse du genou, 3 sem.)',
      n: 1, liste: 'Aubin Escande (3 sem.)', mode: 'normal', condition: 88, faiblesse: 'leur alignement en touche', arbitre: 'Tom Hallworth (GB)', tendances: 'laisse vivre les rucks (2/5)', resume: 'Laisse vivre les rucks.', titre: 'Mission accomplie',
      quand: 'demain', lecteur: 'Paul Roy, notre analyste vidéo,', titre_bas: 'ils vont jouer au large', raison: 'en outsiders, ils fermeront le jeu', confiance: 'La lecture est nette.', capitaine: 'Luc Roy', humeur: 'ça travaille bien, ça parle peu', moral: 61,
      melees: 1, melees_total: 6, touches: 9, touches_total: 14, carton: 'Exeter 40-3 face à Dublin', surprise: 'Brive a fait tomber Oyonnax', leader: 'Exeter (30 pts)', serie: 'aucune équipe ne s’envole', resultat: 'la victoire', un: 'mêlée solide, 8 sur 8', deux: 'touche propre, 9 sur 9', trois: 'discipline tenue, 7 pénalités seulement', axe: 'la conquête' };
    const lettres = HEBDO.flatMap(([type, cas, pool]) => pool.map((_, t) => ({ type, t, vars: { ...vars, ...(cas ? { cas } : {}), ...(type === 'blessure' ? { cause_t: t, impact_t: t } : {}) } })));
    const lues = JSON.parse(jeu.bridge.vm.run(`(()=>{const L=${JSON.stringify(lettres)},st=S.clubMail||(S.clubMail=(nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S)),S.clubMail)),garde=st.mails,out=[];
      for(let i=0;i<L.length;i+=80){st.mails=L.slice(i,i+80).map((x,k)=>({id:'mail-'+(k+1),type:x.type,date:CDWorldCareer.calendarToday(S),f:0,t:x.t,vars:x.vars,player:null,status:'info',choice:null}));
        const p=nativeSystems.domain('clubMail').project(S).mails;for(const m of st.mails){const y=p.find(z=>z.id===m.id);out.push({type:m.type,sujet:y.sujet,corps:y.corps});}}
      st.mails=garde;return JSON.stringify(out)})()`));
    assert.equal(lues.length, lettres.length);
    for (const [i, x] of lues.entries()) {
      if (process.env.CD_LIRE_LETTRES) console.log(`[${x.type}] ${x.sujet}\n   ${x.corps.replace(/\n/g, ' / ')}`);
      assert.doesNotMatch(x.sujet + x.corps, /\{|\}|undefined|NaN| {2}|\b[dD]e [AEIOU]|\.\.|,\.|: \./, x.corps);
      for (const k of FAITS[x.type]) if (!['cause', 'impact'].includes(k)) assert.ok((x.sujet + x.corps).toLowerCase().includes(String(vars[k]).toLowerCase()), x.type + ' : ' + k + ' absent de ' + x.corps);
      if (x.type === 'blessure') { assert.match(x.corps, /Aurillac \(24-17, le 18\/10\)/, 'cause'); assert.match(x.corps, /25\/10/, 'match manqué'); }
      if (lettres[i].vars.cas === 'surprise') assert.match(x.corps, /Brive a fait tomber Oyonnax/);
    }
  } finally { jeu.fermer(); }
});

test('Une saison de veilles de match : la tournure la moins récente d’abord, la même suite à chaque fois', { timeout: 280000 }, () => {
  const a = saison(null);
  assert.ok(a.recus.length >= 20, 'assez de lettres : ' + a.recus.length);
  assert.equal(a.valide, true);
  const pools = {};
  for (const m of a.recus) {
    const nom = m.type === 'meteo' ? 'meteo:' + m.vars.cas : 'pelouse', taille = m.type === 'meteo' ? R.meteo[m.vars.cas].length : R.pelouse.length;
    const suite = (pools[nom] ??= []);
    assert.ok(Number.isInteger(m.t) && m.t < taille);
    assert.ok(!suite.slice(-(taille - 1)).includes(m.t), nom + ' : tournure ' + m.t + ' revenue trop tôt (' + suite + ')');
    suite.push(m.t);
  }
  for (const m of a.projetes) assert.doesNotMatch(m.sujet + m.corps, /\{|\}|undefined| {2}/, m.corps);
  const textes = a.recus.map(m => [m.type, m.t, m.vars.pelouse, m.vars.vent].join('|'));
  assert.deepEqual(saison(null).recus.map(m => [m.type, m.t, m.vars.pelouse, m.vars.vent].join('|')), textes);
  const b = saison('nativeAncienVarieteRoutine');
  assert.equal(b.tours, null);
  assert.ok(b.recus.length === a.recus.length && b.recus.every(m => m.t === undefined && m.vars.cas === undefined));
  assert.deepEqual(b.recus.map(m => [m.id, m.type, m.date, m.f]), a.recus.map(m => [m.id, m.type, m.date, m.f]), 'mêmes lettres, mêmes jours');
});

test('Ligne de journal sans varieteCourrier : mêmes lettres, mêmes jours, formulations d’avant', { timeout: 200000 }, () => {
  const types = ['meteo', 'arbitre', 'plan_adverse', 'analyste'], cle = m => [m.id, m.type, m.date, m.f, m.status];
  const a = saison(null, types, 5), b = saison('nativeAncienVarieteCourrier', types, 5);
  assert.ok(a.recus.some(m => m.type === 'arbitre') && a.valide && b.valide, 'lettres d’arbitre reçues');
  assert.deepEqual(b.recus.map(cle), a.recus.map(cle));
  for (const [i, m] of a.recus.entries()) {
    const vieux = b.recus[i];
    assert.ok(Number.isInteger(m.t), m.type);
    if (m.type === 'meteo') { assert.deepEqual(vieux, m, 'routine du matin inchangée'); continue; }
    assert.equal(vieux.t, undefined);
    for (const k of Object.keys(vieux.vars)) if (!['conseil', 'confiance'].includes(k)) assert.equal(m.vars[k], vieux.vars[k], m.type + '.' + k);
  }
  assert.ok(Object.keys(b.tours).every(k => /^(meteo|pelouse|pelouses|vent|affluence|rivaux|echos_mercato|rapport_centre)(:|$)/.test(k)), JSON.stringify(b.tours));
});
