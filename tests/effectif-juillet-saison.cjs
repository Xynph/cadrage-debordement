'use strict';
// Alerte « Effectif au 1er juillet » jouée à « Continuer » sur une saison réelle (calendrier journalier, carrière Monde
// `world-champ`, club 102), avec un TROU. Sonde jetable posée le 1er mai (avant le premier palier) : les joueurs capables de
// tenir l'arrière (maillot 15, Confirmé ou Naturel) finissent leur contrat à la fin de la saison et les jeunes du centre qui
// le tiennent sont retirés. (Posée au départ, le jeu prolonge ces joueurs en cours de saison : le trou disparaît seul.)
// La saison est jouée une fois jusqu'au 1er mai (étape « prépare », la plus longue), puis trois parcours repartent de ce
// point jusqu'au 2 juillet :
//   A. arrêts par défaut : l'arrêt « Effectif au 1er juillet » tombe une fois à 6 semaines (20/05), une fois au rappel
//      de 2 semaines (17/06) tant que le trou reste, jamais deux fois le même jour ni en boucle ; « Plus tard » est le
//      geste du joueur qui relance « Continuer » sans rien changer (aucune commande moteur : l'arrêt ne garde aucune
//      mémoire) ;
//   B. mêmes jours avec les arrêts d'info ignorés : l'état de la carrière (empreinte de S) et la graine du hasard au 02/07,
//      après la bascule, sont identiques à A (hors la marque `alerteEffectif` « alerte vue », seule écriture de l'arrêt) :
//      l'arrêt ne touche ni la date, ni l'économie, ni l'aléa ;
//   C. le manager comble le trou au premier arrêt (prolongation des joueurs en fin de contrat) : le rappel ne vient pas.
// Lourd (une saison) : EFFECTIF_JUILLET_SAISON=1 (créneau lourd, ou à la demande). Les étapes s'enchaînent dans l'ordre
// du fichier ; EFFECTIF_JUILLET_SORTIE = dossier du point du 1er mai et des empreintes.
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
const POINT = '2027-05-01', REPERE = '2027-07-02';
const SORTIE = process.env.EFFECTIF_JUILLET_SORTIE || path.join(os.tmpdir(), 'rl27-juillet-sortie');
const ouvrir = dir => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });

// Sonde : plus personne ne tient l'arrière au 1er juillet ; rend les identifiants des joueurs en fin de contrat.
const TROU = `(function(){
  const c=S.clubs[S.club],tient=p=>{const n=CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p));return n[14]>=3;};
  const partants=c.players.filter(tient);
  for(const p of partants)p.contractEnd=S.season;
  S.development.academy=S.development.academy.filter(p=>!tient(p));
  return JSON.stringify(partants.map(p=>String(p.id)));
})()`;
// Le jeu prolonge de lui-même les joueurs en dernière année de contrat (constaté : 3 des 4 joueurs en fin de contrat du point du
// 1er mai étaient prolongés le 20 mai) : le trou est donc rendu durable par la retraite, que rien ne prolonge. Posée au départ
// de chaque parcours (jeu identique pour A, B et C).
const RETRAITE = ids => `(function(){const ids=new Set(${JSON.stringify(ids)});for(const p of S.clubs[S.club].players)if(ids.has(String(p.id))&&p.dev){p.contractEnd=S.season;p.dev.retireAge=p.age+1;}})()`;
const COMBLER = ids => `(function(){const ids=new Set(${JSON.stringify(ids)});for(const p of S.clubs[S.club].players)if(ids.has(String(p.id))){p.contractEnd=S.season+2;if(p.dev)p.dev.retireAge=p.age+4;}})()`;

