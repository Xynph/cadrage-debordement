'use strict';
// Reprise d'une vraie partie Monde écrite par le moteur de main d'avant le correctif des dettes (eb853747e) :
// sauvegarde complète + journal mensuel, octets historiques installés tels quels (fixture compressée).
// Club 19, prêt de l'actionnaire de 300 000 € (annuité 100 000 €) dont 100 000 € remboursés par une vente ; la vente
// est sortie des 100 dernières écritures de la caisse avant la sauvegarde. Le journal note ensuite sept actions
// (un match, sa conférence et les courriers du club), coupées avant la sauvegarde mensuelle.
// La partie continue de l'ancien moteur donne les références : après le journal (continue1), puis après la suite des
// commandes (continue2). La reprise doit retrouver caisse, dettes, écritures et graine, deux reprises de suite.
// Fixture régénérable : moteur de eb853747e (git archive du moteur dans un dossier temporaire), carrière
// world-champ club 19, prêt avec annuité au budget et vente, dix semaines, « save », un match noté au journal, copie du profil, un match de plus.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test } = require('node:test');
const { FILE } = require('../native/engine/action-journal.cjs');
const M = require('./helpers/carriere-monde.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'reprise-dettes-base-eb853747e.json.br'))).toString('utf8'));
const ouvrir = dataDir => M.ouvrir({ dataDir, ...fixture.options, testVm: true, leanModel: true });
const etat = jeu => ({ ...JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ cash: club().cash, dette: worldClub(S.club).debt,
  pret: S.pretsActionnaires?.[S.club] ?? null, rembourse: S.clubBudget.clubs[S.club].rembourse, ledger: S.ledger,
  today: CDWorldCareer.calendarToday(S) })`)), graine: jeu.bridge.vm.seed() });
const copier = (source, cible) => {
  fs.mkdirSync(profil(cible), { recursive: true });
  for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(source), f), path.join(profil(cible), f));
};
function verifierReprise(jeu, attendu, nombre) {
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.ok(notice, 'la reprise du journal est signalée');
  assert.deepEqual([notice.replayed, notice.total, notice.alert], [nombre, nombre, false], notice.text);
  assert.deepEqual(etat(jeu), attendu);
}

test('Monde : une partie de l’ancien moteur reprend son journal à l’identique, puis continue comme la partie d’origine', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reprise-base-dettes-'));
  try {
    const coupure = path.join(racine, 'coupure'), seconde = path.join(racine, 'seconde');
    fs.mkdirSync(profil(coupure), { recursive: true });
    fs.writeFileSync(path.join(profil(coupure), 'donnees.json'), fixture.donnees);
    fs.writeFileSync(path.join(profil(coupure), FILE), fixture.journal);
    const notees = fixture.journal.trim().split('\n').length - 1;
    assert.ok(notees > 0 && !fixture.continue1.ledger.some(e => /anticipé/.test(e.title)), 'vente sortie des écritures, actions au journal');
    let jeu = ouvrir(coupure);
    try {
      verifierReprise(jeu, fixture.continue1, notees);
      // Témoin enregistré avant attributionMatch et realismeMatchs : la suite se joue avec l'attribution d'alors.
      jeu.bridge.vm.run('globalThis.nativeAncienAttribution=true;globalThis.nativeAncienRealisme=true');
      for (const { command, payload } of fixture.suite) jeu.call(command, payload);
      assert.deepEqual(etat(jeu), fixture.continue2, 'la suite de la partie suit la partie continue');
      copier(coupure, seconde);
      // … et son journal se rejoue de même : la marque, posée d'office par le moteur, est retirée des lignes de la suite.
      const journalSuite = path.join(profil(seconde), FILE);
      fs.writeFileSync(journalSuite, fs.readFileSync(journalSuite, 'utf8').replaceAll(',"attributionMatch":true', '').replaceAll(',"realismeMatchs":true', ''));
    } finally { jeu.bridge.close(); }
    // Une sauvegarde complète a pu intervenir pendant la suite : le journal reprend depuis elle.
    const suiteNotee = fs.readFileSync(path.join(profil(seconde), FILE), 'utf8').trim().split('\n').length - 1;
    assert.ok(suiteNotee > 0, 'des actions de la suite attendent au journal');
    jeu = ouvrir(seconde);
    try { verifierReprise(jeu, fixture.continue2, suiteNotee); }
    finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
