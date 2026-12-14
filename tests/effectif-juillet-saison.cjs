'use strict';
// Alerte « Effectif au 1er juillet » jouée à « Continuer » sur une saison réelle (calendrier journalier, carrière Monde
// `world-champ`), avec un TROU : sonde jetable posée avant la 1re journée (les joueurs capables de tenir l'arrière finissent
// leur contrat à la fin de la saison, les jeunes du centre qui peuvent le tenir sont retirés). Trois parcours de la même
// carrière :
//   A. arrêts par défaut : l'arrêt « Effectif au 1er juillet » tombe une fois à 6 semaines (20/05), une fois au rappel
//      de 2 semaines (17/06) tant que le trou reste, jamais deux fois le même jour ni en boucle ; « Plus tard » est le
//      geste du joueur qui relance « Continuer » sans rien changer (aucune commande moteur : l'arrêt ne garde aucune
//      mémoire) ;
//   B. mêmes jours avec les arrêts d'info ignorés (réglage « info » ignoré) : l'état de la carrière (empreinte de S) et la
//      graine du hasard au 02/07, après la bascule, sont identiques à A : l'arrêt ne touche ni la date, ni l'économie, ni
//      l'aléa ;
//   C. le manager comble le trou au premier arrêt (prolongation des joueurs en fin de contrat) : le rappel ne vient pas.
// Lourd (une saison par parcours, ~15 min chacun) : EFFECTIF_JUILLET_SAISON=1 (créneau lourd, ou à la demande).
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const ACTIF = process.env.EFFECTIF_JUILLET_SAISON === '1';
const sha = text => crypto.createHash('sha256').update(text, 'utf8').digest('hex');
const jours = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / 86400000);
const REPERE = '2027-07-02';
const ouvrir = dir => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });

// Sonde : plus personne ne tient l'arrière (maillot 15, Confirmé ou Naturel) au 1er juillet.
const TROU = `(function(){
  const c=S.clubs[S.club],tient=p=>{const n=CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p));return n[14]>=3;};
  const partants=c.players.filter(tient);
  for(const p of partants)p.contractEnd=S.season;
  S.development.academy=S.development.academy.filter(p=>!tient(p));
  return JSON.stringify(partants.map(p=>String(p.id)));
})()`;
const COMBLER = ids => `(function(){const ids=new Set(${JSON.stringify(ids)});for(const p of S.clubs[S.club].players)if(ids.has(String(p.id)))p.contractEnd=S.season+2;})()`;

function creer() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  const jeu = ouvrir(dir);
  let partants;
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    partants = JSON.parse(jeu.bridge.vm.run(TROU));
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  return { dir, partants };
}

function parcours({ dir: origine, partants }, { ignorer = [], combler = false } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  fs.cpSync(origine, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  const jeu = ouvrir(dir);
  const arrets = [], juillet = [];
  let empreinte = null;
  try {
    let m = jeu.regler(jeu.call('snapshot'));
    for (const decision of m.clubLife?.reprise?.due || []) m = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    for (let i = 0; i < 1500; i++) {
      m = jeu.regler(m);
      if (m.meta.calendarToday === REPERE && !empreinte) empreinte = { etat: sha(jeu.bridge.vm.run('JSON.stringify(S)')), graine: jeu.bridge.vm.seed(), date: m.meta.calendarToday };
      if (m.meta.calendarToday >= REPERE) break;
      if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
      if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
      const borne = m.meta.calendarToday < REPERE ? { maxDays: Math.min(120, jours(m.meta.calendarToday, REPERE)) } : {};
      const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, ...borne, stops: { messages: 'aucun', ignorer } });
      if (!r.ok) {
        if (jeu.bridge.vm.run('S.phase') === 'ended') break;
        assert.fail('Continuer refusé le ' + m.meta.calendarToday + ' : ' + r.error);
      }
      m = r.model;
      const a = m.meta.advanceUntilEvent;
      if (a.stop.kind !== 'limite') arrets.push([m.meta.calendarToday, a.stop.kind, a.stop.type || null, a.stop.detail]);
      if (a.stop.type === 'effectif_juillet') {
        const s = a.stop;
        juillet.push({ date: m.meta.calendarToday, palier: s.palier, trous: s.projection.trous, total: s.projection.total, bandes: s.projection.bandes.map(b => [b.id, b.repere, b.manque]) });
        if (combler) jeu.bridge.vm.run(COMBLER(partants));
      }
      if (a.stop.kind === 'blocage') {
        if (/terminée/.test(a.stop.detail || '')) break;
        assert.fail('blocage : ' + JSON.stringify(a.stop));
      }
      const scene = jeu.bridge.vm.run('S.sceneInvitations?.activeId||null');
      if (scene) m = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
    }
    return { arrets, juillet, empreinte, date: m.meta.calendarToday };
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
}