// Joue à « Continuer » (matchs délégués, scènes refermées) jusqu'à `jusqua` ; `surArret(stop, date)` à chaque arrêt.
function jouer(jeu, m, { jusqua, ignorer = [], surArret = () => {}, repere = null, confirmerPas = false }) {
  const arrets = [];
  let empreinte = null, vue = null;
  for (let i = 0; i < 1500; i++) {
    m = jeu.regler(m);
    if (repere && m.meta.calendarToday === repere && !empreinte) empreinte = { etat: sha(jeu.bridge.vm.run("JSON.stringify(S,(k,v)=>k==='alerteEffectif'?undefined:v)")), graine: jeu.bridge.vm.seed(), date: m.meta.calendarToday };
    if (m.meta.calendarToday >= jusqua) break;
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
    const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, maxDays: Math.min(120, jours(m.meta.calendarToday, jusqua)), stops: { messages: 'aucun', ignorer, ...(vue !== null ? { alerteVue: vue } : {}) } });
    vue = null;
    if (!r.ok) {
      if (jeu.bridge.vm.run('S.phase') === 'ended') break;
      assert.fail('Continuer refusé le ' + m.meta.calendarToday + ' : ' + r.error);
    }
    m = r.model;
    const a = m.meta.advanceUntilEvent;
    if (process.env.EFFECTIF_JUILLET_TRACE) process.stderr.write(i + ' ' + m.meta.calendarToday + ' ' + a.days + 'j ' + a.stop.kind + ' ' + (a.stop.type || '') + '\n');
    if (a.stop.kind !== 'limite') { arrets.push([m.meta.calendarToday, a.stop.kind, a.stop.type || null, a.stop.detail]); surArret(a.stop, m.meta.calendarToday); }
    // L'interface confirme avoir MONTRÉ l'alerte à l'appui suivant sur Continuer (stops.alerteVue) : seule cette confirmation la marque vue.
    if (a.stop.type === 'effectif_juillet' && !confirmerPas) vue = a.stop.palier;
    if (a.stop.kind === 'blocage') {
      if (/terminée/.test(a.stop.detail || '')) break;
      assert.fail('blocage : ' + JSON.stringify(a.stop));
    }
    const scene = jeu.bridge.vm.run('S.sceneInvitations?.activeId||null');
    if (scene) m = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
  }
  return { m, arrets, empreinte };
}

const POINT_DIR = () => path.join(SORTIE, 'point-mai');
const ecrire = (nom, r) => { fs.mkdirSync(SORTIE, { recursive: true }); fs.writeFileSync(path.join(SORTIE, nom + '.json'), JSON.stringify(r)); };
const lire = nom => JSON.parse(fs.readFileSync(path.join(SORTIE, nom + '.json'), 'utf8'));
// EFFECTIF_JUILLET_ETAPE = prepare | A | B | C | AB : une seule étape (sans elle, toutes, dans l'ordre du fichier).
const ETAPE = process.env.EFFECTIF_JUILLET_ETAPE || '';
const options = nom => ({ skip: (!ACTIF && 'EFFECTIF_JUILLET_SAISON=1 requis (une saison)') || (ETAPE && ETAPE !== nom && 'autre étape demandée'), timeout: 7200000 });

test('Saison avec un trou, prépare : saison 1 jouée jusqu’au 1er mai, trou posé, point gardé', options('prepare'), () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  const jeu = ouvrir(dir);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    for (const decision of m.clubLife?.reprise?.due || []) m = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    ({ m } = jouer(jeu, m, { jusqua: POINT, ignorer: ['info'] }));
    assert.equal(m.meta.calendarToday, POINT, 'point du 1er mai atteint');
    const partants = JSON.parse(jeu.bridge.vm.run(TROU));
    console.log('Trou posé le', POINT, ':', partants.length, 'joueur(s) qui tenaient l’arrière');
    assert.ok(partants.length >= 1, 'sonde : des joueurs tiennent l’arrière');
    jeu.call('save');
    jeu.bridge.close();
    fs.rmSync(POINT_DIR(), { recursive: true, force: true });
    fs.mkdirSync(SORTIE, { recursive: true });
    fs.cpSync(dir, POINT_DIR(), { recursive: true });
    fs.rmSync(path.join(POINT_DIR(), 'PrototypeGodot', 'profil.lock'), { force: true });
    ecrire('partants', partants);
  } finally { try { jeu.fermer(); } catch (e) { /* déjà fermé */ } fs.rmSync(dir, { recursive: true, force: true }); }
});

