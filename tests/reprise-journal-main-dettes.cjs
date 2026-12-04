'use strict';
// Journaux écrits par le vrai moteur de main (07c2a14c1), rejoués par la PR : une ligne sans marque `vDettes` suit les
// règles de main (régime 0). Caisse, dette, prêt, grand livre, courriers et graine doivent être ceux de la partie
// continue de main.
//   retourSurMain : sauvegarde complète écrite par la PR (apport A2R de 900 000 €, prêt soldé, annuité de 100 000 €
//     encore au budget), puis main joue un match (journal, prélèvement de 2 200 €) et coupe avant la sauvegarde complète.
//   venteMain : sur main, vente du joueur proposé pour rembourser 100 000 € d'un prêt de 300 000 €, journal coupé :
//     ni verdict enregistré ni autre texte de confirmation au rejeu.
// Fixture régénérable : moteurs de main et de la PR (git archive de native/engine, dist et tests dans des dossiers
// temporaires) ; carrière world-champ club 19, calendrier journalier, journal mensuel ; la PR avance de trois semaines
// (helpers/fin-saison-monde.cjs), pose l'apport et l'annuité, « save » ; main reprend ce profil et joue un match
// (helpers/carriere-monde.cjs, jouer) ; pour la vente, main pose le prêt, reçoit le courrier, « save », répond
// « vendre », avance d'un jour. Le profil est copié avant la fermeture ; l'état continu est relevé dans main.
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
const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'reprise-dettes-main-07c2a14c1.json.br'))).toString('utf8'));
const etat = jeu => ({ ...JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ cash: club().cash, dette: worldClub(S.club).debt,
  pret: S.pretsActionnaires?.[S.club] ?? null, rembourse: S.clubBudget.clubs[S.club].rembourse, ledger: S.ledger,
  mails: S.clubMail.mails, today: CDWorldCareer.calendarToday(S) })`)), graine: jeu.bridge.vm.seed() });

function reprendre(cas, verifier) {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reprise-main-dettes-'));
  try {
    fs.mkdirSync(profil(racine), { recursive: true });
    fs.writeFileSync(path.join(profil(racine), 'donnees.json'), cas.donnees);
    fs.writeFileSync(path.join(profil(racine), FILE), cas.journal);
    const notees = cas.journal.trim().split('\n').length - 1;
    const jeu = M.ouvrir({ dataDir: racine, ...cas.options, testVm: true, leanModel: true });
    try {
      const model = jeu.call('snapshot'), notice = model.meta.autosave.notice;
      assert.ok(notice, 'la reprise du journal est signalée');
      assert.deepEqual([notice.replayed, notice.total, notice.alert], [notees, notees, false], notice.text);
      assert.deepEqual(etat(jeu), cas.continue);
      if (verifier) verifier(jeu, model);
    } finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
}

test('Monde : après un retour sur main, l’échéance notée sans marque est rejouée selon main', { timeout: 600000 }, () => {
  const cas = fixture.retourSurMain;
  assert.ok(cas.continue.ledger.some(e => /Remboursement du prêt/.test(e.title) && e.amount === -2200), 'main prélève l’annuité');
  reprendre(cas);
});

test('Monde : la vente pour rembourser le prêt décidée sur main garde sa réponse au rejeu', { timeout: 600000 }, () => {
  const cas = fixture.venteMain, mail = cas.continue.mails.find(m => m.type === 'pret_actionnaire');
  assert.ok(mail && mail.choice === 'vendre' && mail.verdict === undefined, 'main répond sans verdict');
  reprendre(cas, jeu => {
    const texte = jeu.bridge.vm.run(`(()=>{const m=S.clubMail.mails.find(x=>x.type==='pret_actionnaire');
      return nativeSystems.domain('clubMail').project().mails.find(x=>x.id===m.id)?.resultat??null;})()`);
    assert.equal(texte, 'La vente est conclue : son prix rembourse le prêt de l\'actionnaire, le président apprécie. Le prêt est remboursé tout de suite ; le joueur partira au changement de saison, le 1er juillet.');
  });
});
