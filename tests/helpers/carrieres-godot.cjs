'use strict';
// Carrières Monde partagées par plusieurs suites Godot (25/12/2026) : une vingtaine de suites de match rejouaient chacune la
// même carrière (même graine, même club, mêmes commandes : même sauvegarde au bit près) avant d'ouvrir le jeu.
// ci/run-godot-suites.sh les prépare une fois par lot dans CD_CARRIERES_GODOT (dossier du lancement, supprimé à la fin : jamais
// périmé), hors du délai des suites ; chaque suite lit la sauvegarde ou reçoit une copie du dossier. Sans ce dossier (lancement
// local d'une suite) ou s'il manque, la suite prépare elle-même la carrière, par le même code.
//   node tests/helpers/carrieres-godot.cjs --liste <fichier-des-suites>      groupes à préparer : « nom<TAB>première suite »
//   node tests/helpers/carrieres-godot.cjs --preparer <groupe> <dossier>     prépare un groupe
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const GROUPES = {
  // Club 0, graine 7, jour du premier match, feuille valide (matchs en direct, horloge du 14/11/2023).
  //   monde.json ; sans-vagues.json : la même, sans vague de finisseurs préparée.
  direct: {
    suites: ['2d-seul', 'annonces-synchro', 'arrets-ecran', 'direct-da', 'fil-apres-temps-fort', 'grands-moments', 'liaison-monde', 'pelouse-vide', 'score-essai',
      'temps-forts'].map(n => 'tests/godot-match-' + n + '.cjs').concat(['conseil-adjoint', 'consignes-match', 'cris-banc', 'menu-joueur-match', 'multiplex-b',
      'planche-carte-joueur', 'planche-direct-2d', 'planche-direct-stat-periodes', 'planche-direct-tableau', 'poste-carte-survol'].map(n => 'tests/godot-' + n + '.cjs')),
    preparer(dossier, travail) {
      const { createBridge } = require('../../native/engine/worker.cjs'), { settleClubMeetings } = require('./club-meetings.cjs');
      const bridge = createBridge({ dataDir: travail, seed: 7, now: 1700000000000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true });
      let id = 0;
      const call = (command, payload = {}) => { const r = bridge.handle({ id: ++id, command, payload }); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
      let model = call('new_career', { mode: 'world-champ', club: 0 });
      for (let day = 0; day < 150; day++) { model = settleClubMeetings(model, call); if (model.meta.calendarCadence?.matchReady) break; model = call('advance_day', { fromDate: model.meta.calendarToday }); }
      assert.equal(model.meta.calendarCadence?.matchReady, true, 'jour du premier match atteint (' + model.meta.calendarToday + ')');
      model = settleClubMeetings(model, call); model = call('auto_lineup'); if (!model.selection?.valid) call('promote_cover', { confirmed: true });
      fs.writeFileSync(path.join(dossier, 'monde.json'), call('export').meta.exportText);
      call('finisseurs_plan', { plan: 'base', vagues: [] });
      fs.writeFileSync(path.join(dossier, 'sans-vagues.json'), call('export').meta.exportText);
      bridge.close();
    },
  },
  // Même club et même graine, horloge des aides Monde (15/11/2026) : jour du premier match, feuille valide.
  'direct-2026': {
    suites: ['consignes-express', 'finisseurs', 'match-pause-barre', 'match-stats-direct', 'nuit10-match'].map(n => 'tests/godot-' + n + '.cjs'),
    preparer(dossier, travail) {
      const M = require('./carriere-monde.cjs'), jeu = M.ouvrir({ dataDir: travail, seed: 7 });
      let model = M.jusquAuMatch(jeu, M.creer(jeu, 0));
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      if (!model.selection.valid) model = jeu.call('promote_cover', { confirmed: true });
      fs.writeFileSync(path.join(dossier, 'monde.json'), jeu.call('export').meta.exportText);
      jeu.fermer();
    },
  },
  // Club 102, jour du premier match, feuille valide, partie enregistrée : profil/ (dossier de données complet).
  'jour-de-match': {
    suites: ['avis-staff', 'banc-lisible', 'fenetre-equipe'].map(n => 'tests/godot-' + n + '.cjs'),
    preparer(dossier) {
      const M = require('./carriere-monde.cjs'), jeu = M.ouvrir({ dataDir: path.join(dossier, 'profil'), mandatoryPress: false });
      let m = M.jusquAuMatch(jeu, M.creer(jeu, 102));
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
      jeu.fermer();
    },
  },
  // Club 102, deux matchs joués, jour du troisième : profil/ et recent.json (faits récents de l'adversaire, lus au jour du match).
  'deux-matchs': {
    suites: ['forme-adverse', 'meteo-vent'].map(n => 'tests/godot-' + n + '.cjs'),
    preparer(dossier) {
      const M = require('./carriere-monde.cjs'), jeu = M.ouvrir({ dataDir: path.join(dossier, 'profil'), mandatoryPress: false });
      let m = M.jusquAuMatch(jeu, M.jouer(jeu, M.creer(jeu, 102), 2));
      fs.writeFileSync(path.join(dossier, 'recent.json'), JSON.stringify(m.decisions?.preparation?.recent || null));
      if (!m.selection.valid) m = jeu.call('auto_lineup');
      if (!m.selection.valid) m = jeu.call('promote_cover', { confirmed: true });
      jeu.call('save');
      jeu.fermer();
    },
  },
  // Club 90 (Nationale), jour du premier match, pilier gauche de remplacement manquant : feuille à 22.
  'feuille-a-22': {
    suites: ['delegation-qui-mene', 'feuille-espoir', 'qui-mene-barre', 'retouches-coherence'].map(n => 'tests/godot-' + n + '.cjs'),
    preparer(dossier, travail) {
      const M = require('./carriere-monde.cjs'), jeu = M.ouvrir({ dataDir: travail, testVm: true });
      const model = M.jusquAuMatch(jeu, M.creer(jeu, 90));
      jeu.bridge.vm.run(`(()=>{const c=S.clubs[S.club],starter=S.lineup[0];for(const p of c.players)if(p.id!==starter&&(p.pos==='Pilier gauche'||p.nationaleQualifications?.includes('Pilier gauche')))p.injury=3;S.reserves[1]=null;S.trained=true;})()`);
      const feuille = jeu.call('snapshot');
      assert.deepEqual(feuille.selection.reducedBench, { size: 22, vacantNumber: 17 }, 'feuille à 22 au jour du match');
      assert.ok(feuille.selection.espoirs?.available, 'un espoir est proposé');
      assert.ok(model.next);
      fs.writeFileSync(path.join(dossier, 'monde.json'), jeu.call('export').meta.exportText);
      jeu.fermer();
    },
  },
  // Club 5, premier jour où le dossier adverse est rempli (au plus tard le jour du match).
  'dossier-adverse': {
    suites: ['preparation-ecran', 'preparation-tabs'].map(n => 'tests/godot-' + n + '.cjs'),
    preparer(dossier, travail) {
      const M = require('./carriere-monde.cjs'), jeu = M.ouvrir({ dataDir: travail, mandatoryPress: false });
      let m = M.creer(jeu, 5);
      for (let j = 0; j < 150; j++) { m = jeu.regler(m); const p = m.decisions?.preparation; if ((p && Object.keys(p).length) || m.meta.calendarCadence?.matchReady) break; m = jeu.call('advance_day', { fromDate: m.meta.calendarToday }); }
      assert.ok(m.decisions?.preparation && Object.keys(m.decisions.preparation).length, 'dossier adverse rempli avant le match');
      fs.writeFileSync(path.join(dossier, 'monde.json'), jeu.call('export').meta.exportText);
      jeu.fermer();
    },
  },
};

// La règle de composition (ci/suite-tmp.sh) change la carrière : elle fait partie du nom du dossier.
const nomDossier = groupe => groupe + '-feuille' + (process.env.CD_HARNAIS_FEUILLE_HISTORIQUE || '');

// Prépare `groupe` dans base/ (écrit à côté puis renommé : jamais lu à moitié écrit) et rend le dossier.
function preparer(groupe, base) {
  if (!GROUPES[groupe]) throw Error('Carrière partagée inconnue : ' + groupe);
  const cible = path.join(base, nomDossier(groupe));
  if (fs.existsSync(cible)) return cible;
  fs.mkdirSync(base, { recursive: true });
  const encours = fs.mkdtempSync(cible + '.en-cours-'), travail = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-carriere-'));
  try {
    GROUPES[groupe].preparer(encours, travail);
    fs.renameSync(encours, cible);
  } finally {
    fs.rmSync(travail, { recursive: true, force: true });
    fs.rmSync(encours, { recursive: true, force: true });
  }
  return cible;
}

let prive = null;
// Dossier de la carrière du groupe, en lecture seule pour la suite (copier() pour un profil que le jeu modifie).
function dossier(groupe) {
  const partage = process.env.CD_CARRIERES_GODOT;
  if (partage && fs.existsSync(path.join(partage, nomDossier(groupe)))) return path.join(partage, nomDossier(groupe));
  if (!prive) {
    prive = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-carrieres-godot-'));
    process.on('exit', () => fs.rmSync(prive, { recursive: true, force: true }));
  }
  const cible = path.join(prive, nomDossier(groupe));
  if (fs.existsSync(cible)) return cible;
  // Processus à part : la mémoire du moteur est rendue avant que Godot démarre.
  const r = spawnSync(process.execPath, [__filename, '--preparer', groupe, prive], { encoding: 'utf8', windowsHide: true });
  if (r.status !== 0) throw Error('Préparation « ' + groupe + ' » en échec : ' + (r.error?.message || r.stdout + r.stderr));
  return cible;
}
const fichier = (groupe, nom = 'monde.json') => path.join(dossier(groupe), nom);
const texte = (groupe, nom) => fs.readFileSync(fichier(groupe, nom), 'utf8');
const copier = (groupe, nom, cible) => fs.cpSync(fichier(groupe, nom), cible, { recursive: true });

module.exports = { GROUPES, preparer, fichier, texte, copier };

if (require.main === module) {
  const [action, a, b] = process.argv.slice(2);
  if (action === '--liste') {
    const suites = fs.readFileSync(a, 'utf8').split(/\r?\n/).filter(Boolean);
    for (const [nom, g] of Object.entries(GROUPES)) { const f = suites.find(s => g.suites.includes(s)); if (f) console.log(nom + '\t' + f); }
  } else if (action === '--preparer' && b) {
    preparer(a, b);
    process.exit(0);
  } else { console.error('Usage : --liste <fichier-des-suites> | --preparer <groupe> <dossier>'); process.exit(2); }
}
