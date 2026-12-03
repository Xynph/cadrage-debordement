'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { context } = require('./monde-harness.cjs');

const jeu = context(4242, { club: 102 }).toMatch();
try {
  jeu.run(`beginMatch(); pauseMatch();
    var matchBanc = S.live, equipeBanc = matchBanc.userSide, feuilleBanc = matchBanc.sheets[equipeBanc];
    var entrantSecours = feuilleBanc.bench.find(id => matchPlayer(matchBanc, equipeBanc, id).fam >= 4);`);
  const secours = jeu.run('entrantSecours');
  assert.ok(secours, 'un arrière figure sur la feuille');
  const depart = jeu.command('snapshot').live;
  for (const option of depart.substitutions.slice(0, 3)) {
    assert.ok(option.inIds.length > 0, 'un spécialiste est disponible au n°' + (option.slot + 1));
    assert.ok(!option.inIds.includes(secours), 'l’arrière ne peut pas remplacer le spécialiste');
  }
  // Le pilier gauche et tous ses suppléants qualifiés sont blessés. Le manager doit pouvoir le relever.
  jeu.run(`for (const id of feuilleBanc.nominated) {
    const joueur = matchPlayer(matchBanc, equipeBanc, id);
    if (slotEligible(joueur, 0)) joueur.injury = 1;
  }`);
  const carence = jeu.command('snapshot').live.substitutions[0];
  assert.ok(carence.inIds.includes(secours), 'sans pilier gauche apte, le banc doit proposer un autre joueur');
  assert.ok(!(carence.nonQualifies || []).includes(secours), 'la pastille de refus disparaît pour le remplaçant autorisé');
  assert.equal(jeu.run('makeSub(matchBanc, equipeBanc, 0, entrantSecours)'), true, 'le moteur accepte le changement');
  assert.equal(jeu.run('feuilleBanc.on[0]'), secours);
  jeu.run("grantSetPiece(matchBanc, 'scrum', equipeBanc, 50, 'knock-on', 1 - equipeBanc)");
  assert.equal(jeu.run('feuilleBanc.front.uncontested'), true);
  assert.equal(jeu.run('matchBanc.uncontestedScrums[equipeBanc]'), 1);
  const minute = jeu.run('matchBanc.minute');
  jeu.run('matchBanc.paused = false; advanceRugby(matchBanc); validateCareer(S);');
  assert.ok(jeu.run('matchBanc.minute') > minute, 'le match continue après la mêlée simulée');
  for (const option of depart.substitutions.slice(0, 3)) {
    assert.ok(option.nonQualifies?.includes(secours), 'le modèle du banc distingue le refus « Pas 1re ligne »');
    assert.ok(option.inIds.every(id => !option.nonQualifies.includes(id)), 'aucun spécialiste proposé ne porte le refus');
  }
  const talonneur = depart.substitutions[1].inIds.find(id => !depart.substitutions[0].inIds.includes(id));
  assert.ok(talonneur, 'un talonneur est qualifié au n°2 uniquement parmi les deux postes');
  assert.ok(!depart.substitutions[0].nonQualifies.includes(talonneur), 'un talonneur reste un première ligne même au mauvais poste');
  // Contrat statique du dernier rafraîchissement des boutons 2D ; le rendu se vérifie dans la recette Godot.
  const composant = nom => fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual', nom), 'utf8');
  const pastilles = composant('match_banc_pastilles.gd');
  assert.match(pastilles, /joueur_id in option\.get\("nonQualifies", \[\]\):\s*id = "non_qualifie"\s*def = ETATS\[id\]/);
  assert.match(pastilles, /"non_qualifie": \{"mot": "Pas 1re ligne"/);
  const outils = composant('match_between_outils.gd');
  const blocage = outils.split('func _appliquer_blocage()')[1].split('\nstatic func ')[0];
  assert.match(blocage, /non_qualifie: bool = bouton\.get_meta\("etat_dispo", ""\) == "non_qualifie"\s*bouton\.disabled = bloque or non_qualifie/,
    'le rafraîchissement du banc 2D doit bloquer le clic sur « Pas 1re ligne »');
  console.log('Banc Monde : refus aux trois postes, secours autorisé, mêlée non disputée et poursuite validée.');
} finally {
  jeu.close();
}
