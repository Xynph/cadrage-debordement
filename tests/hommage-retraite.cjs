'use strict';
// Retraite d'un joueur marquant (native/engine/hommage-retraite.cjs) : quand, qui, souvenirs tirés des seuls faits enregistrés,
// plaque, mot du joueur ; les autres partants inchangés. Fonctions pures, et la fin de saison du club sur la fonction du moteur.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const H = require('../native/engine/hommage-retraite.cjs');
const { cas, legendesDuCas } = require('./helpers/hommage-scenes.cjs');

const joueurs = ['a', 'b', 'c', 'd', 'e'].map((id, i) => ({ id, name: 'Jean JOUEUR' + id.toUpperCase(), pos: ['Centre', 'Demi d’ouverture', 'Ailier', 'Pilier gauche', 'Talonneur'][i] }));
const nomClub = id => 'Club ' + id;
const scene = (k, options = {}) => legendesDuCas(k, joueurs, 2, { nomClub, ...options }).scenes[0];
const tous = cas(joueurs.map(j => j.id));
const avec = (i, f) => { const k = structuredClone(tous[i]); f(k); return k; };
const genres = k => scene(k).hommage.souvenirs.map(s => s.genre);

test('souvenirs : trois au plus, du plus ancien au plus récent', () => {
  assert.deepEqual(Object.fromEntries(tous.map(k => [k.nom, genres(k)])), {
    'enfant-du-club': ['debut', 'titre', 'capitaine'],
    'revenu-de-blessure': ['blessure', 'points', 'fidelite'],
    recrue: ['recrue', 'montee', 'essais'],
    'record-selection': ['selection', 'record', 'essais'],
    'deux-souvenirs': ['capitaine', 'fidelite'],
  });
  const [debut, titre] = scene(tous[0]).hommage.souvenirs;
  assert.deepEqual(debut.match, { pour: 26, contre: 19, adversaire: { id: 5, nom: 'Club 5' } });
  assert.deepEqual([debut.saison, titre.detail, titre.match.pour], ['2027-28', 'Championnat', 23]);
  const points = scene(tous[1]).hommage.souvenirs.find(s => s.genre === 'points');
  assert.deepEqual([points.titre, points.detail], ['596 points', 'dont 212 en 2029-30']);
});

test('moment : jamais avant la fin de la saison du club, ni pour une retraite qui peut encore changer', () => {
  for (const f of [k => { k.fini = false; }, k => { k.annoncee = false; }]) {
    const s = scene(avec(0, f));
    assert.ok(s, 'la scène d’adieux habituelle reste');
    assert.equal(s.hommage, undefined);
  }
});

test('fin de saison du club : matchs, tour en cours et barrages possibles', () => {
  const M = require('../native/engine/memoire-joueurs.cjs').factory();
  const f = (id, homeId, awayId, phase = 'league', competitionId = 'prem', week = 1) => ({ id, homeId, awayId, phase, competitionId, week });
  const etat = (fixtures, joues, leagues = { prem: { members: [0, 1, 2, 3], seeds: [1, 2, 3, 0] } }, plus = {}) => ({ club: 0, phase: 'league', history: joues.map(fixtureId => ({ fixtureId })), worldMode: { fixtures, leagues, europe: {}, ...plus } });
  const liste = [f('m1', 0, 1), f('m2', 2, 3)];
  assert.equal(M.saisonFinie(etat(liste, ['m2'])), false, 'un déplacement ou un match reste');
  assert.equal(M.saisonFinie(etat(liste, ['m1'])), false, 'le tour n’est pas complet : qualifiés inconnus');
  assert.equal(M.saisonFinie(etat(liste, ['m1', 'm2'], { prem: { members: [0, 1], seeds: null } })), false, 'qualifiés pas encore fixés');
  assert.equal(M.saisonFinie(etat(liste, ['m1', 'm2'])), true, 'éliminé');
  assert.equal(M.saisonFinie(etat([...liste, f('demi', 0, 1, 'semi', 'prem', 2)], ['m1', 'm2'])), false, 'demi-finale à jouer');
  assert.equal(M.saisonFinie(etat([...liste, f('demi', 0, 1, 'semi', 'prem', 2), f('demi2', 2, 3, 'semi', 'prem', 2)], ['m1', 'm2', 'demi'])), false, 'l’autre demie n’est pas jouée');
  assert.equal(M.saisonFinie(etat([...liste, f('demi', 2, 3, 'semi', 'prem', 2)], ['m1', 'm2'])), true, 'les autres continuent sans lui');
  const elite = { elite: { members: [0, 1, 2, 3], seeds: [1, 2, 3, 0] } }, l = liste.map(x => ({ ...x, competitionId: 'elite' }));
  assert.equal(M.saisonFinie(etat(l, ['m1', 'm2'], elite, { access: null })), false, 'barrage entre divisions pas encore connu');
  assert.equal(M.saisonFinie(etat(l, ['m1', 'm2'], elite, { access: { seeds: [3, 9] } })), true);
  assert.equal(M.saisonFinie({ ...etat(liste, []), phase: 'ended' }), true);
});

