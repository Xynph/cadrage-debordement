'use strict';
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const jeu = context(827381, { club: 68 }).toMatch();
const run = source => jeu.run(source);
try {
  run(`const l = S.live = createRugbyMatch(nextMatch(), null, false);
    l.worldContext = {competitionId:'jlo-d1', phase:'league'};
    const side = l.userSide, sh = l.sheets[side];
    const categories = CDWorldCareer.edition(S).registry.japanCategories;
    const categorie = (id, category) => { categories[id] = {category, basis:'estimated'}; };
    for (const sheet of l.sheets) sheet.nominated.forEach(id => categorie(id, 'A-1'));
    const exclu = sh.on[0];
    l.minute = 9;
    if (!giveMatchCard(l, side, exclu, 'yellow')) throw Error('jaune refusé');
    prepareFrontRows(l);
    const specialiste = sh.on[0], designe = sh.front.held[0];
    if (sh.front.uncontested || !designe) throw Error('spécialiste et joueur désigné requis');
    const poste = sh.on.findIndex((id, i) => i >= 3 && id && i !== designe.slot && slotEligible(matchPlayer(l, side, designe.id), i));
    const sortant = sh.on[poste], projection = () => CDWorldJapanQuota.matchChange(S, l, side, sortant, designe.id, poste);
    l.minute = 10;`);
  assert.equal(run('projection()'), true, 'le joueur désigné reste unique dans le XV projeté');
  run(`const autres = sh.on.filter(id => id && id !== specialiste && id !== sortant).slice(0, 6);
    const horsA1 = [exclu, specialiste, ...autres];
    horsA1.forEach(id => categorie(id, 'A-2'));
    CDWorldJapanQuota.validate(S);`);
  assert.equal(run('projection()'), false, 'le retour du pilier après le jaune ferait huit joueurs hors A-1');
  run("horsA1.forEach(id => categorie(id, 'A-1'))");
  assert.equal(run('makeSub(l, side, poste, designe.id)'), true);
  run('CDWorldJapanQuota.validate(S)');
  run("horsA1.forEach(id => categorie(id, 'A-2'))");
  assert.throws(() => run('CDWorldJapanQuota.validate(S)'), /retours de suspension hors quotas/,
    'le XV futur reste contrôlé après l’entrée du joueur désigné');
  run(`horsA1.forEach(id => categorie(id, 'A-1'));
    l.minute = 19; sh.cards = sh.cards.filter(c => c.until > 19);
    restoreRedReplacements(l, side); CDWorldJapanQuota.validate(S);`);
  assert.equal(run('activePlayers(l, side).length'), 15);
  assert.equal(run('sh.on[poste] === designe.id && sh.on.includes(exclu) && sh.on.includes(specialiste)'), true);
  console.log('League One : retour du désigné, quotas du futur XV et quinze joueurs après le jaune.');
} finally {
  jeu.close();
}
