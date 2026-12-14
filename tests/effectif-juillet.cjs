'use strict';
// Alerte « Effectif au 1er juillet » (décision de Léo du 14/12/2026, maquette A') :
//   1. règle pure (effectif-juillet.cjs + effectif-juillet.json) : paliers, départs, retraites, arrivées, jeunes prêts,
//      repères de poste (trou / juste / couvert, seuils en données) ;
//   2. arrêt de « Continuer » (continuer.cjs) : un arrêt dédié au passage de chaque palier, jamais sans trou, une fois
//      par palier, rien rangé dans l'arrêt d'info du jour, ignoré en Express ;
//   3. carrière Monde réelle : la lecture dans la VM est seule en lecture (empreinte de la carrière inchangée), hors
//      fenêtre elle est nulle, et la retraite qu'elle annonce est celle que la bascule applique (rollDevelopmentYear).
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { test } = require('node:test');
const EJ = require('../native/engine/effectif-juillet.cjs');
const C = require('../native/engine/continuer.cjs');

const j = (id, pos, nums, extra = {}) => ({ id, nom: id.toUpperCase(), pos, age: 27, nums, note: 70, fin: 5, motif: null, nego: false, ...extra });
const donnees = (joueurs, arrivees = [], espoirs = [], jours = 42) => ({ jours, bascule: '2027-07-01', saison: 1, joueurs, arrivees, espoirs });

test('Paliers : 6 puis 2 semaines avant le 1er juillet ; l’alerte est due tant qu’un palier échu n’a pas été vu', () => {
  assert.equal(EJ.joursAvant('2027-05-20'), 42);
  assert.equal(EJ.joursAvant('2027-07-01'), 0);
  assert.equal(EJ.joursAvant('2027-07-02'), 365, 'après le 1er juillet : la bascule suivante');
  assert.deepEqual(EJ.REGLES.paliers, [42, 14], 'paliers en données');
  assert.equal(EJ.du({ jours: 43, vus: [] }), null, 'trop tôt');
  assert.equal(EJ.du({ jours: 42, vus: [] }), 42);
  assert.equal(EJ.du({ jours: 30, vus: [] }), 42, 'palier manqué (« +1 j », partie fermée) : toujours dû');
  assert.equal(EJ.du({ jours: 30, vus: [42] }), null, 'vu : plus dû jusqu’au rappel');
  assert.equal(EJ.du({ jours: 14, vus: [42] }), 14, 'rappel');
  assert.equal(EJ.du({ jours: 3, vus: [42, 14] }), null);
  assert.equal(EJ.du({ jours: 14, vus: [] }), 14, 'aucun des deux vu : une seule alerte, au palier le plus proche');
  assert.equal(EJ.du(null), null);
  // La marque (S.alerteEffectif) écrite par le worker : tous les paliers échus jusqu'à celui montré sont vus ; nouvelle saison : zéro.
  const S = { season: 1 };
  new Function('S', 'return ' + EJ.marquerVM(14))(S);
  assert.deepEqual(S.alerteEffectif.vus.sort((a, b) => a - b), [14, 42], 'rappel montré : le palier de 6 semaines, resté dû, est vu avec lui (une seule alerte)');
  const T = { season: 1 };
  new Function('S', 'return ' + EJ.marquerVM(42))(T);
  assert.deepEqual(T.alerteEffectif, { saison: 1, vus: [42] }, 'palier de 6 semaines montré : lui seul est vu, le rappel reste dû');
  S.season = 2;
  new Function('S', 'return ' + EJ.marquerVM(42))(S);
  assert.equal(S.alerteEffectif.saison, 2, 'nouvelle saison : repart de zéro');
});

