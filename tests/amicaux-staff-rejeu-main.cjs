'use strict';
// Amicaux confiés au staff (lot 1) : preuves de rejeu sur une carrière écrite par main. Base figée
// tests/fixtures/amicaux-main-c7db7fd26.json.br (scripts/generer-amicaux-main.cjs, moteur de main) : carrière Monde
// world-champ, club 9, graine 4242 ; profil et journal de main coupés avec les amicaux des 15 et 29 août et l'ouverture
// du calendrier dans le journal ; empreinte de la carrière continue de main.
//  1. le journal de main se rejoue à l'identique (lignes sans la marque amicauxJouables : aucun match, aucun effet) ;
//  2. la carrière reprise continue avec la nouvelle version, lignes marquées, rien n'est rejoué des amicaux passés.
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
const A = require('./helpers/amicaux.cjs');

const base = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'amicaux-main-c7db7fd26.json.br'))).toString('utf8'));
let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

test('Journal de main avec des amicaux : rejoué à l’identique, sans match ni effet', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-main-'));
  const partie = path.join(racine, 'partie');
  fs.mkdirSync(A.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(A.profil(partie), f), t);
  assert.equal(A.lignes(partie).slice(1).filter(l => l.amicauxJouables !== undefined).length, 0, 'lignes de main sans marque');
  const jeu = A.ouvrir(partie);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [base.lignes, base.lignes, false], notice.text);
    assert.deepEqual(A.empreinte(jeu), base.continu, 'carrière identique à celle de main');
    assert.equal(A.lire(jeu, 'S.reprise.amicaux??null'), null);
    assert.deepEqual(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical')), base.courriers, 'courriers de main');
    // Suite avec la nouvelle version : les amicaux déjà passés ne sont pas rejoués, le journal porte la marque.
    let model = jeu.call('snapshot');
    model = A.jour(jeu, model);
    assert.equal(A.lire(jeu, 'S.reprise.amicaux?.matchs.flatMap(m=>m.r?.blesses??[]).length??0'), 0);
    assert.deepEqual(A.lire(jeu, 'S.news').filter(x => x.startsWith('Match amical')), base.courriers, 'aucun courrier en double');
    jeu.bridge.vm.run('validateCareer(S)');
  } finally { jeu.bridge.close(); }
});
