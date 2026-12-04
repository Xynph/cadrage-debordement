'use strict';

const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, rapide: true, hebdomadaire: true });
try {
  creer(jeu, 30);
  const { mesures, texte } = JSON.parse(jeu.bridge.vm.run(`(() => {
    const api = CDInterclubWorld, cles = S.clubs.map(c => c.id).sort((a,b) => a-b);
    S.season = 6;
    S.round = S.worldMode.week = 12;
    S.clubs[30].base = 70;
    S.clubs[31].base = 85;

    function mesurer(nombre) {
      delete S.interclubWorld;
      const memoire = S.interclubWorld = api.state(S);
      const pairs = memoire.pairs;
      pairs['30:31'] = {a:30,b:31,games:3,winsA:1,winsB:2,draws:0,tension:45,years:[4,5],lastWinner:31,lastSeason:5};
      let total = 1;
      for (const a of cles) for (const b of cles) {
        if (total === nombre || a >= b || pairs[a+':'+b]) continue;
        pairs[a+':'+b] = {a,b,games:1,winsA:1,winsB:0,draws:0,tension:20,years:[5],lastWinner:a,lastSeason:5};
        total++;
      }

      const scores = [[19,17],[12,18],[21,21],[6,33]];
      const mesures = [], derbys = [];
      const resultat = (score, i) => ({
        season:6, week:12, phase:'league', competitionId:'prem', fixtureId:'prem:mesure:'+i,
        pair:[30,31], score,
      });
      for (const [i, score] of scores.entries()) {
        const table = S.interclubWorld.pairs;
        let lignes = 0;
        const instrumentees = new Proxy(table, {
          get(objet, cle) {
            if (Object.hasOwn(objet, cle)) lignes++;
            return objet[cle];
          },
        });
        S.interclubWorld.pairs = instrumentees;
        if (!api.accept(S, resultat(score, i))) throw Error('Résultat ordinaire refusé');
        if (S.interclubWorld.pairs === instrumentees) S.interclubWorld.pairs = table;
        mesures.push(lignes);
        derbys.push([derbyTension(S,30,31),isDerby(S,30,31)]);
      }
      if (api.accept(S, resultat(scores[0], 0)) !== null) throw Error('Résultat dupliqué');
      return {total, mesures, derbys};
    }

    const petit = mesurer(1), grand = mesurer(2800);
    S.season = 7;
    api.season(S, 6);
    const texte = JSON.stringify({memoire:S.interclubWorld, derbys:grand.derbys, classement:api.top(S)});
    return JSON.stringify({mesures:[petit,grand],texte});
  })()`));

  const empreinte = createHash('sha256').update(texte).digest('hex');
  console.log('Mémoire des clubs, lignes lues par résultat :', JSON.stringify(mesures));
  console.log('Empreinte mémoire et derbys :', empreinte);
  assert.deepEqual(mesures.map(cas => cas.total), [1, 2800]);
  // Empreinte du code d'origine sur les quatre résultats ordinaires et leur archive.
  assert.equal(empreinte, '7e158ff73fd8446e5f9e7dbe0cd29e411295d2f7348af13bf2b12363b4914266');
  assert.deepEqual(mesures.map(cas => cas.mesures), [[1, 1, 1, 1], [1, 1, 1, 1]]);
} finally {
  jeu.fermer();
}
