'use strict';
// Crée une partie « d'avant la composition comme FM » avec le code de <racine> (un checkout de la base, ou ce dépôt
// faute de base) : carrière Monde ouverte au jour d'un match, sans réglage de feuille, enregistrée dans <dossier>.
// usage : node tests/helpers/ancienne-partie.cjs <racine> <dossier> <manuel|durable|manuel-match|durable-match>
//  manuel  : la case « Confier aussi la composition » d'un match délégué cochée (matchLineup), délégation permanente non ;
//  durable : la délégation permanente de la composition cochée par le joueur (set_delegation lineup) ;
//  *-match : même réglage, partie enregistrée en plein match délégué (composition confiée au staff pour ce match),
//            comme l'écrivait une version précédente du jeu (sans l'état d'avant le coup d'envoi).
// Sortie : une ligne JSON {feuille:[23 ids], delegation:{…}, live}.
// Préparation unique (tests/helpers/carrieres-preparees.cjs) : cas « depart » = la carrière menée au jour du match puis
// enregistrée, sans réglage ; `--depuis-depart` : <dossier> contient déjà cette carrière, rouverte au lieu d'être rejouée.
const path = require('node:path');
const assert = require('node:assert/strict');
const [racine, dossier, cas] = process.argv.slice(2);
const depuisDepart = process.argv.includes('--depuis-depart');
const enMatch = cas.endsWith('-match');
// Écriture en plein match d'une version précédente : la reprise avant le coup d'envoi éteinte.
if (enMatch) process.env.CD_REPRISE_AVANT_MATCH = '0';
const M = require(path.resolve(racine, 'tests/helpers/carriere-monde.cjs'));
const jeu = M.ouvrir({ dataDir: dossier, testVm: true });
try {
  if (cas === 'depart') {
    const depart = M.jusquAuMatch(jeu, M.creer(jeu, 102));
    assert.ok(depart.next, 'jour du match');
    jeu.call('save');
    return; // module CommonJS : fin du script, `finally` ferme le jeu
  }
  let model = depuisDepart ? jeu.call('snapshot') : M.jusquAuMatch(jeu, M.creer(jeu, 102));
  if (depuisDepart) assert.ok(model.next && model.meta.calendarCadence?.matchReady, 'carrière de départ rouverte au jour du match');
  model = jeu.call('auto_lineup');
  assert.equal(model.selection.valid, true, 'feuille complète avant le trou');
  if (cas.startsWith('durable')) jeu.call('set_delegation', { key: 'lineup', enabled: true });
  else jeu.bridge.vm.run('S.manager.delegation.matchLineup=true;');
  if (enMatch) {
    model = jeu.call('begin_match', { delegated: true, composition: true });
    assert.ok(model.live, 'match délégué en cours');
  } else {
    // Un titulaire retiré : feuille à 22/23 le jour du match (la réparation « historique » du chargement le comblerait).
    jeu.call('set_lineup', { slot: 3, playerId: null });
  }
  jeu.call('save');
  const etat = JSON.parse(jeu.bridge.vm.run('JSON.stringify({feuille:[...S.lineup,...S.reserves],delegation:S.manager.delegation,live:!!S.live,date:CDWorldCareer.userFixture(S).date,aujourdhui:CDWorldCareer.calendarToday(S)})'));
  assert.equal(etat.delegation.feuille, undefined, 'partie sans réglage de feuille');
  assert.equal(etat.date, etat.aujourdhui, 'jour du match');
  process.stdout.write(JSON.stringify(etat) + '\n');
} finally { jeu.fermer(); }
