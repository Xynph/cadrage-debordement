'use strict';
// Journal écrit par le vrai moteur de main (55384296c), sans marque `vMarche`, rejoué par la PR : les décisions du
// marché IA prises pendant ces actions (accords différés, indemnités plafonnées à l'accord, premier acheteur seul)
// suivent les règles de main. Caisse de chaque club, fil des transferts, accords différés, rapports et graine doivent
// être ceux de la partie continue de main.
// Fixture régénérable : scripts/fixture-marche-ia-journal-main.cjs (git archive du commit de main, carrière Monde du
// club 102, jours de mai joués par les commandes publiques, journal mensuel).
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { FILE } = require('../native/engine/action-journal.cjs');
const M = require('./helpers/carriere-monde.cjs');

const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'marche-ia-journal-main-55384296c.json.br'))).toString('utf8'));
const lignes = fixture.journal.trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
assert.ok(lignes.length > 0 && lignes.every(l => !Object.hasOwn(l, 'vMarche')), 'journal de main, sans marque du marché');
assert.ok(fixture.continue.accords?.length > 0, 'main conclut des accords IA pendant ces jours');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-marche-journal-main-'));
try {
  const profil = path.join(racine, 'PrototypeGodot');
  fs.mkdirSync(profil, { recursive: true });
  fs.writeFileSync(path.join(profil, 'donnees.json'), fixture.donnees);
  fs.writeFileSync(path.join(profil, FILE), fixture.journal);
  const jeu = M.ouvrir({ dataDir: racine, ...fixture.options });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.ok(notice, 'la reprise du journal est signalée');
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [lignes.length, lignes.length, false], notice.text);
    const etat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ cash: S.clubs.map(c => c.cash),
      transfers: S.economy.transfers, accords: S.calendrierMutations?.accordsIA ?? null,
      rapports: S.aiRoster?.reports?.map(r => [r.bought ?? 0, r.sold ?? 0]) ?? null, today: CDWorldCareer.calendarToday(S) })`));
    etat.graine = jeu.bridge.vm.seed();
    assert.deepEqual(etat.accords, fixture.continue.accords, 'accords différés de main');
    assert.deepEqual(etat.cash, fixture.continue.cash, 'caisse des clubs de main');
    assert.deepEqual(etat, fixture.continue);
    // La reprise réécrit le journal : chaque ligne de main reste sans marque vMarche (absente = règles de main),
    // comme main la réécrit (reprise-prolongations-staff-monde).
    const reecrit = fs.readFileSync(path.join(profil, FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => l.c);
    assert.deepEqual(reecrit.map(l => Object.hasOwn(l, 'vMarche')), lignes.map(() => false));
  } finally { jeu.fermer(); }
  console.log('Journal de main : ' + lignes.length + ' actions rejouées selon les règles du marché de main.');
} finally { fs.rmSync(racine, { recursive: true, force: true }); }
