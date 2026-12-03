'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  // accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
  const { pilier, titulaire } = jeu.run(`(() => {
    beginMatch(); pauseMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    l.minute = 50;
    const banc = sh.bench.slice(), titulaire = sh.on[0];
    const pilier = banc.find(id => slotEligible(matchPlayer(l, side, id), 0));
    for (const [indice, slot] of [[0, 1], [2, 2], [3, 3], [4, 5], [5, 8], [6, 9], [7, 12]]) {
      const sortant = sh.on[slot];
      if (!makeSub(l, side, slot, banc[indice])) throw Error('entrée refusée au poste ' + (slot + 1));
      if (makeSub(l, side, slot, sortant)) throw Error('retour tactique accepté au poste ' + (slot + 1));
    }
    validateCareer(S);
    return { pilier, titulaire };
  })()`);
  // accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
  assert.ok(pilier, 'un pilier frais reste disponible');
  let { live } = jeu.command('snapshot');
  assert.equal(live.remplacementsRestants, 1);
  assert.ok(live.substitutions[0].inIds.includes(pilier), 'le moteur autorise le pilier au n°1');
  assert.ok(!live.substitutions[1].inIds.includes(pilier), 'le moteur refuse ce pilier au n°2');
  assert.equal(jeu.run(`makeSub(S.live, S.live.userSide, 0, ${JSON.stringify(pilier)})`), true);
  live = jeu.command('snapshot').live;
  assert.equal(live.remplacementsRestants, 0);
  assert.equal(live.retoursTactiquesRestants, 0);
  assert.ok(live.substitutions.every(s => s.inIds.length === 0), 'aucun neuvième changement proposé hors Règle 3');
  assert.equal(jeu.run(`makeSub(S.live, S.live.userSide, 0, ${JSON.stringify(titulaire)})`), false,
    'le neuvième changement est refusé même au poste du pilier sorti');

  // Contrat de la vue, contrôlé sur son code puisque cette suite Node ne lance pas Godot.
  const lire = fichier => fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual', fichier), 'utf8');
  const pastilles = lire('match_banc_pastilles.gd');
  const etat = pastilles.split('static func etat_dispo(')[1].split('\n# ---')[0];
  assert.match(etat, /live\.get\("substitutions"\)/, 'le gris du banc doit lire les autorisations du moteur, même après huit opérations');
  assert.match(etat, /option\.get\("slot", -1\)/, 'le gris dépend du poste choisi');
  assert.match(lire('match_equipe_composition.gd'), /Pastilles\.etat_dispo\(joueur, _live\(\), poste_choisi\)/);
  assert.match(lire('match_between_xv.gd'), /Pastilles\.etat_dispo\(joueur, live, changement_poste\)/);
  // accord du directeur, 03/12 : 8 remplacements définitifs (décision de Léo)
  console.log('Banc : huitième changement au poste, retour tactique et neuvième changement refusés');
} finally {
  jeu.close();
}
