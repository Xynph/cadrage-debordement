'use strict';
// Liste européenne validée (native/engine/liste-europe.cjs) : enregistrement, refus sans écriture, journal et rejeu à
// l'identique, saison suivante à refaire.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { after, before, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-liste-europe-'));
const options = { dataDir: dir, journal: true, savePolicy: 'mois', hebdomadaire: true, testVm: true };
let jeu, modele, ids;
const etat = () => JSON.parse(jeu.bridge.vm.run('JSON.stringify(S)'));
const journal = () => {
  const dossier = fs.existsSync(path.join(dir, 'PrototypeGodot')) ? path.join(dir, 'PrototypeGodot') : dir;
  return fs.readFileSync(path.join(dossier, 'journal-actions.jsonl'), 'utf8').trim().split('\n').slice(1).map(JSON.parse);
};
const valider = (registeredIds, competitionId = 'champions') => jeu.brut('epcr_validate', { registeredIds, competitionId });

before(() => {
  jeu = ouvrir(options);
  modele = creer(jeu, 0);
  ids = modele.squad.map(p => p.id);
});
after(() => { jeu?.fermer(); fs.rmSync(dir, { recursive: true, force: true }); });

test('Monde : sans validation, aucune liste ni aucun joueur inscrit d’office, rien dans la carrière', () => {
  assert.ok(ids.length > 42, 'effectif de plus de 42 joueurs');
  assert.deepEqual(ids, etat().clubs[etat().club].players.map(p => p.id), 'l’effectif projeté est celui de la carrière');
  assert.equal(modele.epcrPreparation.validated, null);
  assert.deepEqual(modele.epcrPreparation.registeredIds, []);
  assert.equal(Object.hasOwn(etat(), 'listeEurope'), false);
});

test('Une liste refusée par les règles n’est pas enregistrée et dit pourquoi', () => {
  const avant = etat(), lignes = journal().length;
  for (const [liste, coupe, raison] of [
    [ids.slice(0, 43), 'champions', '42 joueurs maximum'],
    [ids.slice(0, 9), 'champions', '10 premières lignes minimum'],
    [[], 'champions', '10 premières lignes minimum'],
    [[...ids.slice(0, 20), 'inconnu'], 'champions', 'Joueur hors de l’effectif'],
    [[...ids.slice(0, 20), ids[0]], 'champions', 'Joueur hors de l’effectif'],
    [ids.slice(0, 20), 'challenge', 'Hors coupe européenne'],
  ]) {
    const reponse = valider(liste, coupe);
    assert.equal(reponse.ok, false, raison);
    assert.equal(reponse.error, raison);
  }
  assert.deepEqual(etat(), avant);
  assert.equal(journal().length, lignes, 'un refus n’est pas noté au journal');
});

test('Valider enregistre la liste sans rien changer d’autre, et le journal la rejoue à l’identique', () => {
  const avant = etat();
  const reponse = valider(ids.slice(0, 42));
  assert.equal(reponse.ok, true, reponse.error);
  assert.deepEqual(reponse.model.epcrPreparation.validated, { ids: ids.slice(0, 42) });
  assert.deepEqual(reponse.model.epcrPreparation.registeredIds, ids.slice(0, 42));
  assert.deepEqual(reponse.model.lineup, modele.lineup, 'aucun effet sur la composition');
  const apres = etat();
  assert.deepEqual(apres.listeEurope, { version: 1, season: apres.season, club: apres.club, competitionId: 'champions', ids: ids.slice(0, 42) });
  const { listeEurope, ...reste } = apres;
  assert.deepEqual(reste, avant);

  // Une seconde validation remplace la première.
  assert.equal(valider(ids.slice(1, 40)).ok, true);
  const ligne = journal().at(-1);
  assert.equal(ligne.c, 'epcr_validate');
  assert.equal(ligne.listeEurope, 1);
  assert.equal(ligne.e, ligne.s, 'aucun tirage consommé');
  assert.ok(journal().filter(l => l.c !== 'epcr_validate').every(l => !Object.hasOwn(l, 'listeEurope')), 'aucune autre ligne ne change');

  const garde = etat();
  jeu.bridge.close();
  jeu = ouvrir(options);
  const relu = jeu.call('snapshot');
  assert.deepEqual(relu.epcrPreparation.validated, { ids: ids.slice(1, 40) });
  assert.deepEqual(etat(), garde, 'rejeu du journal : carrière identique');
});

test('Joueur parti : retiré de la liste montrée ; saison suivante ou autre club : liste à refaire', () => {
  const projeter = () => jeu.bridge.vm.run('JSON.stringify(nativeSystems.domain("listeEurope").project()??null)');
  const liste = JSON.parse(projeter());
  jeu.bridge.vm.run(`globalThis.parti=S.clubs[S.club].players.splice(S.clubs[S.club].players.findIndex(p=>p.id===${JSON.stringify(liste.ids[0])}),1)[0]`);
  assert.deepEqual(JSON.parse(projeter()).ids, liste.ids.slice(1));
  jeu.bridge.vm.run('S.clubs[S.club].players.unshift(globalThis.parti);S.season+=1');
  assert.equal(JSON.parse(projeter()), null);
  jeu.bridge.vm.run('S.season-=1;S.club+=1');
  assert.equal(JSON.parse(projeter()), null);
  jeu.bridge.vm.run('S.club-=1');
  assert.deepEqual(JSON.parse(projeter()), liste);
});
