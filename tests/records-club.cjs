'use strict';
// Écran Club > Histoire > Records (07/12/2026) : données du moteur (`model.recordsClub`, docs/records-club-contrat.md).
//  1. assemblage pur (records-club.cjs) : records d'avant carrière, cumul d'un ancien recordman du jeu, joueur actuel
//     parti de ses seuls chiffres, records de saison, équipe, « qui s'en approche », inconnues à null ;
//  2. records-historiques.json : forme attendue, aucune URL ;
//  3. carrière Monde : le modèle porte les records ; le relevé ne touche ni l'état ni la graine ; sélectionneur sans club :
//     records d'avant carrière seuls.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const records = require('../native/engine/records-club.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-records-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
const parId = m => Object.fromEntries(m.records.map(r => [r.id, r]));
const ORDRE = ['matchs', 'essais', 'points', 'pointsSaison', 'essaisSaison', 'largeVictoire', 'affluence', 'pointsMarques', 'victoires', 'moinsEncaisses', 'affluenceMoyenne'];

test('assemblage : avant carrière, cumul, records de saison, équipe, qui s’en approche', () => {
  const historiques = { version: 1, clubs: { 7: {
    records: {
      matchs: null,
      points: { id: 'h1', nom: 'Ancien RECORDMAN', poste: 'Ouvreur', annees: '2010-', valeur: 1000 },
      essais: { id: null, nom: 'Vieil AILIER', poste: 'Ailier', annees: '1980-1992', valeur: 90 },
      victoire: { pour: 60, contre: 3, adversaireId: 4, saison: 2011 },
      affluence: { valeur: 9000, saison: 1990 },
    },
    legendes: [{ id: 'p2', nom: 'Autre LÉGENDE', nationalite: 'FRA', poste: null, de: 2015, a: null, matchs: 150, essais: null, points: 900 }],
  } }, selections: {} };
  const releve = {
    type: 'club', club: 7, saison: 3, termine: false,
    effectif: [['h1', 'Recordman'], ['p2', 'Légende'], ['p3', 'Jeune'], ['p4', 'Inconnu']],
    totaux: [['h1', 'Recordman', 40, 3, 50, 1, 3], ['p2', 'Légende', 60, 10, 200, 1, 3], ['p3', 'Jeune', 70, 12, 30, 1, 3],
      ['p4', 'Inconnu', 5, 1, null, 3, 3], ['p5', 'Parti', 80, 2, 5, 1, 2]],
    saisons: [
      { saison: 1, enCours: false, matchs: 26, victoires: 18, pour: 640, contre: 400, affluenceMoyenne: 8000, affluenceMax: 9500, largeVictoire: { pour: 50, contre: 0, adversaire: 5 }, points: ['p2', 'Légende', 120], essais: ['p3', 'Jeune', 9] },
      { saison: 2, enCours: false, matchs: 26, victoires: 20, pour: 700, contre: 380, affluenceMoyenne: 8200, affluenceMax: 8800, largeVictoire: { pour: 70, contre: 7, adversaire: 6 }, points: ['p2', 'Légende', 60], essais: ['p3', 'Jeune', 3] },
      { saison: 3, enCours: true, matchs: 10, victoires: 9, pour: 300, contre: 100, affluenceMoyenne: 9900, affluenceMax: 9900, largeVictoire: null, points: ['h1', 'Recordman', 100], essais: ['p3', 'Jeune', 12] },
    ],
  };
  const noms = { 4: 'Club Quatre', 5: 'Club Cinq', 6: 'Club Six' };
  const m = records.build({ releve, historiques, nomClub: id => noms[id] ?? null });
  assert.equal(m.type, 'club');
  assert.equal(m.saison, '2028-29');
  assert.deepEqual(m.records.map(r => r.id), ORDRE);
  const r = parId(m);

  // Matchs : aucun record connu avant ; le meilleur total de carrière (joueur parti compris), légende cumulée d'abord.
  assert.equal(r.matchs.arrivee, null);
  assert.deepEqual([r.matchs.aujourdhui.id, r.matchs.aujourdhui.valeur, r.matchs.etat, r.matchs.tombe], ['p2', 210, 'avant', false], 'sa marque d’avant la carrière : gris');
  assert.equal(r.matchs.aujourdhui.periode, '2015-', 'période : début connu de la légende, encore en cours');
  assert.deepEqual([r.matchs.approche.id, r.matchs.approche.valeur, r.matchs.approche.ecart], ['p3', 70, 140]);

  // Points : le recordman d'avant cumule (1050) mais la légende cumulée le dépasse (1100) ; il s'en approche.
  assert.deepEqual([r.points.arrivee.nom, r.points.arrivee.valeur, r.points.arrivee.periode], ['Ancien RECORDMAN', 1000, '2010-']);
  assert.deepEqual([r.points.aujourdhui.id, r.points.aujourdhui.valeur], ['p2', 1100]);
  assert.equal(r.points.tombe, true);
  assert.deepEqual([r.points.approche.id, r.points.approche.valeur, r.points.approche.ecart, r.points.approche.aPortee], ['h1', 1050, 50, true]);

  // Essais : recordman sans identifiant, jamais rattrapé (joueurs partis de leurs seuls chiffres) : gris.
  assert.deepEqual([r.essais.aujourdhui.nom, r.essais.aujourdhui.valeur, r.essais.etat, r.essais.tombe], ['Vieil AILIER', 90, 'avant', false]);
  assert.deepEqual([r.essais.approche.id, r.essais.approche.valeur, r.essais.approche.aPortee], ['p3', 12, false]);

  // Saisons : record battu strictement ; la saison en cours s'en approche (ou le détient).
  assert.deepEqual([r.pointsSaison.arrivee, r.pointsSaison.aujourdhui.id, r.pointsSaison.aujourdhui.valeur, r.pointsSaison.aujourdhui.periode], [null, 'p2', 120, '2026-27']);
  assert.deepEqual([r.pointsSaison.approche.id, r.pointsSaison.approche.valeur, r.pointsSaison.approche.ecart], ['h1', 100, 20]);
  assert.deepEqual([r.essaisSaison.aujourdhui.valeur, r.essaisSaison.aujourdhui.periode, r.essaisSaison.approche], [12, '2028-29', null]);

  // Équipe.
  assert.deepEqual([r.largeVictoire.arrivee.pour, r.largeVictoire.arrivee.contre, r.largeVictoire.arrivee.periode, r.largeVictoire.arrivee.adversaire], [60, 3, '2011', { id: 4, nom: 'Club Quatre' }]);
  assert.deepEqual([r.largeVictoire.aujourdhui.pour, r.largeVictoire.aujourdhui.contre, r.largeVictoire.aujourdhui.adversaire.nom, r.largeVictoire.tombe], [70, 7, 'Club Six', true]);
  assert.deepEqual([r.affluence.arrivee.valeur, r.affluence.aujourdhui.valeur, r.affluence.aujourdhui.periode], [9000, 9900, '2028-29']);
  assert.deepEqual([r.pointsMarques.aujourdhui.valeur, r.pointsMarques.approche.valeur, r.pointsMarques.approche.ecart], [700, 300, 400]);
  assert.deepEqual([r.victoires.aujourdhui.valeur, r.victoires.approche.valeur], [20, 9]);
  assert.deepEqual([r.moinsEncaisses.aujourdhui.valeur, r.moinsEncaisses.aujourdhui.periode, r.moinsEncaisses.approche], [380, '2027-28', null], 'saison en cours exclue');
  assert.deepEqual([r.affluenceMoyenne.aujourdhui.valeur, r.affluenceMoyenne.approche], [8200, null]);
  assert.deepEqual(m.compteurs, { tombes: 3, aPortee: 2 });

  // Saison close : moins encaissés et affluence moyenne la comptent.
  const close = parId(records.build({ releve: { ...releve, termine: true }, historiques }));
  assert.deepEqual([close.moinsEncaisses.aujourdhui.valeur, close.affluenceMoyenne.aujourdhui.valeur], [100, 9900]);

  // Rien connu : tout à null, rien d'inventé.
  const vide = records.build({ releve: { type: 'club', club: 8, saison: 1, termine: false, effectif: [['x', 'X']], totaux: [], saisons: [] }, historiques });
  assert.ok(vide.records.every(l => l.arrivee === null && l.aujourdhui === null && l.etat === null && l.approche === null));
  assert.deepEqual(vide.compteurs, { tombes: 0, aPortee: 0 });
  assert.equal(records.build({ releve: null }), null);
});

