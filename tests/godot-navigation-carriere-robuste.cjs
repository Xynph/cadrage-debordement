'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const Monde = require('./helpers/carriere-monde.cjs');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.log('SKIP godot-navigation-carriere-robuste.cjs : SDK Godot absent (CD_GODOT_EXE ou CD_GODOT_EXECUTABLE).'); process.exit(0); }
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-navigation-carriere-'));
const sauvegarde = path.join(profil, 'carriere.json');
const preparation = path.join(profil, 'preparation');
fs.mkdirSync(preparation);
const moteur = Monde.ouvrir({ dataDir: preparation, deferredCommits: true, testVm: true });
try {
  const modele = moteur.regler(moteur.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  assert.ok(modele.next, 'Rencontre de la veille attendue');
  const adversaire = modele.next.home.id === modele.club.id ? modele.next.away : modele.next.home;
  // Trois rapports déjà reçus pour rejouer indépendamment le changement de courrier, le retour à l'accueil et la file « À faire ».
  moteur.bridge.vm.run(`(() => {
    const boite = S.clubMail;
    for (const f of [0, 1, 2]) {
      boite.mails.push({
        id: 'mail-' + (++boite.seq), type: 'plan_adverse', date: CDWorldCareer.calendarToday(S),
        f, vars: { adversaire: ${JSON.stringify(adversaire.name)}, lecteur: 'le staff', titre_bas: 'jouer au pied' },
        player: null, club: ${Number(adversaire.id)}, status: 'nouveau', choice: null,
      });
    }
    nativeSectionsFresh = false;
    nativeStateVersions.reset();
  })()`);
  fs.writeFileSync(sauvegarde, moteur.call('export').meta.exportText);
} finally {
  moteur.fermer();
}
const resultat = spawnSync(godot, [
  '--headless', '--audio-driver', 'Dummy', '--path', 'native/godot',
  '--script', path.resolve(__dirname, 'godot-navigation-carriere-robuste.gd'),
], {
  cwd: path.resolve(__dirname, '..'),
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0',
    CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_NAVIGATION_CARRIERE: sauvegarde },
  encoding: 'utf8', windowsHide: true, timeout: 180000,
});
const journal = (resultat.stdout || '') + (resultat.stderr || '');
fs.writeFileSync(path.join(profil, 'godot.log'), journal);
console.log(journal.trim());
console.log('Preuves navigation carrière · ' + profil);
if (resultat.error) throw resultat.error;
assert.equal(resultat.status, 0, journal);
assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error|ERROR:/);
