'use strict';
// Effets des matchs simulés (lot F1, décision de Léo du 05/12/2026) : preuves de rejeu sur une carrière écrite par main.
// Base figée tests/fixtures/effets-simules-main-a61228e59.json.br (scripts/generer-effets-simules-main.cjs, moteur de
// main a61228e59) : carrière Monde world-champ, club 102, graine 4242, autres championnats suivis de loin ; profil et
// journal de 7 lignes de main (44 équipes-matchs suivies de loin), coupés avant la sauvegarde complète ; empreinte de la
// carrière continue de main ; relevé des 7 jours suivants joués par main.
//  1. le journal de main se rejoue à l'identique (ancien calcul des matchs de loin, lignes sans marque) ;
//  2. la carrière reprise joue 7 jours avec la nouvelle version : lignes marquées `effetsSimules`, fatigue et blessures
//     des matchs de loin plus fortes que chez main, puis rechargée et rejouée identique depuis son propre journal ;
//  3. journal mêlé (lignes de main sans marque, rechargement, puis lignes marquées d'un « Continuer » différé) : rejeu
//     identique.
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

const base = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'effets-simules-main-a61228e59.json.br'))).toString('utf8'));
let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Reprise d'un disque coupé : toutes les lignes rejouées sans alerte, carrière identique à la partie continue.
function reprendre(dir, attendu, lignes) {
  const jeu = E.ouvrir(dir);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    if (lignes > 0) {
      assert.ok(notice, 'reprise du journal signalée');
      assert.deepEqual([notice.replayed, notice.total, notice.alert], [lignes, lignes, false], notice.text);
    }
    assert.deepEqual(E.empreinte(jeu), attendu, 'carrière reprise identique à la partie continue');
  } finally { jeu.bridge.close(); }
}

test('Effets simulés : journal de main rejoué à l’identique, puis 7 jours marqués, journal mêlé repris', { timeout: 1800000 }, () => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-effets-simules-'));
  const partie = path.join(racine, 'partie');
  fs.mkdirSync(E.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(E.profil(partie), f), t);
  assert.equal(E.lignes(partie).slice(1).filter(l => l.effetsSimules !== undefined).length, 0, 'lignes de main sans marque');

  // Sauvegarde complète mensuelle (réglage du joueur) : aucune sauvegarde au passage de la semaine pendant le « Continuer ».
  const jeu = E.ouvrir(partie, { savePolicy: 'mois' });
  let melange = null, fin = null;
  try {
    // 1. Rejeu du journal de main : ancien calcul, carrière identique à celle de main.
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [base.lignes, base.lignes, false], notice.text);
    assert.deepEqual(E.empreinte(jeu), base.continu, '1. journal de main rejoué à l’identique');
    // 2. Sept jours avec la nouvelle version, comme main dans la base figée (« Continuer », match délégué).
    assert.ok(E.poserReleve(jeu), 'relevé des matchs de loin posé');
    // Chaque ligne écrite par la nouvelle version est relevée après chaque commande : la sauvegarde complète qui suit la
    // reprise (avant la 2e commande) remet le journal du disque à zéro. Lignes de main + lignes relevées = journal
    // qu'une coupure aurait laissé sans cette sauvegarde (même profil de base, mêmes graines notées).
    const entete = E.lignes(partie)[0];
    let baseVue = entete.base, vues = base.lignes, commande = '';
    const nouvelles = [], handle = jeu.bridge.handle;
    jeu.bridge.handle = function (request) {
      const r = handle.apply(this, arguments), l = E.lignes(partie);
      if (l[0].base !== baseVue) { baseVue = l[0].base; vues = 0; }
      for (const x of l.slice(1 + vues)) nouvelles.push({ commande: request.command, ligne: x });
      vues = l.length - 1; commande = request.command;
      return r;
    };
    let model = jeu.call('snapshot');
    const borne = new Date(Date.parse(base.continu.date) + 7 * 86400000).toISOString().slice(0, 10);
    // Un jour, puis « Continuer » à travers le week-end (lignes d'avance différée, matchs de loin), jusqu'à 7 jours.
    model = E.avancer(jeu, model);
    for (let k = 0; k < 40 && model.meta.calendarToday < borne; k++) model = E.avancer(jeu, model, true);
    jeu.bridge.handle = handle;
    assert.ok(commande && nouvelles.length > 0 && nouvelles.every(x => x.ligne.effetsSimules === true), 'nouvelles lignes marquées effetsSimules');
    assert.ok(nouvelles.filter(x => x.commande === 'advance_until_event' && x.ligne.c === 'advance_day').length >= 2, 'lignes d’avance différée d’un « Continuer »');
    melange = { dir: path.join(racine, 'melange'), empreinte: E.empreinte(jeu), lignes: base.lignes + nouvelles.length };
    fs.mkdirSync(E.profil(melange.dir), { recursive: true });
    fs.writeFileSync(path.join(E.profil(melange.dir), 'donnees.json'), base.fichiers['donnees.json']);
    fs.writeFileSync(path.join(E.profil(melange.dir), 'journal-actions.jsonl'), base.fichiers['journal-actions.jsonl'] + nouvelles.map(x => JSON.stringify(x.ligne) + '\n').join(''));
    const notees = E.lignes(partie).slice(1);
    // Une sauvegarde complète (validation du match) a pu remettre le journal à zéro : alors toutes ses lignes sont neuves.
    const sans = notees.filter(l => l.effetsSimules !== true).length;
    assert.ok(sans === 0 || sans === base.lignes && notees.slice(0, sans).every(l => l.effetsSimules === undefined), 'toute ligne nouvelle porte la marque');
    fin = { dir: path.join(racine, 'fin'), empreinte: E.empreinte(jeu), lignes: notees.length };
    E.couper(partie, fin.dir);
    const pr = E.taux(E.lireReleve(jeu)), main = E.taux(base.suite.releve);
    console.log('# 7 jours, matchs de loin : main ' + JSON.stringify(main) + ' ; nouvelle version ' + JSON.stringify(pr));
    assert.ok(pr.teamMatches >= 40, 'matchs de loin joués pendant les 7 jours');
    assert.ok(pr.condition80 >= 1.25 * main.condition80, '2. fatigue des matchs de loin plus forte que chez main');
    assert.ok(pr.blessures100 > main.blessures100, '2. blessures des matchs de loin plus nombreuses que chez main');
    assert.notEqual(E.empreinte(jeu).sha, base.suite.empreinte.sha, 'la suite diffère de celle de main');
  } finally { jeu.bridge.close(); }
  // 3. Journal mêlé : rejeu identique.
  reprendre(melange.dir, melange.empreinte, melange.lignes);
  // 2. Fin des 7 jours : rechargée et rejouée identique depuis son propre journal.
  reprendre(fin.dir, fin.empreinte, fin.lignes);
});