test('recrue : seulement une première arrivée sous tes ordres', () => {
  const rachete = avec(2, k => { k.moments = []; k.lignes = [[1, 25, 6, 30], [2, 25, 6, 30], [5, 25, 6, 30], [6, 25, 6, 30]]; k.mouvements = [[2, -1, k.id, 50, 9, 70, 'vente', 4], [5, 1, k.id, 2, 9, 70, 'transfert', null]]; });
  assert.deepEqual(genres(rachete), ['essais', 'fidelite'], 'vendu puis racheté');
  assert.equal(scene(rachete).hommage.plaque, null, 'ses années ont un trou : pas de plaque');
  const enfant = avec(0, k => { k.brassard = false; k.moments = []; k.mouvements = [[4, -1, k.id, 50, 9, 70, 'vente', 4], [5, 1, k.id, 2, 9, 70, 'transfert', null]]; });
  assert.ok(!genres(enfant).includes('recrue'), 'enfant du club revenu');
  assert.ok(!genres(avec(2, k => { k.lignes.unshift([2, 4, 0, 0]); })).includes('recrue'), 'déjà là la saison d’avant');
  // Autour du nouvel an : l'année n'est pas avancée, il parle d'autre chose.
  const hiver = avec(2, k => { k.moments = []; k.lignes = k.lignes.map(l => [l[0], l[1], 0, 0]); k.mouvements[0][3] = 22; });
  assert.deepEqual([genres(hiver), scene(hiver).hommage.mot.sujet], [['recrue', 'fidelite'], 'fidelite']);
});

test('capitaine : désigné par toi, et sur le terrain ; jamais celui que le jeu a déduit', () => {
  assert.ok(!genres(avec(0, k => { k.brassard = false; k.devine = true; })).includes('capitaine'));
  assert.ok(!genres(avec(0, k => { k.lignes.at(-1)[1] = 3; })).includes('capitaine'), 'blessé toute l’année');
});

test('record : encore à lui aujourd’hui, avec son total du jour', () => {
  const s = scene(tous[3]).hommage.souvenirs.find(x => x.genre === 'record');
  assert.deepEqual([s.titre, s.detail], ['Le record du club', '189 matchs']);
  assert.ok(!genres(avec(3, k => { k.autres = [['z', 'Autre', 190, 0, 0, 1, 7]]; })).includes('record'), 'battu depuis');
  assert.ok(!genres(avec(3, k => { k.historiques = { clubs: { 2: { legendes: [], records: { matchs: { id: null, nom: 'X', valeur: 300 } } } } }; })).includes('record'));
});

test('un titre, une blessure ou une prolongation : seulement s’ils sont à lui', () => {
  assert.ok(!genres(avec(0, k => { k.lignes.find(l => l[0] === 6)[1] = 3; })).includes('titre'), 'trois matchs l’année du titre');
  assert.ok(!genres(avec(1, k => { k.faits = [[k.id, 1, 5, 10, 30], [k.id, 2, 5, 40, 30]]; })).includes('blessure'), 'pas rejoué depuis');
  const fidele = avec(4, k => { k.brassard = false; k.faits = [[k.id, 3, 2, 30, 6], [k.id, 3, 3, 30, 8]]; });
  assert.deepEqual([genres(fidele), scene(fidele).hommage.mot.sujet], [['prolongation', 'fidelite'], 'prolongation']);
});

