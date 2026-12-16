'use strict';
// Retour testeur « quelques incohérences en conférence (buteur-pilier) » (16/12/2026), carrière Monde : toute la banque
// de questions passe par la conférence, avant puis après un match. Le joueur affiché a le poste ou le rôle dont parle la
// question, le joueur nommé est celui de la carte et, après le match, il l'a joué. Une ligne de journal d'avant
// (sans « presseRoles ») garde l'ancien choix.
const assert = require('node:assert/strict');
const { test, before, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { releverDansLaVM, incoherences } = require('./helpers/roles-presse.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

let jeu, effectif, avant, apres, ancien;
const run = source => jeu.bridge.vm.run(source);
const relever = genre => JSON.parse(run('(' + releverDansLaVM + ')(' + JSON.stringify([genre]) + ',["normal","tendu"],true)'));
const fautes = lignes => lignes.map(l => ({ ...l, fautes: incoherences(l, effectif) })).filter(l => l.fautes.length)
  .map(l => l.fautes.join() + ' · ' + l.question + ' → ' + l.joueur.nom + ' (' + l.joueur.pos + ', ' + l.joueur.age + ' ans)');

before(() => {
  jeu = M.ouvrir({ testVm: true, deferredCommits: true, mandatoryPress: false, internationalCareer: false });
  let model = M.jusquAuMatch(jeu, M.creer(jeu, 29));
  effectif = JSON.parse(run('JSON.stringify(S.clubs[S.club].players.map(p=>p.name))'));
  avant = relever('prematch');
  M.jouerLeMatch(jeu, model, { delegue: false });
  model = skipMatchTalk(jeu.call('delegate'), jeu.call);
  if (model.live) skipMatchTalk(jeu.call('finish_round'), jeu.call);
  assert.equal(run('!!S.live?.finished&&S.worldMode.resultConfirmed===true'), true, 'match validé, après-match ouvert');
  apres = relever('postmatch');
  run('nativeAncienPresseRoles=true');
  ancien = relever('postmatch');
  run('delete globalThis.nativeAncienPresseRoles');
});
after(() => jeu?.fermer());

test('avant le match : chaque joueur affiché tient le rôle de la question', () => {
  assert.ok(avant.filter(l => l.joueur).length > 300, 'la banque affiche des joueurs');
  assert.deepEqual(fautes(avant), []);
});

test('après le match : rôle tenu et match joué', () => {
  assert.ok(apres.filter(l => l.joueur).length > 300, 'la banque affiche des joueurs');
  assert.deepEqual(fautes(apres), []);
});

test('une question sur le buteur montre le buteur, sur le capitaine le capitaine', () => {
  for (const [id, fait] of [['phase_finale-1-2', 'buteur'], ['vestiaire-1-0', 'capitaine'], ['discipline-0-1', 'capitaine']]) {
    const ligne = avant.find(l => l.id === id);
    assert.match(ligne.question, /buteur|capitaine/i);
    assert.equal(ligne.joueur?.[fait], true, ligne.question + ' → ' + ligne.joueur?.nom);
  }
});

test('journal d’avant la correction : l’ancien choix est gardé', () => {
  assert.ok(fautes(ancien).length > 0, 'sans le marqueur, le joueur est choisi comme avant');
});