// Repart du point du 1er mai.
function depuis({ ignorer = [], combler = false } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  fs.cpSync(POINT_DIR(), dir, { recursive: true });
  const partants = lire('partants');
  const jeu = ouvrir(dir);
  const juillet = [];
  try {
    const m = jeu.regler(jeu.call('snapshot'));
    assert.equal(m.meta.calendarToday, POINT, 'repart du 1er mai');
    jeu.bridge.vm.run(RETRAITE(partants));
    const surArret = (s, date) => {
      if (s.type !== 'effectif_juillet') return;
      juillet.push({ date, palier: s.palier, trous: s.projection.trous, total: s.projection.total, bandes: s.projection.bandes.map(b => [b.id, b.repere, b.manque]) });
      if (combler) jeu.bridge.vm.run(COMBLER(partants));
    };
    const r = jouer(jeu, m, { jusqua: REPERE, ignorer, surArret, repere: REPERE });
    const alerte = JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif||null')));
    return { ...r, m: undefined, juillet, alerte, date: r.m.meta.calendarToday };
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
}

test('Saison avec un trou, A : un arrêt à 6 semaines, un rappel à 2 semaines tant que le trou reste, jamais deux fois', options('A'), () => {
  const a = depuis();
  ecrire('A', a);
  console.log('A', JSON.stringify(a.juillet), 'date finale', a.date);
  assert.deepEqual(a.juillet.map(x => [x.palier, x.date]), [[42, '2027-05-20'], [14, '2027-06-17']], 'un arrêt à 6 semaines, un rappel à 2 semaines, pas d’autre');
  assert.ok(a.juillet.every(x => x.trous >= 1), 'toujours avec un trou');
  assert.deepEqual(a.alerte.vus.slice().sort((x, y) => x - y), [14, 42], 'les deux paliers sont marqués vus (marque écrite quand l’arrêt est montré)');
  assert.ok(a.juillet[0].bandes.some(b => b[0] === 'arriere' && b[1] === 'trou'), 'le trou est à l’arrière');
  const parJour = {};
  for (const x of a.arrets.filter(x => x[2] === 'effectif_juillet')) parJour[x[0]] = (parJour[x[0]] || 0) + 1;
  for (const [d, n] of Object.entries(parJour)) assert.equal(n, 1, d + ' : ' + n + ' arrêts de l’effectif le même jour');
});

test('Saison avec un trou, B : arrêts d’info ignorés, aucun arrêt de l’effectif', options('B'), () => {
  const b = depuis({ ignorer: ['info'] });
  ecrire('B', b);
  assert.equal(b.juillet.length, 0, 'arrêts d’info ignorés : aucun arrêt de l’effectif');
  assert.equal(b.alerte, null, 'rien montré, rien de marqué');
});

test('Saison avec un trou, C : trou comblé au premier arrêt, pas de rappel', options('C'), () => {
  const c = depuis({ combler: true });
  ecrire('C', c);
  console.log('C', JSON.stringify(c.juillet));
  assert.deepEqual(c.juillet.map(x => x.palier), [42], 'trou comblé au premier arrêt : pas de rappel');
});

test('Saison avec un trou, D : « +1 j » sur le 20/05 puis partie rechargée : l’alerte reste due, vient une fois, ne revient pas avant le rappel', options('D'), () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  fs.cpSync(POINT_DIR(), dir, { recursive: true });
  const partants = lire('partants');
  let jeu = ouvrir(dir);
  const vus = [];
  const surArret = (s, date) => { if (s.type === 'effectif_juillet') vus.push([date, s.palier]); };
  try {
    let m = jeu.regler(jeu.call('snapshot'));
    jeu.bridge.vm.run(RETRAITE(partants));
    // Le joueur passe le 20/05 sans s'arrêter (arrêts d'info ignorés, comme « +1 j » jour après jour) : rien n'est vu.
    ({ m } = jouer(jeu, m, { jusqua: '2027-05-22', ignorer: ['info'] }));
    assert.equal(m.meta.calendarToday, '2027-05-22');
    assert.equal(JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif||null'))), null, 'rien vu, rien de marqué');
    // Premier « Continuer » après le 20/05 : l'alerte (palier de 6 semaines) vient, une seule fois.
    ({ m } = jouer(jeu, m, { jusqua: '2027-05-26', surArret }));
    assert.deepEqual(vus.map(x => x[1]), [42], 'l’alerte sautée est montrée au premier Continuer : ' + JSON.stringify(vus));
    jeu.call('save');
    jeu.bridge.close();
    // Partie fermée puis rouverte : la marque est enregistrée, l'alerte ne revient pas avant le rappel du 17/06.
    jeu = ouvrir(dir);
    m = jeu.regler(jeu.call('snapshot'));
    assert.deepEqual(JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif'))).vus, [42], 'marque rechargée');
    ({ m } = jouer(jeu, m, { jusqua: '2027-06-20', surArret }));
    assert.deepEqual(vus.map(x => x[1]), [42, 14], 'le rappel seul vient ensuite : ' + JSON.stringify(vus));
    assert.equal(vus[1][0], '2027-06-17');
  } finally { try { jeu.fermer(); } catch (e) { /* déjà fermé */ } fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Saison avec un trou, E : fenêtre fermée pendant l’avance (jamais confirmée) : l’alerte n’est pas marquée vue, elle revient, puis ne revient plus une fois confirmée', options('E'), () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-juillet-saison-'));
  fs.cpSync(POINT_DIR(), dir, { recursive: true });
  const partants = lire('partants');
  const jeu = ouvrir(dir);
  const vus = [];
  const surArret = (s, date) => { if (s.type === 'effectif_juillet') vus.push([date, s.palier]); };
  try {
    let m = jeu.regler(jeu.call('snapshot'));
    jeu.bridge.vm.run(RETRAITE(partants));
    // L'interface ne confirme rien (croix, Échap ou clic sur une ligne du fil pendant l'avance : la fenêtre ne s'ouvre pas) :
    // le moteur ne marque rien, l'alerte reste due et se représente au Continuer suivant.
    ({ m } = jouer(jeu, m, { jusqua: '2027-05-23', surArret, confirmerPas: true }));
    assert.equal(JSON.parse(JSON.stringify(jeu.bridge.vm.run('S.alerteEffectif||null'))), null, 'rien montré, rien de marqué');
    assert.ok(vus.length >= 2 && vus.every(x => x[1] === 42), 'alerte représentée tant qu’elle n’a pas été confirmée : ' + JSON.stringify(vus));
    // Cette fois la fenêtre s'ouvre : l'interface confirme à l'appui suivant, plus rien avant le rappel.
    const avant = vus.length;
    ({ m } = jouer(jeu, m, { jusqua: '2027-06-20', surArret }));
    const apres = vus.slice(avant);
    assert.deepEqual(apres.map(x => x[1]), [42, 14], 'une dernière fois, puis le rappel seul : ' + JSON.stringify(apres));
    assert.equal(apres[1][0], '2027-06-17');
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
});

test('Saison avec un trou, A/B : état de la carrière et graine identiques au 02/07 avec ou sans l’arrêt', options('AB'), () => {
  const a = lire('A'), b = lire('B');
  assert.ok(a.empreinte && b.empreinte, 'repère du 02/07 atteint dans les deux parcours');
  assert.equal(b.empreinte.etat, a.empreinte.etat, 'état de la carrière au 02/07 identique avec ou sans l’arrêt');
  assert.equal(b.empreinte.graine, a.empreinte.graine, 'graine identique');
});
