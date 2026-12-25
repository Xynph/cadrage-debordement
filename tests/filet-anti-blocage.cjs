'use strict';
// Filet anti-blocage (native/engine/filet-anti-blocage.cjs, worker.cjs) : une action qui mène à une carrière que le contrôle
// de la sauvegarde refuse ne reste plus au journal. Avant : la décision passait, puis chaque « Sauvegarder », chaque fin de
// semaine et la fermeture étaient refusés (« données de carrière incohérentes », sans dire qui ni quoi), et relancer le
// jeu rejouait la décision. Le défaut est un vrai défaut passé, remis ici tel qu'il était : un dilemme pousse la
// satisfaction d'un joueur au-dessus de 95 (corrigé par #2007 ; le bornage de fin de commande est retiré du module pour ce
// test seulement, tout le reste est le moteur du jeu : décision par sa commande, journal, fin de journée, relance).
//   1. décision fautive : contrôlée après sa réponse, annulée, retirée du journal ; le refus nomme le joueur et la
//      grandeur, le détail est gardé dans un fichier ; la carrière continue (jours, Sauvegarder, relance) ;
//   2. contrôle fait plus tard (« Sauvegarder » ou journée suivante avant le contrôle au repos) : retour au dernier état
//      enregistrable, pas de carrière bloquée ;
//   3. carrière déjà figée par le moteur d'avant (CD_FILET=0 pour l'écrire) : elle repart au chargement.
// Une seule carrière Monde ouverte à la fois, tas plafonné comme dans le jeu (engine_bridge.gd).
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, before, after } = require('node:test');

// Le défaut d'avant #2007, remis pour ce test : plus de bornage de la satisfaction en fin de commande.
const dilemmes = require('../native/engine/dilemmes-carriere.cjs');
const BORNAGE = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}';
const source = dilemmes.factory.toString();
assert.ok(source.includes(BORNAGE), 'bornage de #2007 retrouvé dans dilemmes-carriere.cjs');
dilemmes.factory = new Function('return (' + source.replace(BORNAGE, 'finally{touches.clear();}') + ')')();

const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const OPTIONS = { journal: true, deferredCommits: true, lightErrors: true, testVm: true, dilemmes: true };
const dossier = dir => path.join(dir, 'PrototypeGodot');
const lignes = dir => {
  try { return fs.readFileSync(path.join(dossier(dir), J.FILE), 'utf8').split('\n').filter(Boolean).length; }
  catch (error) { if (error.code === 'ENOENT') return 0; throw error; }
};
const fichiers = (dir, debut) => fs.readdirSync(dossier(dir)).filter(f => f.startsWith(debut));
const vm = (jeu, code) => jeu.bridge.vm.run(code);
// Le joueur du dilemme : nom et satisfaction.
const joueur = jeu => JSON.parse(vm(jeu, '(()=>{const d=S.dilemmes.dossiers[0],p=S.clubs[S.club].players.find(x=>x.id===d.acteurs.joueur.id);return JSON.stringify({nom:p.name,club:S.clubs[S.club].name,satisfaction:p.satisfaction.score,etat:d.etat,id:d.id})})()'));
const jour = (jeu, model) => jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));

let racine, origine;
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-filet-'));
  origine = path.join(racine, 'origine');
  const jeu = M.ouvrir({ dataDir: origine, ...OPTIONS });
  try {
    M.creer(jeu);
    // Dilemme « alerte médicale » ouvert sur le meilleur joueur, satisfait à 93 : « le faire jouer » ajoute 4 (97 > 95).
    vm(jeu, `(()=>{const L=[...S.clubs[S.club].players].sort((a,b)=>b.rating-a.rating),j=L[0],t=L[20];
      ensureSatisfaction(j).score=93;ensureSatisfaction(t).score=65;const a=p=>({id:p.id,name:p.name,age:p.age});
      CDDilemmes.ouvrir(S,'alerte_medicale',{acteurs:{joueur:a(j),autre:a(t)},faits:{}},CDWorldCareer.calendarToday(S));})()`);
    jeu.call('save');
    jeu.bridge.handle.flush();
    assert.equal(jeu.brut('snapshot').ok, true);
  } finally { jeu.bridge.close(); }
});
after(() => { delete process.env.CD_FILET; if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

let copies = 0;
function ouvrir(dir = null) {
  if (!dir) { dir = path.join(racine, 'copie-' + (++copies)); fs.cpSync(origine, dir, { recursive: true }); }
  fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true });
  return M.ouvrir({ dataDir: dir, ...OPTIONS });
}
// Plusieurs jours, contrôle au repos après chacun, sans aucun refus.
function avancer(jeu, model, jours) {
  for (let n = 0; n < jours; n++) {
    model = jour(jeu, model);
    jeu.bridge.handle.flush();
    const suite = jeu.brut('snapshot');
    assert.equal(suite.ok, true, 'jour ' + (n + 1) + ' : ' + suite.error);
  }
  return model;
}