// Joueurs connus avant la carrière : vétéran sans record de matchs vérifié, recordman daté, légende sans année.
const anciens = () => ({ version: 1, clubs: { 7: {
  records: { matchs: null, essais: null, points: { id: 'h1', nom: 'Ancien MARQUEUR', poste: null, annees: '2017-', valeur: 1000 }, victoire: null, affluence: null },
  legendes: [
    { id: 'v1', nom: 'Vieux VETERAN', de: null, a: null, matchs: 287, essais: null, points: null },
    { id: 'h1', nom: 'Ancien MARQUEUR', de: null, a: null, matchs: null, essais: null, points: 1000 },
  ],
} }, selections: {} });
const apres = totaux => parId(records.build({ historiques: anciens(), releve: { type: 'club', club: 7, saison: 1, termine: false,
  effectif: [['v1', 'Vétéran'], ['h1', 'Marqueur'], ['j1', 'Jeune']], totaux, saisons: [] } }));

test('période : part de la vraie année connue, jamais de l’année de la carrière', () => {
  const r = apres([['v1', 'Vétéran', 2, 1, 0, 1, 1], ['h1', 'Marqueur', 2, 0, 12, 1, 1], ['j1', 'Jeune', 2, 1, 5, 1, 1]]);
  assert.equal(r.points.aujourdhui.periode, '2017-', 'année du record d’avant carrière');
  assert.equal(r.matchs.aujourdhui.periode, null, 'vétéran sans année d’arrivée connue : rien');
  assert.equal(r.essais.aujourdhui.periode, null, 'idem pour ses essais');
  const neuf = apres([['j1', 'Jeune', 2, 3, 5, 1, 1]]);
  assert.equal(neuf.essais.aujourdhui.periode, '2026-', 'joueur de la carrière : première saison jouée');
});

