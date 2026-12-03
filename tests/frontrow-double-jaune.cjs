'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, matchResume: false };
const jeu = ouvrir(options);
const run = source => jeu.bridge.vm.run(source);
try {
  const model = jusquAuMatch(jeu, creer(jeu));
  assert.equal(run(`(() => {
    const nommes = [...S.lineup, ...S.reserves];
    const pilier = club().players.find(p => !p.injury && !nommes.includes(p.id) && slotEligible(p, 0));
    if (!pilier) return false;
    chooseSheet(3, pilier.id);
    return S.lineup[3] === pilier.id;
  })()`), true, 'troisième pilier gauche qualifié sur la feuille, au poste 4');
  jouerLeMatch(jeu, model, { delegue: false });
  assert.equal(run(`(() => {
    const l = S.live, side = l.userSide, sh = l.sheets[side];
    const pilier = sh.on[3];
    for (const id of sh.on) matchPlayer(l, side, id).condition = id === pilier ? 20 : 100;
    l.minute = 10;
    if (!giveMatchCard(l, side, sh.on[0])) throw Error('premier jaune refusé');
    prepareFrontRows(l);
    if (sh.front.held[0]?.id !== pilier) throw Error('pilier non retenu');
    globalThis.retenueAvantRappel = { ...sh.front.held[0] };
    l.minute = 12;
    if (!giveMatchCard(l, side, sh.on[0])) throw Error('second jaune refusé');
    prepareFrontRows(l);
    return activePlayers(l, side).length;
  })()`), 13, 'les deux jaunes coûtent chacun une place, la mêlée reste disputable');
  const save = jeu.brut('save');
  assert.equal(save.ok, true, 'le moteur doit valider la rencontre après le deuxième jaune : ' + save.error);
  assert.equal(run('S.live.sheets[S.live.userSide].on[0] === retenueAvantRappel.id'), true);

  // Le validateur refuse toujours une retenue d’un joueur en jeu. Seule la lecture du profil ou de l’export la répare.
  run(`globalThis.ajouterRetenue = state => {
    state.live.sheets[state.live.userSide].front.held.unshift({ ...retenueAvantRappel });
    return state;
  }`);
  assert.throws(() => run('validateCareer(ajouterRetenue(JSON.parse(JSON.stringify(S))))'), /incohérentes/);
  assert.equal(run(`(() => {
    const state = ajouterRetenue(JSON.parse(JSON.stringify(S)));
    const doc = { format: SAVE_FORMAT, exportVersion: 1, exportedAt: new Date().toISOString(), checksum: saveChecksum(state), state };
    const ouvre = parseSaveObject(doc, null).state.live;
    return ouvre.sheets[ouvre.userSide].front.held.length;
  })()`), 1, 'l’import reconnaît la même transition dans le journal');

  // Ancien profil : même rencontre et même historique, avec la retenue laissée par l’ancien moteur.
  const profil = path.join(jeu.dataDir, 'PrototypeGodot', 'donnees.json');
  const document = JSON.parse(fs.readFileSync(profil, 'utf8'));
  document.store['bdt-v1'] = run('JSON.stringify(ajouterRetenue(JSON.parse(JSON.stringify(S))))');
  jeu.bridge.close();
  fs.writeFileSync(profil, JSON.stringify(document));
  const repris = ouvrir({ ...options, dataDir: jeu.dataDir });
  try {
    assert.equal(repris.call('snapshot').live?.minute, 12, 'l’ancien profil reprend le match en cours');
    const suite = repris.bridge.vm.run(`JSON.stringify((() => {
      const l = S.live, side = l.userSide, sh = l.sheets[side];
      validateCareer(S);
      return [20, 22].map(minute => {
        l.minute = minute;
        sh.cards = sh.cards.filter(c => c.until > minute);
        resolveFrontExpiries(l, side);
        validateCareer(S);
        return { joueurs: activePlayers(l, side).length, retenus: sh.front.held.length };
      });
    })())`);
    assert.deepEqual(JSON.parse(suite), [{ joueurs: 14, retenus: 1 }, { joueurs: 15, retenus: 0 }]);
  } finally {
    repris.fermer();
  }
  console.log('Double jaune : sauvegarde, rechargement et deux retours validés');
} finally {
  jeu.fermer();
}
