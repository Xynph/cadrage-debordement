'use strict';
// Visages sans doublon dans un même club (visages-clubs.cjs) : carrière neuve sans doublon, carrières d'avant inchangées,
// visage conservé à l'arrivée dans un autre club, repli sur le doublon le plus rare, résultat déterministe.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const visages = require('../native/engine/visages-clubs.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const portraits = require('../native/engine/portraits.cjs');

function carriere(env) {
  const avant = process.env.CD_VISAGES_CLUB;
  if (env === undefined) delete process.env.CD_VISAGES_CLUB; else process.env.CD_VISAGES_CLUB = env;
  try {
    const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    return { jeu, S: jeu.bridge.vm.run('S'), look: jeu.bridge.vm.run('nativePortraitLook') };
  } finally { if (avant === undefined) delete process.env.CD_VISAGES_CLUB; else process.env.CD_VISAGES_CLUB = avant; }
}
// Visage réellement affiché (même calcul que la projection) : cellule de la banque de 160.
const cellule = (look, p) => { const r = look(p, true); return portraits.hash(r ? r.appearanceId : (p.appearanceId || p.id)) % 160; };
// Même interface que portrait-looks (resolve, hasRealPhoto), branchée sur le calcul du moteur de la carrière.
const moteur = look => ({ hasRealPhoto: () => false, resolve: p => { const r = look(p, true); const appearanceId = r ? r.appearanceId : (p.appearanceId || p.id); return { appearanceId, cell: portraits.hash(appearanceId) % 160 }; } });
const doublons = (S, look, c) => { const vus = new Set(); let n = 0; for (const p of S.clubs[c].players) { const x = cellule(look, p); if (vus.has(x)) n++; else vus.add(x); } return n; };

test('Carrière neuve : aucun doublon de visage dans les 30 clubs d’Élite et de 2e division, ni ailleurs', () => {
  const { S, look } = carriere();
  assert.equal(S.visagesClub, 1);
  for (let c = 0; c < 30; c++) assert.equal(doublons(S, look, c), 0, 'club ' + c);
  for (let c = 0; c < S.clubs.length; c++) assert.equal(doublons(S, look, c), 0, 'club ' + c);
});

test('Déterministe : même graine, mêmes visages', () => {
  const a = carriere().S, b = carriere().S;
  const faces = S => S.clubs.map(c => c.players.map(p => p.id + '=' + p.appearanceId).join(',')).join('|');
  assert.equal(faces(a), faces(b));
});

test('Carrières existantes (sans marque) : rien n’est écrit, visages d’avant', () => {
  const { S, look } = carriere('0');
  assert.equal(S.visagesClub, undefined);
  assert.ok(S.clubs.every(c => c.players.every(p => p.appearanceId === undefined)));
  const avant = JSON.stringify(S.clubs.map(c => c.players.map(p => p.appearanceId ?? null)));
  assert.equal(visages.assurer(S, { hasRealPhoto: () => false, resolve: () => { throw Error('ne doit pas servir'); } }), 0);
  assert.equal(JSON.stringify(S.clubs.map(c => c.players.map(p => p.appearanceId ?? null))), avant);
  // Les visages affichés sont ceux d'avant : la banque tirée de l'identifiant, sans réattribution.
  assert.ok(S.clubs.some((c, i) => doublons(S, look, i) > 0));
});

test('Arrivée dans un club (recrue, prêt) : le visage du joueur et ceux de l’effectif ne bougent pas', () => {
  const { S, look } = carriere();
  const [a, b] = [S.clubs[0], S.clubs[1]];
  const joueur = a.players.shift();
  b.players.push(joueur);
  const avant = JSON.stringify(S.clubs.map(c => c.players.map(p => p.appearanceId)));
  const looks = { hasRealPhoto: () => false, resolve: () => { throw Error('rien à attribuer'); } };
  assert.equal(visages.assurer(S, looks), 0);
  assert.equal(JSON.stringify(S.clubs.map(c => c.players.map(p => p.appearanceId))), avant);
  // Un joueur créé après (sans visage) en reçoit un libre dans le club qui l'accueille, sans toucher aux autres.
  const avantClub = b.players.map(p => p.appearanceId);
  const neuf = { ...b.players[3], id: 'test:nouveau', name: 'Nouveau' }; delete neuf.appearanceId;
  b.players.push(neuf);
  assert.equal(visages.assurer(S, moteur(look)), 1);
  assert.deepEqual(b.players.slice(0, -1).map(p => p.appearanceId), avantClub);
  assert.equal(doublons(S, look, 1), 0);
});

test('Effectif de plus de 160 joueurs : repli sur le doublon le plus rare', () => {
  const { S, look } = carriere();
  const club = S.clubs[0];
  while (club.players.length < 330) { const p = { ...club.players[club.players.length % 40], id: 'test:copie' + club.players.length }; delete p.appearanceId; club.players.push(p); }
  assert.ok(visages.assurer(S, moteur(look)) > 0);
  const n = new Map(); for (const p of club.players) { const x = cellule(look, p); n.set(x, (n.get(x) || 0) + 1); }
  const plus = Math.max(...n.values()), moins = Math.min(...n.values());
  assert.ok(plus - moins <= 2, 'doublons répartis : ' + moins + ' à ' + plus);
});