test('Projection : départs, retraites, ventes, arrivées, jeunes prêts, repères par poste', () => {
  const tal = (id, extra) => j(id, 'Talonneur', [2], extra);
  const pil = (id, extra) => j(id, 'Pilier gauche', [1, 3], extra);
  const joueurs = [
    tal('t1', { motif: 'retraite' }), tal('t2', { motif: 'fin' }),                       // talonneur : plus personne
    pil('p1'), pil('p2', { motif: 'vente' }), pil('p3', { motif: 'fin' }),                // pilier : 1 reste (juste)
    j('c1', 'Centre', [12, 13]), j('c2', 'Centre', [12, 13]), j('c3', 'Centre', [12, 13]), j('c5', 'Centre', [12, 13]), j('c4', 'Centre', [12, 13], { motif: 'fin' }), // centres couverts
    j('d1', 'Demi de mêlée', [9], { motif: 'fin' })                                       // demi de mêlée : plus personne
  ];
  const arrivees = [j('a1', 'Demi de mêlée', [9])];
  const espoirs = [j('e1', 'Talonneur', [2], { age: 19, note: 62 }), j('e2', 'Ailier', [11], { age: 19 })];
  const r = EJ.projeter(donnees(joueurs, arrivees, espoirs));
  const poste = id => r.postes.find(p => p.id === id);
  // Talonneur : aucun pro ne reste, mais le jeune prêt couvre la place (« espoir prêt » du Planificateur) : juste.
  assert.equal(poste('talonneur').couverture, 1);
  assert.equal(poste('talonneur').repere, 'juste');
  assert.deepEqual(poste('talonneur').partent.map(x => x.motif), ['retraite', 'fin']);
  assert.deepEqual(poste('talonneur').jeunes, ['e1']);
  // Demi de mêlée : le joueur en fin de contrat part, l'arrivée conclue le remplace : juste.
  assert.equal(poste('demi-de-melee').repere, 'juste');
  assert.deepEqual(poste('demi-de-melee').arrivent, ['a1']);
  // Arrière : personne du tout : trou, avec le nombre de places à trouver.
  assert.equal(poste('arriere').repere, 'trou');
  assert.equal(poste('arriere').manque, 1);
  assert.equal(poste('pilier-gauche').repere, 'juste');
  assert.equal(poste('centre').repere, 'couvert');
  assert.equal(poste('centre').aujourdhui, 5);
  assert.equal(poste('centre').couverture, 4);
  // Total des professionnels : les jeunes du centre n'y sont pas comptés.
  assert.deepEqual(r.total, { aujourdhui: 11, juillet: 5 + 1 });
  assert.equal(r.partants.length, 6);
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source]), [['a1', 'transfert']], 'les jeunes du centre ne sont pas des arrivants du total');
  assert.ok(r.trous >= 1 && r.justes >= 1);
  // Trous d'abord, puis justes ; les postes couverts ne sont pas montrés ; au plus maxBandes bandes.
  assert.ok(r.bandes.length <= EJ.REGLES.maxBandes);
  assert.equal(r.bandes[0].repere, 'trou');
  assert.ok(r.bandes.every(b => b.repere !== 'couvert'));
  // Seuils en données : un jeune moins bien classé que trois fois les maillots reste sur le banc du centre.
  const peu = EJ.projeter(donnees([], [], [j('e', 'Arrière', [15])]));
  assert.equal(peu.postes.find(p => p.id === 'arriere').jeunes.length, 1);
  const regles = { ...EJ.REGLES, trouSous: 2, couvertDes: 3 };
  assert.equal(EJ.projeter(donnees([j('x', 'Arrière', [15])]), regles).postes.find(p => p.id === 'arriere').repere, 'trou', 'un seul arrière sous un seuil de 2');
  assert.equal(EJ.projeter(donnees([j('x', 'Arrière', [15])])).postes.find(p => p.id === 'arriere').repere, 'juste');
});

const base = { today: '2027-05-19', matchReady: false, canAdvance: true, ended: false, live: false, meeting: null, press: false, pressIds: [],
  sceneActive: null, sceneIds: [], serial: 3, inbox: [], national: [], nationalTitles: {}, fixtures: 'f', next: { date: '2027-05-29', opponent: 'Rivaux' },
  starters: ['t1'], injured: [], names: {}, tired: [], squad: 't1,r1', window: null, preseason: false,
  round: 25, season: 1, leagueId: 'champ', phases: { champ: { phase: 'league', champion: null } }, longInjured: [], injuryWeeks: {}, missions: [] };
const avecTrou = (jours, vus = []) => ({ juillet: { ...donnees([j('p1', 'Pilier gauche', [1], { motif: 'fin' })], [], [], jours), vus } });
const sansTrou = jours => ({ juillet: donnees(['PG:1', 'PG:2', 'T:1', 'T:2', 'PD:1', 'PD:2', 'N8:1', 'N8:2', 'DM:1', 'DM:2', 'DO:1', 'DO:2', 'AR:1', 'AR:2']
  .map((c, i) => j('x' + i, 'x', [[1, 1, 2, 2, 3, 3, 8, 8, 9, 9, 10, 10, 15, 15][i]])).concat([4, 5, 4, 5, 4, 5, 4, 5, 6, 7, 6, 7, 6, 7, 6, 7, 12, 13, 12, 13, 12, 13, 12, 13, 11, 14, 11, 14, 11, 14, 11, 14].map((n, i) => j('y' + i, 'y', [n]))), [], [], jours) });
