'use strict';
// Crée une partie « d'avant la composition comme FM » avec le code de <racine> (un checkout de la base, ou ce dépôt
// faute de base) : carrière Monde ouverte au jour d'un match, sans réglage de feuille, enregistrée dans <dossier>.
// usage : node tests/helpers/ancienne-partie.cjs <racine> <dossier> <manuel|durable>
//  manuel  : la case « Confier aussi la composition » d'un match délégué cochée (matchLineup), délégation permanente non ;
//  durable : la délégation permanente de la composition cochée par le joueur (set_delegation lineup).
// Sortie : une ligne JSON {feuille:[23 ids], delegation:{…}}.
const path = require('node:path');
const assert = require('node:assert/strict');
const [racine, dossier, cas] = process.argv.slice(2);
const M = require(path.resolve(racine, 'tests/helpers/carriere-monde.cjs'));
const jeu = M.ouvrir({ dataDir: dossier, testVm: true });
try {
  let model = M.jusquAuMatch(jeu, M.creer(jeu, 102));
  model = jeu.call('auto_lineup');
  assert.equal(model.selection.valid, true, 'feuille complète avant le trou');
  if (cas === 'durable') jeu.call('set_delegation', { key: 'lineup', enabled: true });
  else jeu.bridge.vm.run('S.manager.delegation.matchLineup=true;');
  // Un titulaire retiré : feuille à 22/23 le jour du match (la réparation « historique » du chargement le comblerait).
  jeu.call('set_lineup', { slot: 3, playerId: null });
  jeu.call('save');
  const etat = JSON.parse(jeu.bridge.vm.run('JSON.stringify({feuille:[...S.lineup,...S.reserves],delegation:S.manager.delegation,date:CDWorldCareer.userFixture(S).date,aujourdhui:CDWorldCareer.calendarToday(S)})'));
  assert.equal(etat.delegation.feuille, undefined, 'partie sans réglage de feuille');
  assert.equal(etat.date, etat.aujourdhui, 'jour du match');
  process.stdout.write(JSON.stringify(etat) + '\n');
} finally { jeu.fermer(); }
