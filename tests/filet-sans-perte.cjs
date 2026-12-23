'use strict';
// Filet anti-blocage : il n'annule jamais une action valide (native/engine/worker.cjs, action-journal.cjs, 23/12/2026).
//   1. erreur passagère pendant le contrôle (une fois, mémoire, ou contrôle en panne pour toute carrière) : rien n'est annulé ;
//   2. décisions en rafale dont la dernière est fautive : seule la fautive est annulée ;
//   3. journal verrouillé au moment du retrait : la ligne fautive est annulée quand même, et les décisions prises ensuite
//      survivent à une coupure ; aucun ajout possible non plus : la décision suivante est refusée, pas perdue plus tard ;
//   4. carrière figée par le moteur d'avant dont une première faute s'était réparée : reprise jusqu'à la dernière action
//      enregistrable (4 sur 5), pas jusqu'à la première faute ;
//   5. « Continuer » sur plusieurs jours, faute au troisième : la décision d'avant et les jours valides restent ;
//   6. moteur en processus à part, comme dans le jeu : la faute est annulée après un moment de calme.
// Faute posée pour ce test : la consigne d'attaque FAUTE met la forme d'un joueur à 250 (plage de la sauvegarde : 0-100) ;
// toute autre consigne la remet dans la plage. Le reste est le moteur du jeu.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const readline = require('node:readline');
const { spawn } = require('node:child_process');
const { test, before, after } = require('node:test');
const dilemmes = require('../native/engine/dilemmes-carriere.cjs');
const M = require('./helpers/carriere-monde.cjs');
const J = require('../native/engine/action-journal.cjs');

const OPTIONS = { journal: true, deferredCommits: true, lightErrors: true, testVm: true, dilemmes: true };
const dossier = dir => path.join(dir, 'PrototypeGodot');
const FIN = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}';