test('Décision fautive : annulée après sa réponse, retirée du journal, nommée ; la carrière continue', { timeout: 900000 }, () => {
  let jeu = ouvrir();
  const dir = jeu.dataDir;
  try {
    let model = jeu.call('snapshot');
    const avant = joueur(jeu), notees = lignes(dir), date = model.meta.calendarToday;
    assert.equal(avant.satisfaction, 93);
    const reponse = jeu.brut('dilemme_decider', { id: avant.id, choix: 'jouer' });
    assert.equal(reponse.ok, true, reponse.error);
    assert.equal(joueur(jeu).satisfaction, 97, 'le défaut est bien là : valeur hors de la plage de la sauvegarde');
    assert.equal(lignes(dir), notees + 1, 'décision notée au journal avant sa réponse');
    // Au repos (après la réponse) : contrôle, décision annulée, ligne retirée.
    jeu.bridge.handle.flush();
    assert.deepEqual(joueur(jeu), avant, 'carrière d’avant la décision');
    assert.equal(lignes(dir), notees, 'ligne de la décision retirée du journal');
    const refus = jeu.brut('snapshot');
    assert.equal(refus.ok, false, 'la commande suivante dit le refus');
    assert.match(refus.error, /dernière décision n’a pas pu être enregistrée ; elle est annulée/);
    assert.ok(refus.error.includes(avant.nom), 'le joueur est nommé : ' + refus.error);
    assert.match(refus.error, /satisfaction à 97/);
    // Fenêtre du jeu : titre et texte à part, sans nom de fichier ni mot technique.
    const { titre, erreur, texte } = refus.model.meta.annulation;
    assert.equal(titre, 'Retour en arrière');
    assert.equal(erreur, refus.error);
    assert.equal(texte.replaceAll('\n\n', ' '), refus.error);
    assert.doesNotMatch(refus.error, /\.json|incohérent|valeur|données|dilemme_/i);
    assert.equal(refus.model.meta.calendarToday, date);
    // Fichier de diagnostic : lieu exact et action annulée.
    const diagnostics = fichiers(dir, 'diagnostic-blocage-');
    assert.equal(diagnostics.length, 1);
    const rapport = JSON.parse(fs.readFileSync(path.join(dossier(dir), diagnostics[0]), 'utf8'));
    assert.equal(rapport.lieu.joueur, avant.nom);
    assert.equal(rapport.lieu.club, avant.club);
    assert.match(rapport.lieu.chemin, /^clubs\[\d+\]\.players\[\d+\]\.satisfaction\.score$/);
    assert.equal(rapport.lieu.valeur, '97');
    assert.deepEqual(rapport.retour.actionsAnnulees.map(a => a.c), ['dilemme_decider']);
    // La carrière continue : une semaine entière, « Sauvegarder », relance.
    assert.equal(jeu.call('snapshot').meta.annulation, undefined, 'dite une seule fois');
    model = avancer(jeu, jeu.regler(jeu.call('snapshot')), 8);
    assert.notEqual(model.meta.calendarToday, date);
    const sauvegarde = jeu.brut('save');
    assert.equal(sauvegarde.ok, true, sauvegarde.error);
    jeu.bridge.close();
    jeu = ouvrir(dir);
    model = jeu.call('snapshot');
    assert.equal(joueur(jeu).satisfaction, 93);
    assert.equal(model.meta.autosave.notice?.alert === true, false, 'rien à signaler à la relance');
    assert.equal(jeu.brut('save').ok, true);
  } finally { jeu.fermer(); }
});