const opts = (extra = {}) => C.validate({ fromDate: '2027-05-01', stops: { ...extra } });

test('Projection : un joueur prêté revient à la bascule, hors du total d’aujourd’hui', () => {
  const pret = j('x1', 'Arrière', [15], { pret: true });
  const fini = j('x2', 'Arrière', [15], { pret: true, motif: 'fin' });
  const r = EJ.projeter(donnees([j('c1', 'Centre', [12, 13]), pret, fini]));
  assert.deepEqual(r.total, { aujourdhui: 1, juillet: 2 }, 'le prêté est de retour (+1), celui dont le contrat finit ne revient pas');
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source]), [['x1', 'pret']]);
  assert.equal(r.postes.find(p => p.id === 'arriere').couverture, 1);
  assert.deepEqual(r.partants.map(x => x.id), [], 'le prêté dont le contrat finit n’est pas un départ de l’effectif d’aujourd’hui');
});

test('Arrêt : un arrêt dédié au passage du palier, seulement avec un trou, une fois par palier', () => {
  assert.equal(C.ARRETS.types.effectif_juillet.label, 'Effectif au 1er juillet');
  const veille = { ...base, ...avecTrou(43) }, jour = { ...base, today: '2027-05-20', ...avecTrou(42) };
  const r = C.arrets(veille, jour, opts());
  assert.equal(r.stop.kind, 'info');
  assert.equal(r.stop.type, 'effectif_juillet');
  assert.equal(r.stop.label, 'Effectif au 1er juillet');
  assert.equal(r.stop.detail, '1 → 0 joueurs');
  assert.equal(r.stop.palier, 42);
  assert.equal(r.stop.projection.trous, 11, 'aucun joueur ne reste : tous les postes en trou');
  assert.equal(r.stop.ecran, undefined, 'aucun écran imposé à l’arrivée');
  assert.deepEqual(r.queue, []);
  // Une fois par palier : une fois montrée (marque posée par le worker), le lendemain, rien.
  assert.equal(C.arrets(jour, { ...base, today: '2027-05-21', ...avecTrou(41, [42]) }, opts()).stop, null);
  // Pas montrée (arrêt resté en file puis perdu, partie fermée, « +1 j » qui saute le 20/05) : elle reste due, sans boucle
  // dès qu'elle est montrée. Même sans passage de palier entre les deux jours.
  assert.equal(C.arrets({ ...base, today: '2027-05-21', ...avecTrou(41) }, { ...base, today: '2027-05-22', ...avecTrou(40) }, opts()).stop.palier, 42, '« +1 j » sur le 20/05 : l’alerte vient au premier Continuer');
  // Rappel à 2 semaines : seulement s'il reste un trou.
  const rappel = C.arrets({ ...base, today: '2027-06-16', ...avecTrou(15, [42]) }, { ...base, today: '2027-06-17', ...avecTrou(14, [42]) }, opts());
  assert.equal(rappel.stop.type, 'effectif_juillet');
  assert.equal(rappel.stop.palier, 14);
  assert.equal(C.arrets({ ...base, today: '2027-06-16', ...sansTrou(15) }, { ...base, today: '2027-06-17', ...sansTrou(14) }, opts()).stop, null, 'aucun trou : rien ne s’affiche (et rien n’est marqué vu)');
  assert.equal(C.arrets(veille, { ...jour, ...sansTrou(42) }, opts()).stop, null, 'aucun trou au premier palier : rien');
  // Hors fenêtre (lecture nulle) et signal absent (anciennes données) : aucun arrêt.
  assert.equal(C.arrets(veille, { ...jour, juillet: null }, opts()).stop, null);
  const { juillet, ...sansSignal } = jour;
  assert.equal(C.arrets(veille, sansSignal, opts()).stop, null);
});

test('Arrêt : à part de l’arrêt d’info du jour, ignoré en Express', () => {
  const veille = { ...base, ...avecTrou(43) };
  const rencontre = { id: 'champ:1', opponent: 'Rivaux', home: true, competitionId: 'champ', phase: 'league', sheet: 23, sheetInjured: 0, form: '', rank: null, ownRank: null };
  const jour = { ...base, today: '2027-05-20', ...avecTrou(42), veille: rencontre };
  const r = C.arrets(veille, jour, opts());
  assert.equal(r.stop.type, 'effectif_juillet', 'l’effectif d’abord');
  assert.deepEqual(r.queue.map(x => x.type), ['veille'], 'puis l’arrêt d’info du jour, sans mélange');
  assert.equal(C.arrets(veille, { ...base, today: '2027-05-20', ...avecTrou(42) }, opts({ rythme: 'express' })).stop, null, 'Express : aucun arrêt facultatif');
  assert.equal(C.arrets(veille, { ...base, today: '2027-05-20', ...avecTrou(42) }, opts({ ignorer: ['info'] })).stop, null);
});

