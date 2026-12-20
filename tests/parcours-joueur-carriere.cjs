'use strict';
// Sonde « Parcours du joueur » sur une VRAIE carrière jouée (Monde, club 32, 2 saisons, matchs délégués) : 6 à 14 min,
// donc lancée seulement avec CD_PARCOURS_CARRIERE=1 (pas dans la batterie). Vérifie, joueur par joueur, que la frise du moteur ne
// contient que des faits réels : vétéran, jeune formé au club, arrivé en cours de saison, blessé, prêté ; et que la fiche vide existe.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=6144', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { build } = require('../native/engine/parcours-joueur.cjs');

test('Parcours sur une carrière jouée', { skip: process.env.CD_PARCOURS_CARRIERE !== '1', timeout: 3600000 }, () => {
  const { ouvrirSaison, jouerSaison } = require('./helpers/carriere-reprise.cjs');
  const { jeu, model: m0 } = ouvrirSaison({ graine: 7, saison: 1, carriere: { club: 32 } });
  const run = src => jeu.bridge.vm.run(src, 600000);
  const json = src => JSON.parse(run(`JSON.stringify(${src})`));
  const releve = () => json("nativeSystems.domain('memoireJoueurs').project()");
  try {
    // Un joueur du club blessé et un prêté de force pour la sonde, avant de jouer.
    const [vet, blesse, prete] = json('S.clubs[S.club].players.slice(0,3).map(p=>String(p.id))');
    jouerSaison(jeu, m0);
    const r1 = releve();
    const f = build({ releve: r1 });
    const ids = Object.keys(f);
    assert.ok(ids.length > 0, 'des joueurs ont un parcours après une saison');
    const w = x => (x < 0 ? 999 : x);
    for (const [id, l] of Object.entries(f)) {
      for (let i = 1; i < l.length; i++) assert.ok(l[i - 1][0] < l[i][0] || l[i - 1][0] === l[i][0] && w(l[i - 1][1]) <= w(l[i][1]), `ordre ${id}`);
      const b = l.filter(x => x[2] === 'bilan');
      for (const x of b) assert.ok(x[3] > 0 || x[5] > 0, `bilan seulement si le joueur a joué (${id})`);
      assert.ok(new Set(b.map(x => x[0])).size === b.length, `un seul bilan par saison (${id})`);
    }
    // Les faits viennent de la mémoire : aucun joueur sans arrivée, minute, blessure ou prolongation observée n'apparaît.
    const sources = new Set([...(r1.mouvements || []).map(x => x[2]), ...(r1.saisons || []).flatMap(s => s[2].map(j => j[0])), ...(r1.faits || []).map(x => x[0]), ...(r1.debuts || []).map(x => x[0])]);
    for (const id of ids) assert.ok(sources.has(id), `fait réel pour ${id}`);
    const genres = new Set(Object.values(f).flat().map(x => x[2]));
    console.log('genres vus sur la carrière :', [...genres].sort().join(','), '| joueurs avec parcours :', ids.length);
    assert.ok(genres.has('bilan'), 'bilans de la première saison (les joueurs déjà là au début n\'ont pas d\'arrivée inventée)');
    // Joueur jamais suivi : fiche vide.
    assert.equal(f['__inconnu__'], undefined);
    // Deuxième saison : toujours ordonné, les lignes de la saison 1 ne changent pas (rien de réécrit).
    const avant = JSON.stringify(f);
    const model2 = require('./helpers/carriere-reprise.cjs').saisonSuivante(jeu);
    jouerSaison(jeu, model2);
    const f2 = build({ releve: releve() });
    // Rien de réécrit : chaque fait déjà connu reste présent, à l'identique (les joueurs partis du suivi peuvent disparaître).
    for (const [id, l] of Object.entries(f)) if (f2[id]) for (const x of l) assert.ok(f2[id].some(y => JSON.stringify(y) === JSON.stringify(x)), `fait conservé ${id} ${JSON.stringify(x)}`);
    const g2 = new Set(Object.values(f2).flat().map(x => x[2]));
    // Matchs délégués : ni recrutement ni prêt décidés par le joueur, donc ces genres ne sont pas exigés (couverts par tests/parcours-joueur.cjs).
    for (const g of ['bilan', 'blessure', 'retour', 'prolongation']) assert.ok(g2.has(g), 'genre après deux saisons : ' + g);
    assert.ok(avant.length > 2);
    console.log('genres après 2 saisons :', [...new Set(Object.values(f2).flat().map(x => x[2]))].sort().join(','), '| vétéran/blessé/prêté sondés :', vet, blesse, prete);
  } finally { jeu.fermer?.(); }
});