test('plaque : ses vraies années si l’arrivée est connue, sinon celles passées avec toi', () => {
  assert.deepEqual(scene(tous[2]).hommage.plaque, { de: 2028, a: 2032, avecToi: false });
  assert.deepEqual(scene(tous[1]).hommage.plaque, { de: 2026, a: 2031, avecToi: true });
  const legende = avec(1, k => { k.historiques = { clubs: { 2: { records: {}, legendes: [{ id: k.id, nom: 'X', de: 2019, matchs: 90 }] } } }; });
  assert.deepEqual(scene(legende).hommage.plaque, { de: 2019, a: 2031, avecToi: false });
  const revenu = avec(1, k => { k.managerRevenu = true; k.brassard = true; });
  assert.deepEqual([genres(revenu), scene(revenu).hommage.plaque], [['blessure', 'capitaine'], null], 'manager revenu : aucun total commun avancé');
});

test('seuil et nombre : les deux plus forts, la même voix à chaque ouverture', () => {
  const court = avec(4, k => { k.brassard = false; k.lignes = [1, 2, 3, 4].map(n => [n, 9, 0, 0]); });
  assert.ok(scene(court) && scene(court).hommage === undefined);
  assert.equal(H.poids({ avecToi: { matchs: 200, saisons: 1 } }), 0);
  const lignes = [[2, 30, 4, 20], [3, 30, 4, 20], [4, 30, 4, 20]];
  const jouer = forces => {
    const partants = Object.entries(forces).map(([id, matchs]) => ({ id, capitaine: 0, motif: id === 'w' ? 'finContrat' : 'retraite', avecToi: { matchs, essais: 12, points: 60, saisons: 4 } }));
    return H.hommages({ partants, releve: { club: 2, saison: 4, finClub: true, definitives: ['w', 'x', 'y', 'z'], saisons: [], carrieres: partants.map(p => [p.id, lignes]) }, memoire: {}, libelle: s => 2026 + s + '-', nomClub });
  };
  const m = jouer({ w: 200, x: 90, y: 91, z: 92 });
  assert.deepEqual([...m.keys()], ['y', 'z']);
  assert.notEqual(m.get('y').mot.voix, m.get('z').mot.voix);
  assert.deepEqual(jouer({ y: 95, z: 92 }).get('z').mot.voix, m.get('z').mot.voix, 'un match de plus pour l’autre ne change pas sa voix');
  // Une scène de plus dans le passé : voix suivante, même après une année sans départ.
  assert.notEqual(scene(tous[1]).hommage.mot.voix, scene(avec(1, k => { k.anciens = 2; })).hommage.mot.voix);
});

test('mots : toutes les voix parlent de tout, aucun trou, rien qui contredise la scène', () => {
  const textes = f => typeof f === 'string' ? f : f.t;
  const phrases = H.VOIX.flatMap(v => Object.values(H.TEXTES.voix[v]).flat().map(textes));
  for (const voix of H.VOIX) {
    assert.deepEqual(Object.keys(H.TEXTES.voix[voix]).filter(g => g !== 'fin').sort(), [...H.PAROLE].sort(), voix);
    assert.equal(H.TEXTES.voix[voix].fin.length, 4, voix);
  }
  assert.equal(new Set(phrases).size, phrases.length, 'aucune phrase en double');
  for (const p of [...phrases, ...H.TEXTES.ouverture.flat()]) {
    assert.ok(p.length <= 150, p);
    assert.doesNotMatch(p, /'|\.\.\.| [!?;:](?! )|fictif/u, p);
    assert.match(p, /[.!?]$/u, p);
  }
  const fins = new Set();
  for (let tour = 0; tour < 20; tour++) for (const k of tous) for (const joue of [true, false]) {
    const m = H.mot(scene(k).hommage.souvenirs, { avecToi: { matchs: 99 } }, tour, joue);
    for (const p of m.phrases) assert.doesNotMatch(p, /[{}]|undefined|null/u, p);
    if (!joue) assert.doesNotMatch(m.phrases[1], /tribunes/u);
    if (m.sujet === 'capitaine') assert.doesNotMatch(m.phrases[1], /discours/u);
    if (joue && k === tous[1]) fins.add(m.phrases[1]);
  }
  assert.equal(fins.size, 20);
  assert.deepEqual(scene(tous[2]), scene(tous[2]), 'même scène rouverte : même mot');
  const anonyme = scene(tous[0], { nomClub: () => null }).hommage.mot;
  assert.notEqual(anonyme.sujet, 'debut');
});