test('période : fermée dès le départ, même en pleine saison ; ouverte au club ou en prêt', () => {
  const releve = { type: 'club', club: 7, saison: 1, termine: false, effectif: [['v1', 'Vétéran']], totaux: [['j1', 'Jeune', 2, 3, 5, 1, 1]], saisons: [] };
  const periode = p => parId(records.build({ historiques: anciens(), releve, ...p })).essais.aujourdhui.periode;
  assert.equal(periode(), '2026-2027', 'parti en cours de saison');
  assert.equal(periode({ pretes: ['j1'] }), '2026-', 'prêté : toujours au club');
  assert.equal(periode({ releve: { ...releve, termine: true, effectif: [['j1', 'Jeune']] } }), '2026-', 'au club, saison close : comme aux Légendes');
});

test('compteur : « 1 tombé avec toi » au singulier', () => {
  const releve = { type: 'club', club: 7, saison: 1, termine: false, effectif: [], totaux: [['h1', 'Marqueur', 1, 0, 12, 1, 1]], saisons: [] };
  const m = records.build({ historiques: anciens(), releve });
  assert.equal(m.compteurs.tombes, 1);
  assert.equal(m.libelleTombes, '1 tombé avec toi');
  assert.equal(records.build({ historiques: anciens(), releve: { ...releve, totaux: [] } }).libelleTombes, '0 tombé avec toi');
  const deux = { ...releve, saisons: [{ saison: 1, enCours: true, matchs: 1, victoires: 1, pour: 10, contre: 0, affluenceMoyenne: null, affluenceMax: null, largeVictoire: null, points: null, essais: null }] };
  const h = anciens();
  h.clubs[7].records.affluence = { valeur: 100, saison: 1990 };
  deux.saisons[0].affluenceMax = 200;
  assert.equal(records.build({ historiques: h, releve: deux }).libelleTombes, '2 tombés avec toi');
});

