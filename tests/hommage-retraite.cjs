'use strict';
// Retraite d'un joueur marquant (native/engine/hommage-retraite.cjs) : qui y a droit, souvenirs tirés des seuls faits enregistrés,
// mot du joueur sans trou ni répétition d'une scène à la suivante, les autres partants inchangés. Fonctions pures, sans moteur.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const H = require('../native/engine/hommage-retraite.cjs');
const { cas, legendesDuCas } = require('./helpers/hommage-scenes.cjs');

const joueurs = ['a', 'b', 'c', 'd', 'e'].map((id, i) => ({ id, name: 'Jean JOUEUR' + id.toUpperCase(), pos: ['Centre', 'Demi d’ouverture', 'Ailier', 'Pilier gauche', 'Talonneur'][i] }));
const nomClub = id => 'Club ' + id;
const scene = (k, options = {}) => legendesDuCas(k, joueurs, 2, { nomClub, ...options }).scenes[0];
const tous = cas(joueurs.map(j => j.id));

test('souvenirs : seulement ce que la carrière a gardé, trois au plus, du plus ancien au plus récent', () => {
  const genres = Object.fromEntries(tous.map(k => [k.nom, scene(k).hommage.souvenirs.map(s => s.genre)]));
  assert.deepEqual(genres, {
    'enfant-du-club': ['debut', 'titre', 'capitaine'],
    'revenu-de-blessure': ['blessure', 'points', 'fidelite'],
    recrue: ['recrue', 'montee', 'essais'],
    'record-selection': ['selection', 'record', 'essais'],
    'deux-souvenirs': ['capitaine', 'fidelite'],
  });
  const [debut, titre, capitaine] = scene(tous[0]).hommage.souvenirs;
  assert.deepEqual(debut.match, { pour: 26, contre: 19, adversaire: { id: 5, nom: 'Club 5' } });
  assert.equal(debut.saison, '2027-28');
  assert.deepEqual([titre.detail, titre.matchs, titre.match.pour], ['Championnat', 24, 23]);
  assert.equal(capitaine.nombre, 2, 'la saison en cours n’est pas encore au compte');
  const points = scene(tous[1]).hommage.souvenirs.find(s => s.genre === 'points');
  assert.deepEqual([points.titre, points.detail], ['596 points', 'dont 212 en 2029-30']);
  assert.equal(scene(tous[2]).hommage.souvenirs.at(-1).detail, 'en 4 saisons', 'aucune saison ne se détache');
});

test('un titre ou une montée sans lui n’est pas un souvenir commun', () => {
  const absent = structuredClone(tous[0]);
  absent.lignes.find(l => l[0] === 6)[1] = 3; // trois matchs sur trente l'année du titre
  assert.ok(!scene(absent).hommage.souvenirs.some(s => s.genre === 'titre'));
  // Blessure dont il n'est pas revenu : rien.
  const fini = structuredClone(tous[1]);
  fini.faits = [[fini.id, 1, 5, 10, 30], [fini.id, 2, 5, 40, 30]];
  assert.ok(!scene(fini).hommage.souvenirs.some(s => s.genre === 'blessure'));
  // Record ou sélection d'un autre : rien.
  const autre = structuredClone(tous[3]);
  for (const m of autre.moments) m.joueur.id = 'zz';
  assert.deepEqual(scene(autre).hommage.souvenirs.map(s => s.genre).filter(g => g === 'record' || g === 'selection'), []);
});

test('prolongé sous tes ordres : il est resté ; arrivé autour du nouvel an : aucune année avancée', () => {
  const fidele = structuredClone(tous[4]);
  fidele.capitaine = []; fidele.faits = [[fidele.id, 3, 2, 30, 6], [fidele.id, 3, 3, 30, 8]];
  const h = scene(fidele).hommage;
  assert.deepEqual(h.souvenirs.map(s => [s.genre, s.saison]), [['prolongation', '2027-28'], ['fidelite', null]]);
  assert.equal(h.mot.sujet, 'prolongation');
  const hiver = structuredClone(tous[2]);
  hiver.moments = []; hiver.lignes = hiver.lignes.map(l => [l[0], l[1], 0, 0]); hiver.mouvements[0][3] = 22;
  assert.equal(scene(hiver).hommage.mot.sujet, 'fidelite');
  assert.deepEqual(scene(hiver).hommage.souvenirs.map(s => s.genre), ['recrue', 'fidelite']);
});