test('Monde : lecture dans la VM, en lecture seule, retraite annoncée = retraite appliquée à la bascule', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    M.creer(jeu, 29);
    const empreinte = () => crypto.createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex');
    // Hors fenêtre : rien lu.
    assert.equal(jeu.bridge.vm.run(`JSON.stringify(${EJ.appelVM('S', "'2026-12-01'")})`), 'null');
    const avant = empreinte();
    const lu = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${EJ.appelVM('S', "'2027-05-20'")})`));
    assert.equal(empreinte(), avant, 'lecture seule : la carrière n’a pas bougé');
    assert.equal(lu.jours, 42);
    assert.equal(lu.bascule, '2027-07-01');
    assert.ok(lu.joueurs.length >= 30, 'effectif du club joué');
    assert.ok(lu.joueurs.every(x => Array.isArray(x.nums)), 'postes tenus (Confirmé ou Naturel) lus');
    assert.ok(lu.espoirs.length > 0 && lu.espoirs.every(x => x.age >= EJ.REGLES.ageEspoir), 'jeunes du centre : 19 ans à la saison suivante');
    const proj = EJ.projeter(lu);
    assert.equal(proj.total.aujourdhui, lu.joueurs.length);
    // Vrais polyvalents (Confirmé à plusieurs postes) : un départ figure dans plusieurs postes mais une seule fois dans les départs ;
    // total d'aujourd'hui − départs + arrivants = total de juillet, sur la vraie carrière.
    assert.equal(new Set(proj.partants.map(x => x.id)).size, proj.partants.length, 'chaque départ une seule fois');
    const parPoste = proj.postes.flatMap(q => q.partent.map(x => x.id));
    assert.ok(parPoste.every(id => proj.partants.some(x => x.id === id)), 'tout départ de poste est un départ réel');
    assert.equal(proj.total.juillet, proj.total.aujourdhui - proj.partants.length + proj.arrivants.length);
    // Fins de contrat : contractEnd <= saison, hors prolongation en négociation.
    const fins = lu.joueurs.filter(x => x.motif === 'fin').map(x => x.id).sort();
    const attendu = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(club().players.filter(p=>p.contractEnd<=S.season&&!(p.renewal&&p.renewal.negotiation&&p.renewal.negotiation.status==='counter')&&!(p.dev&&p.age+1>=p.dev.retireAge)).map(p=>String(p.id)).sort())`));
    assert.deepEqual(fins, attendu);
    // Retraites : celles que la lecture annonce sont celles que la bascule applique (rollDevelopmentYear).
    const retraites = lu.joueurs.filter(x => x.motif === 'retraite').map(x => x.id).sort();
    // Un joueur de plus de 33 ans sous contrat plus long, à un an de la retraite : la lecture doit le voir.
    jeu.bridge.vm.run(`(function(){const p=club().players.find(x=>x.contractEnd>S.season+1&&x.dev);p.dev.retireAge=p.age+1;p.contractEnd=S.season+3;globalThis.__retraite=String(p.id);})()`);
    const forcee = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${EJ.appelVM('S', "'2027-05-20'")})`));
    const id = jeu.bridge.vm.run('globalThis.__retraite');
    assert.equal(forcee.joueurs.find(x => x.id === id).motif, 'retraite', 'sous contrat jusqu’en S+3, mais retraite à la bascule : la lecture la voit');
    const prevus = forcee.joueurs.filter(x => x.motif === 'retraite').map(x => x.id).sort();
    const reels = JSON.parse(jeu.bridge.vm.run(`(function(){const ids=club().players.map(p=>String(p.id));rollDevelopmentYear();const restants=new Set(club().players.map(p=>String(p.id)));return JSON.stringify(ids.filter(i=>!restants.has(i)).sort());})()`));
    assert.deepEqual(prevus, reels, 'retraites annoncées = retraites appliquées à la bascule');
    assert.ok(reels.includes(id));
    assert.ok(retraites.length >= 0);
  } finally { jeu.fermer(); }
});

test('Monde : carrière rechargée, signaux réels : l’arrêt sort au passage du palier, Express et « info » ignorés le taisent', () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const M = require('./helpers/carriere-monde.cjs');
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-recharge-'));
  const ouvrir = () => M.ouvrir({ dataDir, deferredCommits: true, testVm: true, mandatoryPress: false });
  try {
    // Carrière créée, un trou posé (les joueurs qui tiennent l'arrière finissent leur contrat), enregistrée puis fermée.
    let jeu = ouvrir();
    try {
      jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
      jeu.bridge.vm.run(`(function(){const c=S.clubs[S.club],tient=p=>CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p))[14]>=3;for(const p of c.players.filter(tient))p.contractEnd=S.season;S.development.academy=S.development.academy.filter(p=>!tient(p));})()`);
      jeu.call('save');
    } finally { jeu.bridge.close(); }
    // Rechargée : une sauvegarde sans la moindre trace de l'alerte (rien n'est écrit dans la carrière) s'ouvre et l'arrêt sort.
    jeu = ouvrir();
    try {
      const info = JSON.parse(JSON.stringify(jeu.bridge.vm.run('({day:S.worldMode.day,today:CDWorldCareer.calendarToday(S)})')));
      const aujourdhui = Date.parse(info.today) / 86400000;
      const signal = iso => { jeu.bridge.vm.run(`S.worldMode.day=${info.day + (Date.parse(iso) / 86400000 - aujourdhui)}`); return JSON.parse(JSON.stringify(jeu.bridge.vm.run(C.SIGNAL_SOURCE))); };
      const [hier, jour, lendemain] = [signal('2027-05-19'), signal('2027-05-20'), signal('2027-05-21')];
      assert.equal(hier.juillet, null, 'la veille du palier (43 jours) : encore hors fenêtre');
            const opts = (extra = {}) => C.validate({ fromDate: '2027-05-19', stops: { ...extra } });
      const r = C.arrets(hier, jour, opts());
      assert.equal(r.stop.type, 'effectif_juillet');
      assert.equal(r.stop.palier, 42);
      assert.ok(r.stop.projection.bandes.some(b => b.id === 'arriere' && b.repere === 'trou'), 'trou à l’arrière');
      assert.equal(C.arrets(jour, lendemain, opts()).stop.palier, 42, 'pas montrée (rien de marqué) : toujours due le lendemain');
      jeu.bridge.vm.run(EJ.marquerVM(42));
      assert.deepEqual(JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif'))), { saison: 1, vus: [42] });
      // La date de la carrière est rendue avant l'enregistrement (les jours de la sonde sont fictifs).
      jeu.bridge.vm.run(`S.worldMode.day=${info.day}`);
      jeu.call('save');
      assert.equal(C.arrets(hier, jour, opts({ rythme: 'express' })).stop, null, 'Express : aucun arrêt facultatif, celui-ci compris');
      assert.equal(C.arrets(hier, jour, opts({ ignorer: ['info'] })).stop, null, 'arrêts d’info ignorés : aucun arrêt');
      assert.equal(signal('2027-05-18').juillet, null, 'plus de 6 semaines avant : lecture nulle');
    } finally { jeu.fermer(); }
    // Carrière rechargée APRÈS l'arrêt montré : la marque est enregistrée avec la carrière, l'alerte ne revient pas avant le
    // rappel ; elle reviendrait si elle n'avait pas été montrée.
    jeu = ouvrir();
    try {
      assert.deepEqual(JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif'))), { saison: 1, vus: [42] }, 'marque enregistrée avec la carrière');
      const info = JSON.parse(JSON.stringify(jeu.bridge.vm.run('({day:S.worldMode.day,today:CDWorldCareer.calendarToday(S)})')));
      const aujourdhui = Date.parse(info.today) / 86400000;
      const signal = iso => { jeu.bridge.vm.run(`S.worldMode.day=${info.day + (Date.parse(iso) / 86400000 - aujourdhui)}`); return JSON.parse(JSON.stringify(jeu.bridge.vm.run(C.SIGNAL_SOURCE))); };
      const opts = (extra = {}) => C.validate({ fromDate: '2027-05-20', stops: { ...extra } });
      assert.equal(C.arrets(signal('2027-05-20'), signal('2027-05-21'), opts()).stop, null, 'rechargée, déjà montrée : pas de second arrêt');
      assert.equal(C.arrets(signal('2027-06-16'), signal('2027-06-17'), opts()).stop.palier, 14, 'rappel à 2 semaines tant que le trou reste');
    } finally { jeu.fermer(); }
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
});

test('Nombres : chaque mouvement compté une fois, total d’aujourd’hui − départs + arrivants = total de juillet (prêtés compris)', () => {
  const joueurs = [];
  for (let i = 0; i < 30; i++) joueurs.push(j('p' + i, 'Centre', [12, 13], { motif: i < 12 ? ['fin', 'retraite', 'vente', 'libre'][i % 4] : null }));
  joueurs.push(j('l1', 'Arrière', [15], { pret: true }), j('l2', 'Arrière', [15], { pret: true, motif: 'fin' }), j('l3', 'Arrière', [15], { pret: true, motif: 'retraite' }));
  const arrivees = [j('a1', 'Ailier', [11, 14]), j('a2', 'Ailier', [11, 14])];
  const r = EJ.projeter(donnees(joueurs, arrivees));
  assert.equal(r.total.aujourdhui, 30, 'les prêtés ne sont pas dans l’effectif d’aujourd’hui');
  assert.equal(r.partants.length, 12, 'un prêté en fin de contrat ou à la retraite n’est pas un départ de l’effectif d’aujourd’hui');
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source]), [['a1', 'transfert'], ['a2', 'transfert'], ['l1', 'pret']]);
  assert.equal(r.total.juillet, r.total.aujourdhui - r.partants.length + r.arrivants.length, 'le total se vérifie : 30 − 12 + 3');
  assert.equal(r.total.juillet, 21);
  assert.deepEqual([...new Set(r.partants.map(x => x.motif))].sort(), ['fin', 'libre', 'retraite', 'vente'], 'pré-contrat = parti libre, jamais « vendu »');
});

test('Départ conclu : « vente » pour un accord de vente, « libre » pour un pré-contrat signé avec un autre club', () => {
  const club = { players: [{ id: 'v', name: 'V', pos: 'Centre', age: 27, rating: 70, contractEnd: 5 }, { id: 'f', name: 'F', pos: 'Centre', age: 27, rating: 70, contractEnd: 5 }, { id: 'k', name: 'K', pos: 'Centre', age: 27, rating: 70, contractEnd: 5 }] };
  const deps = { mouvements: () => [{ playerId: 'v', de: 0, vers: 9, type: 'vente' }, { playerId: 'f', de: 0, vers: 9, type: 'precontrat' }], niveaux: () => [], tous: () => null };
  const lu = EJ.lire({ clubs: [club], club: 0, season: 1, phase: 'league' }, '2027-05-20', EJ.REGLES, deps);
  const motif = id => lu.joueurs.find(x => x.id === id).motif;
  assert.equal(motif('v'), 'vente');
  assert.equal(motif('f'), 'libre');
  assert.equal(motif('k'), null);
});

test('Confirmation de l’interface : stops.alerteVue accepte un palier connu et lui seul', () => {
  assert.equal(C.validate({ fromDate: '2027-05-20', stops: { alerteVue: 42 } }).alerteVue, 42);
  assert.equal(C.validate({ fromDate: '2027-05-20', stops: { alerteVue: 14, rythme: 'express' } }).alerteVue, 14);
  assert.equal(C.validate({ fromDate: '2027-05-20' }).alerteVue, undefined);
  assert.throws(() => C.validate({ fromDate: '2027-05-20', stops: { alerteVue: 7 } }), /invalides/);
  assert.throws(() => C.validate({ fromDate: '2027-05-20', stops: { alerteVue: '42' } }), /invalides/);
});

test('Sélectionneur seul (aucun club) ou saison finie : aucune lecture, donc aucun arrêt', () => {
  const deps = { mouvements: () => [], niveaux: () => [], tous: () => null };
  const cfg = EJ.REGLES;
  assert.equal(EJ.lire({ clubs: [], club: null, season: 1, phase: 'league' }, '2027-05-20', cfg, deps), null, 'pas de club géré');
  assert.equal(EJ.lire({ clubs: [{ players: [] }], club: 0, season: 1, phase: 'ended' }, '2027-05-20', cfg, deps), null, 'saison finie');
  assert.equal(EJ.lire({ clubs: [{ players: [] }], club: 0, season: 1, phase: 'league' }, '2027-05-01', cfg, deps), null, 'plus de 6 semaines avant');
  assert.notEqual(EJ.lire({ clubs: [{ players: [] }], club: 0, season: 1, phase: 'league' }, '2027-05-20', cfg, deps), null);
});