let racine, origine, ids, defense, depart, jourFautif;
const plus = (date, n) => new Date(Date.parse(date + 'T12:00:00Z') + n * 86400000).toISOString().slice(0, 10);
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-filet-perte-'));
  origine = path.join(racine, 'origine');
  const jeu = M.ouvrir({ dataDir: origine, ...OPTIONS });
  try {
    const model = M.creer(jeu) && jeu.call('snapshot');
    defense = model.tactics.defense;
    ids = [model.tactics.attack, ...model.tactics.attacks.map(a => a.id).filter(id => id !== model.tactics.attack)];
    assert.ok(ids.length >= 3);
    depart = jeu.regler(model).meta.calendarToday;
    jourFautif = plus(depart, 3);
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  const source = dilemmes.factory.toString();
  assert.ok(source.includes(FIN), 'fin de commande retrouvée dans dilemmes-carriere.cjs');
  const faute = `if(nativeCommand==='set_tactics'){const p=S.clubs[S.club].players[0];p.condition=nativePayload.attack===${JSON.stringify(ids[1])}?250:Math.min(p.condition,100);}
    if(nativeCommand==='advance_day'&&(CDPreseason.pending(S)?.today??CDWorldCareer.calendarToday(S))===${JSON.stringify(jourFautif)})S.clubs[S.club].players[0].condition=250;`;
  const code = '(' + source.replace(FIN, () => FIN.slice(0, -1) + faute + '}') + ')';
  dilemmes.factory = new Function('return ' + code)();
  // La même faute pour le moteur lancé comme par le jeu (processus à part).
  fs.writeFileSync(path.join(racine, 'faute.cjs'), 'require(' + JSON.stringify(require.resolve('../native/engine/dilemmes-carriere.cjs')) + ').factory=' + code + ';');
});
after(() => { delete process.env.CD_FILET; if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

let copies = 0;
const copier = de => { const dir = path.join(racine, 'copie-' + (++copies)); fs.cpSync(de, dir, { recursive: true }); fs.rmSync(path.join(dossier(dir), 'profil.lock'), { force: true }); return dir; };
const ouvrir = (dir = copier(origine)) => M.ouvrir({ dataDir: dir, ...OPTIONS });
const lignes = dir => fs.readFileSync(path.join(dossier(dir), J.FILE), 'utf8').split('\n').filter(Boolean).map(l => JSON.parse(l));
const actions = dir => lignes(dir).filter(l => l.c).length;
const decider = (jeu, n) => jeu.brut('set_tactics', { attack: ids[n], defense });
const attaque = jeu => jeu.call('snapshot').tactics.attack;
const forme = jeu => jeu.bridge.vm.run('S.clubs[S.club].players[0].condition');
const repos = jeu => jeu.bridge.handle.flush();
const accepte = r => assert.equal(r.ok, true, r.error);

test('Erreur passagère pendant le contrôle : aucune décision valide annulée', { timeout: 900000 }, () => {
  const jeu = ouvrir();
  try {
    const dir = jeu.dataDir, pannes = {
      'une seule fois': 'let n=0;nativeValidateSaved=function(f){if(n++===0)throw Error("panne simulée");return globalThis.__vrai(f);};',
      'mémoire, à chaque contrôle': 'nativeValidateSaved=function(){throw new RangeError("Invalid string length");};',
      'mémoire puis contrôle correct': 'let n=0;nativeValidateSaved=function(f){if(n++===0)throw new RangeError("mémoire");return globalThis.__vrai(f);};',
      'contrôle en panne pour toute carrière': 'nativeValidateSaved=function(){throw Error("panne simulée");};'
    };
    let n = 0;
    for (const [nom, code] of Object.entries(pannes)) {
      const notees = actions(dir), voulu = n++ % 2 ? 0 : 2;
      jeu.bridge.vm.run('{globalThis.__vrai=nativeValidateSaved;' + code + '}');
      accepte(decider(jeu, voulu));
      repos(jeu);
      jeu.bridge.vm.run('nativeValidateSaved=globalThis.__vrai');
      assert.equal(actions(dir), notees + 1, nom + ' : décision gardée au journal');
      assert.equal(attaque(jeu), ids[voulu], nom + ' : décision gardée');
      repos(jeu);
      assert.equal(jeu.brut('snapshot').ok, true, nom);
    }
    accepte(jeu.brut('save'));
  } finally { jeu.fermer(); }
});

test('Décisions en rafale : seule la fautive est annulée', { timeout: 900000 }, () => {
  const jeu = ouvrir();
  try {
    const dir = jeu.dataDir, notees = actions(dir);
    accepte(decider(jeu, 2)); accepte(decider(jeu, 0)); accepte(decider(jeu, 2)); accepte(decider(jeu, 1));
    assert.equal(actions(dir), notees + 4);
    repos(jeu);
    const refus = jeu.brut('snapshot');
    assert.equal(refus.ok, false);
    assert.match(refus.error, /dernière décision n’a pas pu être enregistrée ; elle est annulée/);
    assert.match(refus.error, /« forme » refusé avec la valeur 250/);
    assert.equal(attaque(jeu), ids[2], 'les trois décisions valides restent');
    assert.equal(actions(dir), notees + 3);
    // « Sauvegarder » refusé avant le contrôle au repos : même garantie.
    accepte(decider(jeu, 0)); accepte(decider(jeu, 1));
    assert.equal(jeu.brut('save').ok, false);
    assert.equal(attaque(jeu), ids[0]);
    accepte(jeu.brut('save'));
  } finally { jeu.fermer(); }
});

test('Journal verrouillé pendant le retrait : rien de valide n’est perdu après une coupure', { timeout: 900000 }, () => {
  const jeu = ouvrir(), dir = jeu.dataDir, vrais = { truncateSync: fs.truncateSync, openSync: fs.openSync };
  const occupe = () => { throw Object.assign(Error('EBUSY: resource busy or locked'), { code: 'EBUSY' }); };
  let apres;
  try {
    accepte(decider(jeu, 2)); repos(jeu);
    // Raccourcir est impossible, ajouter reste possible.
    fs.truncateSync = occupe;
    accepte(decider(jeu, 1)); repos(jeu);
    assert.equal(jeu.brut('snapshot').ok, false);
    accepte(decider(jeu, 0)); repos(jeu);
    accepte(decider(jeu, 2)); repos(jeu);
    // Ni raccourcir ni ajouter : la décision suivante est refusée tout de suite, puis acceptée une fois le fichier libre.
    accepte(decider(jeu, 1));
    fs.openSync = (f, mode, ...r) => String(f).endsWith(J.FILE) && mode !== 'r' ? occupe() : vrais.openSync(f, mode, ...r);
    repos(jeu);
    assert.equal(jeu.brut('snapshot').ok, false);
    assert.equal(decider(jeu, 0).ok, false, 'journal inaccessible : décision refusée, pas perdue plus tard');
    assert.equal(attaque(jeu), ids[2]);
    Object.assign(fs, vrais);
    accepte(decider(jeu, 0)); repos(jeu);
    // Fichier illisible aussi : rien n'est annulé dans le doute, et la décision suivante, qui répare, est gardée.
    accepte(decider(jeu, 1));
    fs.openSync = (f, ...r) => String(f).endsWith(J.FILE) ? occupe() : vrais.openSync(f, ...r);
    repos(jeu);
    Object.assign(fs, vrais);
    accepte(decider(jeu, 2)); repos(jeu);
    assert.equal(attaque(jeu), ids[2]);
    // Coupure : le dossier tel qu'il est sur le disque.
    apres = copier(dir);
  } finally { Object.assign(fs, vrais); jeu.fermer(); }
  const suite = ouvrir(apres);
  try {
    const avis = suite.call('snapshot').meta.autosave.notice;
    assert.equal(avis.alert, false, avis.text);
    assert.equal(avis.replayed, 6, 'toutes les décisions gardées sont reprises : ' + avis.text);
    assert.equal(attaque(suite), ids[2]);
    assert.ok(forme(suite) <= 100);
    accepte(suite.brut('save'));
  } finally { suite.fermer(); }
});

test('Carrière figée dont une première faute s’était réparée : reprise jusqu’à la dernière action enregistrable', { timeout: 900000 }, () => {
  process.env.CD_FILET = '0';
  let jeu = ouvrir();
  const dir = jeu.dataDir;
  try {
    for (const n of [2, 1, 0, 2, 1]) { accepte(decider(jeu, n)); repos(jeu); }
    assert.equal(jeu.brut('save').ok, false, 'moteur d’avant : « Sauvegarder » refusé');
  } finally { jeu.bridge.close(); delete process.env.CD_FILET; }
  assert.equal(actions(dir), 5);
  jeu = ouvrir(dir);
  try {
    const model = jeu.call('snapshot'), avis = model.meta.autosave.notice;
    assert.equal(avis.replayed, 4, avis.text);
    assert.equal(model.tactics.attack, ids[2]);
    assert.equal(avis.alert, true);
    assert.equal(avis.stockage, false, 'la sauvegarde marche : pas de voyant d’échec');
    assert.equal(model.meta.saveError, false);
    assert.match(avis.text, /^1 action annulée sur 5 : .+« forme » refusé avec la valeur 250\.$/);
    assert.doesNotMatch(avis.text, /set_tactics|\.json/, 'aucun nom technique');
    assert.ok(avis.text.length <= 130, 'une ligne : ' + avis.text.length);
    accepte(jeu.brut('save'));
  } finally { jeu.fermer(); }
});

test('« Continuer » avec une faute au troisième jour : la décision d’avant et les jours valides restent', { timeout: 900000 }, () => {
  const jeu = ouvrir();
  try {
    const dir = jeu.dataDir, notees = actions(dir);
    accepte(decider(jeu, 2));
    let model = jeu.call('snapshot'), appuis = 0;
    while (model.meta.calendarToday < jourFautif && appuis++ < 6) {
      const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      accepte(r); model = r.model;
    }
    console.log('« Continuer » : du', depart, 'au', model.meta.calendarToday, 'en', appuis, 'appui(s)');
    assert.ok(model.meta.calendarToday >= jourFautif, 'jour fautif franchi');
    repos(jeu);
    const refus = jeu.brut('snapshot');
    assert.equal(refus.ok, false);
    assert.match(refus.error, /« forme » refusé avec la valeur 250/);
    assert.equal(refus.model.meta.calendarToday, plus(depart, 2), 'les deux jours valides restent');
    assert.equal(attaque(jeu), ids[2]);
    assert.equal(actions(dir), notees + 3);
    accepte(jeu.brut('save'));
  } finally { jeu.fermer(); }
});

test('Moteur lancé comme par le jeu : contrôle après un moment de calme, sans autre commande', { timeout: 900000 }, async () => {
  const dir = copier(origine), notees = fs.existsSync(path.join(dossier(dir), J.FILE)) ? actions(dir) : 0;
  const child = spawn(process.execPath, ['--max-old-space-size=2048', '-r', path.join(racine, 'faute.cjs'), path.join(__dirname, '..', 'native', 'engine', 'worker.cjs'), '--data-dir', dossier(dir)], { env: { ...process.env, CD_ECRITURE_DIFFEREE: '1' }, stdio: ['pipe', 'pipe', 'inherit'] });
  const sortie = new Promise(resolve => child.once('exit', resolve));
  const attente = [];
  readline.createInterface({ input: child.stdout, crlfDelay: Infinity }).on('line', l => { const w = attente.shift(); if (w) w(JSON.parse(l)); });
  let id = 0;
  const envoyer = (command, payload = {}) => new Promise(resolve => { attente.push(resolve); child.stdin.write(JSON.stringify({ id: ++id, command, payload }) + '\n'); });
  try {
    accepte(await envoyer('snapshot'));
    // Rafale sans pause : aucune n'est refusée, la fautive est la dernière.
    const rafale = await Promise.all([2, 0, 1].map(n => envoyer('set_tactics', { attack: ids[n], defense })));
    rafale.forEach(accepte);
    assert.equal(actions(dir), notees + 3);
    for (let n = 0; n < 200 && actions(dir) !== notees + 2; n++) await new Promise(r => setTimeout(r, 100));
    assert.equal(actions(dir), notees + 2, 'fautive retirée du journal sans attendre une autre commande');
    const refus = await envoyer('snapshot');
    assert.equal(refus.ok, false);
    assert.match(refus.error, /« forme » refusé avec la valeur 250/);
    const suite = await envoyer('snapshot');
    accepte(suite);
    assert.equal(suite.model.tactics.attack, ids[0]);
    accepte(await envoyer('shutdown'));
    await sortie;
  } finally { if (child.exitCode === null) child.kill(); }
});