test('marque détenue avant la carrière sans record vérifié : grise dès l’arrivée, rose seulement si un autre la prend', () => {
  const vue = r => [r.matchs.arrivee, r.matchs.aujourdhui?.id, r.matchs.aujourdhui?.valeur, r.matchs.etat, r.matchs.tombe];
  assert.deepEqual(vue(apres([])), [null, 'v1', 287, 'avant', false], 'à l’arrivée');
  assert.deepEqual(vue(apres([['v1', 'Vétéran', 2, 0, 0, 1, 1], ['j1', 'Jeune', 2, 0, 0, 1, 1]])), [null, 'v1', 289, 'avant', false], 'après deux matchs');
  assert.deepEqual(vue(apres([['v1', 'Vétéran', 2, 0, 0, 1, 1], ['j1', 'Jeune', 300, 0, 0, 1, 1]])), [null, 'j1', 300, 'avecToi', false], 'dépassé avec toi');
});

test('sans record vérifié : la plus haute marque connue, retraités compris, grise tant que la carrière ne la dépasse pas', () => {
  const h = anciens();
  h.clubs[7].legendes.push({ id: null, nom: 'Grand RETRAITE', poste: 'Pilier', de: 1990, a: 2004, matchs: 520, essais: 80, points: null });
  const vue = (totaux, k = 'matchs') => {
    const l = parId(records.build({ historiques: h, releve: { type: 'club', club: 7, saison: 1, termine: false, effectif: [['v1', 'Vétéran'], ['j1', 'Jeune']], totaux, saisons: [] } }))[k];
    return [l.arrivee, l.aujourdhui?.nom, l.aujourdhui?.valeur, l.aujourdhui?.periode, l.etat];
  };
  assert.deepEqual(vue([]), [null, 'Grand RETRAITE', 520, '1990-2004', 'avant']);
  assert.deepEqual(vue([], 'essais'), [null, 'Grand RETRAITE', 80, '1990-2004', 'avant']);
  assert.deepEqual(vue([['j1', 'Jeune', 520, 1, 0, 1, 1]]), [null, 'Grand RETRAITE', 520, '1990-2004', 'avant'], 'égalée : pas battue');
  assert.deepEqual(vue([['j1', 'Jeune', 521, 0, 0, 1, 1]]), [null, 'Jeune', 521, '2026-', 'avecToi']);
  assert.deepEqual(vue([['v1', 'Vétéran', 240, 0, 0, 1, 1]]), [null, 'Vétéran', 527, null, 'avecToi'], 'le vétéran la dépasse vraiment');
  // Sélection : même règle ; aucun total connu : « – ».
  const nation = parId(records.build({ releve: { type: 'selection', nation: 'FRA', saison: 1 }, historiques: { clubs: {}, selections: { FRA: h.clubs[7] } } }));
  assert.deepEqual([nation.matchs.aujourdhui.valeur, nation.matchs.etat], [520, 'avant']);
  const rien = parId(records.build({ releve: { type: 'club', club: 9, saison: 1, termine: false, effectif: [['j1', 'Jeune']], totaux: [], saisons: [] }, historiques: h }));
  assert.equal(rien.matchs.aujourdhui, null);
});

test('sélection nationale : records d’avant carrière seuls, en gris', () => {
  const m = records.build({ releve: { type: 'selection', nation: 'FRA', saison: 1 } });
  assert.equal(m.type, 'selection');
  assert.equal(m.nation, 'FRA');
  const r = parId(m);
  const data = require('../native/engine/records-historiques.json').selections.FRA.records;
  assert.equal(r.matchs.aujourdhui.valeur, data.matchs.valeur);
  assert.equal(r.largeVictoire.arrivee.adversaire.id, data.victoire.adversaireId);
  assert.ok(m.records.every(l => l.etat !== 'avecToi' && l.approche === null));
  assert.ok(['pointsSaison', 'essaisSaison', 'pointsMarques', 'victoires', 'moinsEncaisses', 'affluenceMoyenne'].every(k => r[k].aujourdhui === null));
  assert.equal(m.compteurs.tombes, 0);
});

