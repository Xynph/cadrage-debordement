'use strict';
// Jetable : vrais courriers d'arrivée (moteur), affichés et captés dans le vrai Godot.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('../tests/helpers/scene-match-talks.cjs');
const sortie = path.resolve(process.env.CD_ARRIVEE_OUTPUT); fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-vrai-')), dossier = path.join(profil, 'moments');
fs.mkdirSync(dossier); fs.mkdirSync(path.join(profil, 'jeu'));
const garder = (jeu, nom) => fs.writeFileSync(path.join(dossier, nom + '.json'), jeu.call('export').meta.exportText);
const lettres = jeu => JSON.parse(jeu.bridge.vm.run("JSON.stringify(nativeSystems.domain('clubMail').project().mails)")).filter(m => m.type.startsWith('arrivee_'));
const suivant = (jeu, m) => m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(jeu, m) : m.live ? jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)) : jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
const choix = (process.env.CD_ARRIVEE_CHOIX || 'domicile');
for (const [nom, club, start, jours] of [['ete', 100, 'premiers-clubs', 11], ['saison', 29, 'veille', 16]]) {
  const jeu = M.ouvrir({ testVm: true, rapide: true, partieJoueur: true, arriveeClub: true });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start })), pris = false;
    for (let i = 0; i < jours; i++) {
      m = suivant(jeu, m);
      if (!pris && lettres(jeu).some(x => x.type === 'arrivee_promesse')) { pris = true; garder(jeu, nom + '-promesse'); }
    }
    garder(jeu, nom + '-tout');
    fs.writeFileSync(path.join(sortie, 'mails-' + nom + '.json'), JSON.stringify(lettres(jeu), null, 1));
    console.log('VRAI', nom, lettres(jeu).map(x => x.date + ' ' + x.type).join(', '));
    if (nom === 'saison') {
      // Trente jours plus tard, vraiment joués : la promesse est donnée par la commande du jeu.
      const jeu2 = jeu; jeu2.regler(jeu2.call('import', { text: fs.readFileSync(path.join(dossier, 'saison-promesse.json'), 'utf8') }));
      const p = lettres(jeu2).find(x => x.type === 'arrivee_promesse');
      console.log('VRAI réponses', JSON.stringify(p.reponses.map(r => [r.id, r.genre, r.disponible])), 'adjoint', p.adjoint);
      m = jeu2.regler(jeu2.call('club_mail_reply', { id: p.id, choice: choix }));
      for (let i = 0; i < 60 && !lettres(jeu2).some(x => x.type === 'arrivee_bilan'); i++) m = suivant(jeu2, m);
      garder(jeu2, 'saison-bilan');
      fs.writeFileSync(path.join(sortie, 'mails-bilan.json'), JSON.stringify(lettres(jeu2).filter(x => x.type === 'arrivee_bilan'), null, 1));
      console.log('VRAI bilan', m.meta.calendarToday, lettres(jeu2).some(x => x.type === 'arrivee_bilan'));
    }
  } catch (e) { console.log('VRAI-ECHEC', nom, e.stack); process.exitCode = 1; } finally { jeu.fermer(); }
}
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'essai-arrivee.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_ACCUEIL_GABI: '0', CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_ARRIVEE_OUTPUT: sortie, CD_ARRIVEE_MOMENTS: dossier }, encoding: 'utf8', timeout: 1500000, maxBuffer: 1 << 28 });
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^VRAI|FAIL|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 200).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
if (r.error || !/VRAI FIN/.test(j) || /SCRIPT ERROR|FAIL/.test(j)) process.exitCode = 1;