test('seuil : une retraite, deux saisons ensemble, une histoire ; sinon la scène d’adieux habituelle', () => {
  const court = structuredClone(tous[4]);
  court.capitaine = []; court.lignes = [[1, 9, 0, 0], [2, 9, 0, 0], [3, 9, 0, 0], [4, 9, 0, 0]];
  assert.ok(scene(court), 'cadre (quatre saisons) : toujours sa scène d’adieux');
  assert.equal(scene(court).hommage, undefined, 'mais pas de haie d’honneur');
  assert.equal(H.poids({ avecToi: { matchs: 200, saisons: 1 } }), 0, 'une seule saison ensemble');
  assert.equal(H.poids({ avecToi: null }), 0);
  // Fin de contrat : rien. Trois marquants la même année : les deux plus forts.
  const base = { avecToi: { matchs: 90, essais: 12, points: 60, saisons: 4 }, capitaine: 0 };
  const lignes = [[2, 30, 4, 20], [3, 30, 4, 20], [4, 30, 4, 20]];
  const partants = ['x', 'y', 'z', 'w'].map((id, i) => ({ ...base, id, avecToi: { ...base.avecToi, matchs: 90 + i }, motif: id === 'w' ? 'finContrat' : 'retraite' }));
  const m = H.hommages({ partants, releve: { club: 2, saison: 4, saisons: [], carrieres: partants.map(p => [p.id, lignes]) }, memoire: {}, libelle: s => String(2026 + s), nomClub });
  assert.deepEqual([...m.keys()], ['z', 'y']);
  assert.notEqual(m.get('z').mot.voix, m.get('y').mot.voix);
});

test('mots : toutes les voix savent parler de tout, aucun trou, jamais deux fois de suite la même chose', () => {
  for (const voix of H.VOIX) {
    const T = H.TEXTES.voix[voix];
    assert.deepEqual(Object.keys(T).filter(g => g !== 'fin').sort(), [...H.PAROLE].sort(), voix);
    assert.equal(new Set(T.fin).size, 4, voix);
  }
  const phrases = H.VOIX.flatMap(v => Object.values(H.TEXTES.voix[v]).flat());
  assert.equal(new Set(phrases).size, phrases.length, 'aucune phrase en double');
  for (const p of phrases) {
    assert.ok(p.length <= 150, p);
    assert.doesNotMatch(p, /'|\.\.\.| [!?;:](?! )|fictif/u, p);
    assert.match(p, /[.!?]$/u, p);
  }
  // Vingt scènes de suite : voix différente de la précédente, phrase de fin jamais revue.
  const fins = [];
  let avant = null;
  for (let tour = 0; tour < 20; tour++) for (const k of tous) {
    const choisis = scene(k).hommage.souvenirs, m = H.mot(choisis, { avecToi: { matchs: 99 } }, tour);
    for (const p of m.phrases) assert.doesNotMatch(p, /[{}]|undefined|null/u, p);
    if (k !== tous[0]) continue;
    assert.notEqual(m.voix, avant); avant = m.voix; fins.push(m.phrases[1]);
  }
  assert.equal(new Set(fins).size, 20);
  // Même scène rouverte : même mot.
  assert.deepEqual(scene(tous[2]), scene(tous[2]));
});

test('débuts contre un club sans nom : il parle d’autre chose', () => {
  const s = scene(tous[0], { nomClub: () => null });
  assert.notEqual(s.hommage.mot.sujet, 'debut');
  assert.doesNotMatch(s.hommage.mot.phrases.join(' '), /null|undefined|[{}]/u);
});
