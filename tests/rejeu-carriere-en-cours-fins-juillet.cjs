'use strict';
// Rejeu d'une carrière EN COURS (fins de contrat et prêts au 1er juillet, 16/12/2026) : base figée écrite par le moteur de main
// d'avant ce lot (tests/fixtures/journal-fins-main-*.json.br, scripts/generer-journal-fins-main.cjs) : Castres, prêt du centre et
// prêt de pro posés au début, sauvegarde complète à la semaine 42, puis la fin de saison jouée. Le journal porte la marque
// `juillet` mais pas `finsJuillet`.
//  1. il se rejoue à l'identique (fins de contrat et prêtés du centre encore en attente), puis la première avance rattrape ;
//  2. de cet état, « Saison suivante » donne l'empreinte de main après sa bascule.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test, after } = require('node:test');
const E = require('./helpers/effets-simules.cjs');
const J = require('./helpers/mouvements-juillet.cjs');

const fichier = fs.readdirSync(path.join(__dirname, 'fixtures')).find(f => /^journal-fins-main-.*\.json\.br$/.test(f));
const base = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', fichier))).toString('utf8'));
const racines = [];
after(() => { for (const r of racines) fs.rmSync(r, { recursive: true, force: true }); });

function ouvrir() {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-journal-fins-'));
  racines.push(racine);
  const partie = path.join(racine, 'partie');
  fs.mkdirSync(E.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(E.profil(partie), f), t);
  const lignes = E.lignes(partie).slice(1);
  assert.equal(lignes.length, base.lignes);
  assert.equal(lignes.filter(l => l.finsJuillet !== undefined).length, 0, 'lignes de main sans la marque');
  return E.ouvrir(partie, { hebdomadaire: true, savePolicy: 'mois' });
}
const PRETE = `club().players.some(p=>p.id===${JSON.stringify(base.pose.centre.id)})`;
const FINS = 'club().players.filter(p=>p.contractEnd<=S.season&&!p.espoirLoan&&!(p.dev&&p.age+1>=p.dev.retireAge)).length';

test('Carrière en cours : rejeu à l’identique puis rattrapage du 1er juillet', { timeout: 450000 }, () => {
  const jeu = ouvrir();
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [base.lignes, base.lignes, false], notice.text);
    assert.deepEqual(J.empreinte(jeu), base.continu, 'journal de main rejoué à l’identique');
    const vm = jeu.bridge.vm;
    assert.equal(vm.run(PRETE), base.vue.centre, 'le prêté du centre est encore parti, comme sur main');
    assert.equal(vm.run('calJuilletObserver()'), true, 'rattrapage par le nouveau moteur');
    assert.equal(vm.run(PRETE), true, 'prêté du centre rentré');
    assert.equal(vm.run(FINS), 0, 'fins de contrat parties');
    assert.equal(vm.run('calJuilletObserver()'), false, 'une seule passe');
    J.controler(jeu, 'après rattrapage');
  } finally { jeu.bridge.close(); }
});

test('Carrière en cours : « Saison suivante » après rejeu donne le même état que main', { timeout: 450000 }, () => {
  const jeu = ouvrir();
  try {
    assert.equal(jeu.regler(jeu.call('snapshot')).meta.phase, 'ended');
    J.basculeReglesDeLaBase(jeu, () => jeu.regler(jeu.call('next_season', { confirmed: true })));
    assert.deepEqual(J.empreinte(jeu), base.continu2, 'bascule identique à celle de main');
  } finally { jeu.bridge.close(); }
});