const SORTIE = process.env.EFFECTIF_JUILLET_SORTIE || path.join(os.tmpdir(), 'rl27-juillet-sortie');
const garder = (nom, r) => { fs.mkdirSync(SORTIE, { recursive: true }); fs.writeFileSync(path.join(SORTIE, nom + '.json'), JSON.stringify(r)); };
const lire = nom => JSON.parse(fs.readFileSync(path.join(SORTIE, nom + '.json'), 'utf8'));
const options = { skip: !ACTIF && 'EFFECTIF_JUILLET_SAISON=1 requis (une saison par parcours)', timeout: 7200000 };
function avecOrigine(fn) { const origine = creer(); try { return fn(origine); } finally { fs.rmSync(origine.dir, { recursive: true, force: true }); } }

test('Saison avec un trou, A : un arrêt à 6 semaines, un rappel à 2 semaines tant que le trou reste, jamais deux fois', options, () => avecOrigine(origine => {
  assert.ok(origine.partants.length >= 1, 'sonde : des joueurs tiennent l’arrière');
  const a = parcours(origine);
  garder('A', a);
  console.log('A', JSON.stringify(a.juillet), 'date finale', a.date);
  assert.deepEqual(a.juillet.map(x => [x.palier, x.date]), [[42, '2027-05-20'], [14, '2027-06-17']], 'un arrêt à 6 semaines, un rappel à 2 semaines, pas d’autre');
  assert.ok(a.juillet.every(x => x.trous >= 1), 'toujours avec un trou');
  assert.ok(a.juillet[0].bandes.some(b => b[0] === 'arriere' && b[1] === 'trou'), 'le trou est à l’arrière');
  const parJour = {};
  for (const x of a.arrets.filter(x => x[2] === 'effectif_juillet')) parJour[x[0]] = (parJour[x[0]] || 0) + 1;
  for (const [d, n] of Object.entries(parJour)) assert.equal(n, 1, d + ' : ' + n + ' arrêts de l’effectif le même jour');
}));

test('Saison avec un trou, B : arrêts d’info ignorés, aucun arrêt de l’effectif', options, () => avecOrigine(origine => {
  const b = parcours(origine, { ignorer: ['info'] });
  garder('B', b);
  assert.equal(b.juillet.length, 0, 'arrêts d’info ignorés : aucun arrêt de l’effectif');
}));

test('Saison avec un trou, C : trou comblé au premier arrêt, pas de rappel', options, () => avecOrigine(origine => {
  const c = parcours(origine, { combler: true });
  garder('C', c);
  console.log('C', JSON.stringify(c.juillet));
  assert.deepEqual(c.juillet.map(x => x.palier), [42], 'trou comblé au premier arrêt : pas de rappel');
}));

test('Saison avec un trou, A/B : état de la carrière et graine identiques au 02/07 avec ou sans l’arrêt', { skip: !ACTIF && 'EFFECTIF_JUILLET_SAISON=1 requis' }, () => {
  const a = lire('A'), b = lire('B');
  assert.ok(a.empreinte && b.empreinte, 'repère du 02/07 atteint dans les deux parcours');
  assert.equal(b.empreinte.etat, a.empreinte.etat, 'état de la carrière au 02/07 identique avec ou sans l’arrêt');
  assert.equal(b.empreinte.graine, a.empreinte.graine, 'graine identique');
});
