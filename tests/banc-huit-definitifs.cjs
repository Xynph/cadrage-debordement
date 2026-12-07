'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

// Un club français en mode Monde. Le compteur, les propositions et la commande
// doivent s'accorder au premier changement comme au huitième.
const jeu = context(4242, { club: 0 }).toMatch();
try {
  jeu.run(`beginMatch(); pauseMatch();
    var directQuota = S.live, coteQuota = directQuota.userSide, feuilleQuota = directQuota.sheets[coteQuota];
    var bancQuota = [...feuilleQuota.bench], premierSorti = feuilleQuota.on[3];`);
  const banc = Array.from(jeu.run('bancQuota'));
  const postes = [1, 0, 2, 3, 5, 8, 9, 12];
  for (const [i, id] of banc.entries()) {
    const slot = postes[i];
    assert.equal(jeu.run(`makeSub(directQuota,coteQuota,${slot},${JSON.stringify(id)})`), true);
    if (slot === 3) {
      assert.equal(jeu.run('legalChange(directQuota,coteQuota,3,premierSorti)'), false,
        'le titulaire sorti tactiquement ne peut pas revenir');
    }
    assert.equal(jeu.command('snapshot').live.remplacementsRestants, 7 - i);
  }
  assert.ok(jeu.command('snapshot').live.substitutions.every(s => s.inIds.length === 0));
  assert.equal(jeu.run('makeSub(directQuota,coteQuota,3,premierSorti)'), false);
  // Le rouge de vingt minutes ouvre son propre poste à l'expiration.
  jeu.run(`directQuota.minute = 11;
    giveMatchCard(directQuota,coteQuota,feuilleQuota.on[3],'red20');
    directQuota.minute = 30;`);
  assert.equal(jeu.run('legalChange(directQuota,coteQuota,3,premierSorti)'), false);
  jeu.run('directQuota.minute = 31');
  assert.equal(jeu.run('makeSub(directQuota,coteQuota,3,premierSorti)'), true);
  assert.equal(jeu.command('snapshot').live.remplacementsRestants, 0);
  jeu.run('validateCareer(S)');
  console.log('Huit définitifs, aucun retour tactique, remplacement du rouge après vingt minutes.');
} finally {
  jeu.close();
}
