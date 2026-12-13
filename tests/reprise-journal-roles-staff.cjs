'use strict';
// Rejeu du journal et alignement des rôles du staff sur leur titre (#1512, fait au chargement d'une carrière d'avant).
// Fixture : vraie partie Monde écrite par le moteur de main d'avant #1512 (0e3c3a408), sauvegarde complète et journal
// mensuel (trois actions notées), plus l'état de la partie continuée par ce moteur (continue1). Mêmes octets que la
// fixture de la branche dettes d'atelier-saisons.
// Trois époques de journal sur ce profil d'avant l'alignement :
//  1. lignes écrites avant #1512 (rôles d'avant) : reprises à l'identique, puis rôles alignés ;
//  2. lignes écrites par un moteur qui aligne (main depuis #1512, et ce correctif) : l'alignement au chargement
//     change la partie, donc la première action réécrit le profil complet (adaptation de reprise) ; ces lignes
//     suivent toujours un profil aligné et se reprennent sans repli ;
//  3. rejeu impossible : le journal d'origine est conservé à part, jamais effacé.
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
const fixture = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'reprise-dettes-base-0e3c3a408.json.br'))).toString('utf8'));
const ouvrir = dataDir => M.ouvrir({ dataDir, ...fixture.options, testVm: true, leanModel: true });
const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
const etat = jeu => ({ ...lire(jeu, `({ cash: club().cash, dette: worldClub(S.club).debt,
  pret: S.pretsActionnaires?.[S.club] ?? null, rembourse: S.clubBudget.clubs[S.club].rembourse, ledger: S.ledger,
  today: CDWorldCareer.calendarToday(S) })`), graine: jeu.bridge.vm.seed() });
const roles = jeu => lire(jeu, `({ people: S.staffCareer.people.flat().map(p => [p.id, p.role]), targets: S.staffCareer.targets.map(t => [t.clubId, t.roles]) })`);
const notees = dir => fs.readFileSync(path.join(profil(dir), FILE), 'utf8').trim().split('\n').length - 1;
const empreinte = dir => require('node:crypto').createHash('sha256').update(fs.readFileSync(path.join(profil(dir), 'donnees.json'))).digest('hex');
const couper = (dir, copie) => { fs.cpSync(dir, copie, { recursive: true }); fs.rmSync(path.join(profil(copie), 'profil.lock'), { force: true }); };
const conserves = dir => fs.readdirSync(profil(dir)).filter(f => /^journal-.*\.jsonl$/.test(f) && f !== FILE);

function installer(dir, journal = fixture.journal) {
  fs.mkdirSync(profil(dir), { recursive: true });
  fs.writeFileSync(path.join(profil(dir), 'donnees.json'), fixture.donnees);
  if (journal !== null) fs.writeFileSync(path.join(profil(dir), FILE), journal);
}
function reprise(jeu, nombre) {
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.ok(notice, 'la reprise du journal est signalée');
  console.log(notice.text);
  assert.deepEqual([notice.replayed, notice.total, notice.alert], [nombre, nombre, false], notice.text);
}