test('Contrôle fait plus tard (« Sauvegarder », journée suivante) : retour au dernier état enregistrable', { timeout: 900000 }, () => {
  const jeu = ouvrir();
  const dir = jeu.dataDir;
  try {
    let model = jeu.call('snapshot');
    const avant = joueur(jeu), notees = lignes(dir), date = model.meta.calendarToday;
    // « Sauvegarder » avant le contrôle au repos : refusé une fois, la décision fautive est annulée.
    assert.equal(jeu.brut('dilemme_decider', { id: avant.id, choix: 'jouer' }).ok, true);
    let refus = jeu.brut('save');
    assert.equal(refus.ok, false);
    assert.ok(refus.error.includes(avant.nom) && /satisfaction/.test(refus.error), refus.error);
    assert.deepEqual(joueur(jeu), avant);
    assert.equal(lignes(dir), notees);
    assert.equal(refus.model.meta.calendarToday, date);
    let sauvegarde = jeu.brut('save');
    assert.equal(sauvegarde.ok, true, 'la sauvegarde suivante passe : ' + sauvegarde.error);
    // Décision fautive puis journée, sans repos entre les deux : la décision est contrôlée avant, la journée n'est pas jouée.
    const depart = lignes(dir);
    assert.equal(jeu.brut('dilemme_decider', { id: avant.id, choix: 'jouer' }).ok, true);
    refus = jeu.brut('advance_day', { fromDate: date });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /dernière décision n’a pas pu être enregistrée ; elle est annulée/);
    assert.equal(refus.model.meta.calendarToday, date);
    assert.equal(lignes(dir), depart);
    // Décision fautive puis une autre décision, sans repos entre les deux : les deux sont annulées ensemble.
    const base = lignes(dir);
    assert.equal(jeu.brut('dilemme_decider', { id: avant.id, choix: 'jouer' }).ok, true);
    const { attack, defense } = jeu.call('snapshot').tactics;
    const suivant = jeu.brut('set_tactics', { attack, defense });
    assert.equal(suivant.ok, true, suivant.error);
    assert.equal(lignes(dir), base + 2);
    jeu.bridge.handle.flush();
    refus = jeu.brut('snapshot');
    assert.equal(refus.ok, false);
    assert.match(refus.error, /n’(a|ont) pas pu être enregistrées? ; elles? (est|sont) annulées?/);
    assert.match(refus.error, /2 dernières actions/);
    assert.ok(refus.error.includes(avant.nom), refus.error);
    assert.equal(refus.model.meta.calendarToday, date, 'retour au jour de départ');
    assert.deepEqual(joueur(jeu), avant);
    assert.equal(lignes(dir), base);
    const rapports = fichiers(dir, 'diagnostic-blocage-').map(f => JSON.parse(fs.readFileSync(path.join(dossier(dir), f), 'utf8')));
    assert.deepEqual(rapports[rapports.length - 1].retour.actionsAnnulees.map(a => a.c), ['dilemme_decider', 'set_tactics']);
    // La carrière continue.
    model = avancer(jeu, jeu.regler(jeu.call('snapshot')), 2);
    sauvegarde = jeu.brut('save');
    assert.equal(sauvegarde.ok, true, sauvegarde.error);
  } finally { jeu.fermer(); }
});

test('Carrière déjà figée par le moteur d’avant : elle repart au chargement, la suite du journal est conservée', { timeout: 900000 }, () => {
  // Moteur d'avant le filet : une journée, la décision fautive, une journée ; « Sauvegarder » refusé, fermeture sans sauvegarde.
  process.env.CD_FILET = '0';
  let jeu = ouvrir();
  const dir = jeu.dataDir;
  let avant, lendemain;
  try {
    let model = jour(jeu, jeu.call('snapshot'));
    jeu.bridge.handle.flush();
    lendemain = model.meta.calendarToday;
    avant = joueur(jeu);
    assert.equal(avant.etat, 'ouvert');
    assert.equal(jeu.brut('dilemme_decider', { id: avant.id, choix: 'jouer' }).ok, true);
    jeu.bridge.handle.flush();
    assert.equal(jeu.brut('snapshot').ok, true, 'moteur d’avant : la décision fautive reste');
    model = jour(jeu, jeu.call('snapshot'));
    jeu.bridge.handle.flush();
    const fige = jeu.brut('save');
    assert.equal(fige.ok, false, 'moteur d’avant : « Sauvegarder » refusé');
    assert.equal(fige.error, 'Le fichier contient des données de carrière incohérentes.', 'moteur d’avant : refus muet');
  } finally { jeu.bridge.close(); delete process.env.CD_FILET; }
  const notees = lignes(dir);
  assert.ok(notees >= 4, 'journal gardé avec la décision fautive (' + notees + ' lignes)');
  // Après la mise à jour : reprise jusqu'à la dernière action enregistrable.
  jeu = ouvrir(dir);
  try {
    const model = jeu.call('snapshot');
    assert.equal(model.meta.calendarToday, lendemain, 'la journée d’avant la décision fautive est gardée');
    assert.deepEqual(joueur(jeu), avant, 'décision fautive non reprise');
    const avis = model.meta.autosave.notice;
    assert.equal(avis.alert, true);
    assert.equal(avis.replayed, 1);
    assert.ok(avis.text.includes(avant.nom) && /satisfaction/.test(avis.text), avis.text);
    assert.equal(fichiers(dir, 'journal-non-rejoue-').length, 1, 'suite du journal conservée à part');
    assert.ok(fichiers(dir, 'diagnostic-blocage-').length >= 1);
    const sauvegarde = jeu.brut('save');
    assert.equal(sauvegarde.ok, true, sauvegarde.error);
    avancer(jeu, jeu.regler(jeu.call('snapshot')), 2);
  } finally { jeu.fermer(); }
});