test('records-historiques.json : forme attendue, aucune URL', () => {
  const texte = fs.readFileSync(path.join(__dirname, '../native/engine/records-historiques.json'), 'utf8');
  assert.doesNotMatch(texte, /https?:|www\./);
  const d = JSON.parse(texte);
  assert.equal(d.version, 1);
  assert.deepEqual(Object.keys(d).sort(), ['clubs', 'selections', 'version']);
  const histo = require('../native/engine/club-history.json');
  for (const id of Object.keys(d.clubs)) assert.ok(Object.hasOwn(histo, id), 'club connu : ' + id);
  for (const e of [...Object.values(d.clubs), ...Object.values(d.selections)]) {
    assert.deepEqual(Object.keys(e).sort(), ['legendes', 'records']);
    for (const k of ['matchs', 'essais', 'points']) { const r = e.records[k]; if (r) assert.ok(Number.isSafeInteger(r.valeur) && typeof r.nom === 'string'); }
  }
});

test('Monde : records projetés, relevé sans écriture ni tirage ; sélectionneur sans club', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ dataDir: path.join(racine, 'carriere'), hebdomadaire: true, testVm: true });
  try {
    let model = M.creer(jeu, 1);
    model = M.jouer(jeu, model, 1);
    const vm = jeu.bridge.vm;
    // Relevé lu deux fois dans la VM : état et graine inchangés, même texte.
    const avant = vm.run('JSON.stringify(S)'), graine = vm.seed();
    const releve = vm.run(`JSON.stringify(nativeSystems.domain('recordsClubReleve').project())`);
    assert.equal(vm.run(`JSON.stringify(nativeSystems.domain('recordsClubReleve').project())`), releve);
    assert.equal(vm.run('JSON.stringify(S)'), avant, 'aucune écriture');
    assert.equal(vm.seed(), graine, 'aucun tirage');

    const r = JSON.parse(releve);
    assert.equal(r.type, 'club');
    assert.equal(r.club, 1);
    assert.equal(r.saisons.length, 1);
    assert.equal(r.saisons[0].enCours, true);
    assert.ok(r.saisons[0].matchs >= 1, 'match joué compté');
    assert.ok(r.totaux.length > 0 && r.totaux.every(t => t[2] >= 1), 'joueurs alignés');

    const rc = model.recordsClub;
    assert.ok(rc, 'model.recordsClub');
    assert.deepEqual(rc.records.map(l => l.id), ORDRE);
    const p = parId(rc);
    const hist = require('../native/engine/records-historiques.json').clubs['1'].records;
    assert.equal(p.points.arrivee.valeur, hist.points.valeur);
    assert.equal(p.essais.arrivee.valeur, hist.essais.valeur);
    // Ancien recordman du jeu : ses points de la saison s'ajoutent.
    const sien = r.totaux.find(t => t[0] === hist.points.id);
    if (sien && sien[4] > 0) assert.equal(p.points.aujourdhui.valeur, hist.points.valeur + sien[4]);
    assert.equal(p.matchs.arrivee, null);
    // Vétéran de l'effectif connu avant la carrière : sa marque reste grise, sans année inventée.
    const ancien = require('../native/engine/records-historiques.json').clubs['1'].legendes.find(l => l.matchs);
    assert.equal(p.matchs.aujourdhui.id, ancien.id);
    assert.ok(p.matchs.aujourdhui.valeur >= ancien.matchs && p.matchs.etat === 'avant');
    assert.equal(p.matchs.aujourdhui.periode, null);
    assert.equal(p.moinsEncaisses.aujourdhui, null, 'saison en cours non comptée');
    assert.equal(p.pointsMarques.aujourdhui.valeur, r.saisons[0].pour);
    // Réponse suivante : même contenu.
    assert.deepEqual(jeu.call('snapshot').recordsClub, rc);

    // Sélectionneur sans club : records d'avant carrière de la sélection.
    const sel = JSON.parse(vm.run(`(()=>{const d=nativeSystems.domain('recordsClubReleve');const a=S.national;S.national={...(a||{}),role:{club:false,nation:'FRA'}};try{return JSON.stringify(d.project());}finally{if(a===undefined)delete S.national;else S.national=a;}})()`));
    assert.deepEqual(sel, { type: 'selection', nation: 'FRA', saison: 1 });
    assert.equal(vm.run('JSON.stringify(S)'), avant);
  } finally { jeu.fermer(); }
});
