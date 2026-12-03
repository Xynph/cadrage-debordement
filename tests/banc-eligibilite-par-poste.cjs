'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  const pilier = jeu.run(`(() => {
    beginMatch(); pauseMatch();
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    l.minute = 50;
    const pilier = sh.bench.find(id => slotEligible(matchPlayer(l, side, id), 0));
    for (const slot of [3, 4, 5, 6]) {
      const sortant = sh.on[slot];
      const entrant = eligibleChanges(l, side, slot).find(p => p.id !== pilier && !sh.used.includes(p.id));
      if (!entrant || !makeSub(l, side, slot, entrant.id) || !makeSub(l, side, slot, sortant)) throw Error('allers-retours impossibles');
    }
    validateCareer(S);
    return pilier;
  })()`);
  assert.ok(pilier, 'un pilier frais reste disponible');
  const { live } = jeu.command('snapshot');
  assert.equal(live.remplacementsRestants, 0);
  assert.equal(live.retoursTactiquesRestants, 0);
  assert.ok(live.substitutions[0].inIds.includes(pilier), 'le moteur autorise le pilier au n°1');
  assert.ok(!live.substitutions[1].inIds.includes(pilier), 'le moteur refuse ce pilier au n°2');
  assert.equal(jeu.run(`makeSub(S.live, S.live.userSide, 0, ${JSON.stringify(pilier)})`), true);

  // Contrat de la vue, contrôlé sur son code puisque cette suite Node ne lance pas Godot.
  const lire = fichier => fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual', fichier), 'utf8');
  const pastilles = lire('match_banc_pastilles.gd');
  const etat = pastilles.split('static func etat_dispo(')[1].split('\n# ---')[0];
  assert.match(etat, /live\.get\("substitutions"\)/, 'le gris du banc doit lire les autorisations du moteur, même après huit opérations');
  assert.match(etat, /option\.get\("slot", -1\)/, 'le gris dépend du poste choisi');
  assert.match(lire('match_equipe_composition.gd'), /Pastilles\.etat_dispo\(joueur, _live\(\), poste_choisi\)/);
  assert.match(lire('match_between_xv.gd'), /Pastilles\.etat_dispo\(joueur, live, changement_poste\)/);
  console.log('Banc : le neuvième changement dépend du poste autorisé par le moteur');
} finally {
  jeu.close();
}
