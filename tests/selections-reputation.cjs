'use strict';
// Réputation d'un sélectionneur sans club (accord de Léo du 07/12/2026, comme dans FM), carrières Monde world-champ :
//  a. à chaque match de sa sélection, elle bouge des points échangés au classement mondial, arrondis ; sinon, rien ;
//  b. avec un club (double poste) : rien ne bouge ;
//  c. partie coupée après un match : la réputation est reprise telle quelle, le match n'est jamais au journal.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');
const worldRanking = require('../native/engine/classement-mondial.json');

let racine;
const dossier = nom => { racine ??= fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reputation-')); return path.join(racine, nom); };
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

const JEU = { posteDirect: false };
const national = jeu => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.national)'));
const points = (profil, nation) => profil.career.rankings?.[nation] ?? worldRanking.nations.find(row => row.id === nation).points;
// Gain attendu : points gagnés ou perdus au classement par ce match, arrondis (0,5 compte pour 1).
const gain = ecart => { const n = Math.round(ecart * 100) / 100; return Math.sign(n) * Math.round(Math.abs(n)); };

// Un pas comme le manager : match de la sélection joué, match du club joué, sinon jour suivant.
function pas(jeu, model) {
  model = jeu.regler(model);
  const cur = model.international?.currentManagedFixture;
  if (cur && cur.result === null && ['nation', 'dual'].includes(model.international.role)) {
    if (model.international.feuille?.mode !== 'vides') model = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    return jeu.call('national_play_match', { fromDate: model.meta.calendarToday, fixtureId: cur.id });
  }
  if (model.meta.calendarCadence?.matchReady && model.next) return M.jouerLeMatch(jeu, model);
  return jeu.call('advance_day', { fromDate: model.meta.calendarToday });
}

// Avance jusqu'à `jusque` en relevant chaque pas qui a changé le classement de la nation.
function suivre(jeu, model, nation, jusque) {
  const matchs = [];
  let avant = national(jeu);
  for (let n = 0; n < 200 && model.meta.calendarToday < jusque; n++) {
    model = pas(jeu, model);
    const apres = national(jeu);
    matchs.push({ date: apres.career.date, ecart: points(apres, nation) - points(avant, nation),
      avant: avant.reputationGardee, apres: apres.reputationGardee });
    avant = apres;
  }
  return { model: jeu.regler(model), matchs };
}

const selectionneur = (jeu, nation) => jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation }));

test('(a) sélectionneur sans club : la réputation suit chaque match de sa sélection', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true, ...JEU });
  try {
    const { matchs } = suivre(jeu, selectionneur(jeu, 'RSA'), 'RSA', '2026-09-08');
    let rep = 50;
    for (const m of matchs) {
      rep = Math.max(0, Math.min(100, rep + gain(m.ecart)));
      assert.equal(m.apres ?? 50, rep, m.date + ' : réputation après un écart de classement de ' + m.ecart.toFixed(2));
    }
    const joues = matchs.filter(m => m.ecart !== 0), comptes = matchs.filter(m => gain(m.ecart) !== 0);
    assert.ok(joues.length >= 3, 'plusieurs matchs joués : ' + joues.length);
    assert.ok(comptes.length >= 1, 'au moins un match fait bouger la réputation');
  } finally { jeu.fermer(); }
});

test('(b) double poste : les matchs de la sélection ne changent pas la réputation', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true, ...JEU });
  try {
    const depart = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, nationalRole: 'dual', nation: 'RSA' }));
    assert.equal(depart.international.role, 'dual');
    const { matchs } = suivre(jeu, depart, 'RSA', '2026-09-08');
    assert.ok(matchs.some(m => m.ecart !== 0), 'la sélection a joué');
    assert.ok(matchs.every(m => m.apres === undefined), 'aucune réputation gardée tant que le club est dirigé');
  } finally { jeu.fermer(); }
});

function partieCoupee(dir) {
  const jeu = E.ouvrir(path.join(dir, 'partie'), { savePolicy: 'mois', deferredCommits: false, ...JEU });
  try {
    // Coupure deux jours après le premier test contre la Nouvelle-Zélande, avant la sauvegarde de la semaine.
    suivre(jeu, selectionneur(jeu, 'RSA'), 'RSA', '2026-08-17');
    const out = { empreinte: E.empreinte(jeu), national: jeu.bridge.vm.run('JSON.stringify(S.national)'), coupe: path.join(dir, 'coupe') };
    E.couper(path.join(dir, 'partie'), out.coupe);
    out.lignes = E.lignes(out.coupe);
    return out;
  } finally { jeu.bridge.close(); }
}

test('(c) partie coupée après un match : la réputation est reprise telle quelle', { timeout: 900000 }, () => {
  const partie = partieCoupee(dossier('c'));
  assert.notEqual(JSON.parse(partie.national).reputationGardee, undefined, 'la réputation a bougé pendant la partie');
  const actions = partie.lignes.filter(l => typeof l.c === 'string');
  assert.ok(!actions.some(l => l.c === 'national_play_match'), 'journal : ' + actions.map(l => l.c).join(','));
  const jeu = E.ouvrir(partie.coupe, JEU);
  try {
    jeu.call('snapshot');
    assert.deepEqual([E.empreinte(jeu), jeu.bridge.vm.run('JSON.stringify(S.national)')], [partie.empreinte, partie.national]);
  } finally { jeu.bridge.close(); }
});