test('Monde : journal d’avant l’alignement des rôles repris à l’identique, puis rôles alignés', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-roles-staff-'));
  try {
    const coupure = path.join(racine, 'coupure');
    installer(coupure);
    let jeu = ouvrir(coupure), alignes;
    try {
      reprise(jeu, fixture.journal.trim().split('\n').length - 1);
      assert.deepEqual(etat(jeu), fixture.continue1, 'même partie que le moteur qui a écrit le journal');
      alignes = roles(jeu);
    } finally { jeu.bridge.close(); }
    // Reprise par le repli puis une action, puis arrêt imprévu : cette action a réécrit le profil complet (rôles
    // alignés), le journal est vide et la réouverture retrouve la même partie.
    const suite = path.join(racine, 'suite'), arret = path.join(racine, 'arret');
    installer(suite);
    jeu = ouvrir(suite);
    let apres;
    try {
      reprise(jeu, fixture.journal.trim().split('\n').length - 1);
      const avant = empreinte(suite);
      jeu.call(fixture.suite[0].command, fixture.suite[0].payload);
      assert.notEqual(empreinte(suite), avant, 'profil complet réécrit à la première action après la reprise');
      assert.equal(notees(suite), 0, 'journal vide après cette écriture');
      apres = { etat: etat(jeu), roles: roles(jeu) };
      couper(suite, arret);
    } finally { jeu.bridge.close(); }
    jeu = ouvrir(arret);
    try {
      assert.equal(jeu.call('snapshot').meta.autosave.notice ?? null, null);
      assert.deepEqual({ etat: etat(jeu), roles: roles(jeu) }, apres);
      assert.equal(lire(jeu, 'CDStaffCareer.annulationAlignement(S)'), null);
    } finally { jeu.bridge.close(); }
    // Témoin : le profil seul (sans journal) s'aligne au chargement, avec ces mêmes rôles.
    const seul = path.join(racine, 'seul');
    installer(seul, null);
    jeu = ouvrir(seul);
    try {
      const annulation = lire(jeu, 'CDStaffCareer.annulationAlignement(S)');
      assert.ok(annulation?.people.length > 0, 'la carrière d’avant #1512 change de rôles à l’alignement');
      const ids = new Set(annulation.people.map(([id]) => id));
      const apres = new Map(alignes.people), charge = new Map(roles(jeu).people);
      for (const id of ids) assert.equal(apres.get(id), charge.get(id), `rôle aligné après la reprise : ${id}`);
    } finally { jeu.bridge.close(); }
    // Le profil écrit après la reprise se rouvre sans journal à reprendre ni rôle à aligner.
    jeu = ouvrir(coupure);
    try {
      assert.equal(jeu.call('snapshot').meta.autosave.notice ?? null, null);
      assert.deepEqual(roles(jeu), alignes);
      assert.equal(lire(jeu, 'CDStaffCareer.annulationAlignement(S)'), null);
    } finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});

test('Monde : journal écrit après l’alignement (main depuis #1512) sur ce profil d’avant, repris à l’identique', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-roles-staff-'));
  try {
    const partie = path.join(racine, 'partie'), coupure = path.join(racine, 'coupure');
    installer(partie, null);
    let attendu, alignes;
    const jeu = ouvrir(partie);
    try {
      assert.ok(lire(jeu, 'CDStaffCareer.annulationAlignement(S)')?.people.length > 0, 'profil aligné au chargement');
      // Mêmes décisions que le journal d’origine, puis la suite : notées par le moteur qui aligne.
      const decisions = fixture.journal.trim().split('\n').slice(1).map(l => JSON.parse(l)).map(a => ({ command: a.c, payload: a.p }));
      for (const { command, payload } of [...decisions, ...fixture.suite.slice(0, 4)]) jeu.call(command, payload);
      attendu = etat(jeu);
      alignes = roles(jeu);
      couper(partie, coupure);
    } finally { jeu.bridge.close(); }
    const n = notees(coupure);
    assert.ok(n > 0, 'des actions attendent au journal');
    const repris = ouvrir(coupure);
    try {
      // Lignes écrites sur un profil déjà aligné : rien à aligner au chargement, donc pas de repli.
      assert.equal(lire(repris, 'CDStaffCareer.annulationAlignement(S)'), null, 'profil aligné sur le disque');
      reprise(repris, n);
      assert.deepEqual(etat(repris), attendu);
      assert.deepEqual(roles(repris), alignes);
    } finally { repris.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});

test('Monde : un journal qui ne se rejoue pas est conservé à part, jamais effacé', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-roles-staff-'));
  try {
    const coupure = path.join(racine, 'coupure');
    // Deuxième action altérée (graine notée après l'action) : seule la première se reprend.
    const lignes = fixture.journal.trim().split('\n');
    const deuxieme = JSON.parse(lignes[2]);
    deuxieme.e = (deuxieme.e + 1) >>> 0;
    lignes[2] = JSON.stringify(deuxieme);
    const journal = lignes.join('\n') + '\n';
    installer(coupure, journal);
    const jeu = ouvrir(coupure);
    try {
      const notice = jeu.call('snapshot').meta.autosave.notice;
      console.log(notice.text);
      assert.deepEqual([notice.replayed, notice.total, notice.alert], [1, lignes.length - 1, true], notice.text);
      const gardes = conserves(coupure);
      assert.equal(gardes.length, 1, 'journal d’origine conservé');
      assert.equal(fs.readFileSync(path.join(profil(coupure), gardes[0]), 'utf8'), journal, 'conservé octet pour octet');
      assert.match(notice.text, new RegExp(gardes[0].replace(/[.]/g, '\\.')));
    } finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
