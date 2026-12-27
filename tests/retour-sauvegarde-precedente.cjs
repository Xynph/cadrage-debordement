'use strict';
// Carrière bloquée sans autre issue (décision de Léo, 25/12/2026, option A de #2058), vrai moteur Monde : une journée refusée quel que
// soit le tirage propose de revenir à la sauvegarde précédente de la MÊME carrière, avec sa date de jeu. La partie en cours est rangée
// et se rouvre telle quelle. Fichiers seuls (coupures, disque plein, double clic) : tests/sauvegardes-pertes.cjs.
// Faute posée pour ce test : le jour FAUTIF, la forme d'un joueur passe à 250 (plage de la sauvegarde : 0-100), comme filet-autre-tirage.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=2048', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test, before, after } = require('node:test');
const dilemmes = require('../native/engine/dilemmes-carriere.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const secours = require('../native/engine/profil-secours.cjs'), slots = require('../native/engine/career-slots.cjs');

const OPTIONS = { journal: true, deferredCommits: true, lightErrors: true, testVm: true, dilemmes: true };
const plus = (date, n) => new Date(Date.parse(date + 'T12:00:00Z') + n * 86400000).toISOString().slice(0, 10);
const dossier = dir => path.join(dir, 'PrototypeGodot'), fichier = (dir, nom) => path.join(dossier(dir), nom);
const accepte = r => { assert.equal(r.ok, true, r.error); return r.model; };
let racine, origine, depart, consigne, defense, copies = 0;
before(() => {
  racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-retour-'));
  origine = path.join(racine, 'origine');
  // Sauvegarde précédente au jour J, dernière sauvegarde à J+1.
  const jeu = M.ouvrir({ dataDir: origine, ...OPTIONS });
  try {
    let model = M.creer(jeu);
    depart = model.meta.calendarToday; defense = model.tactics.defense; consigne = model.tactics.attacks.find(a => a.id !== model.tactics.attack).id;
    jeu.call('save');
    model = jeu.regler(jeu.call('advance_day', { fromDate: depart }));
    assert.equal(model.meta.calendarToday, plus(depart, 1));
    jeu.call('save');
  } finally { jeu.bridge.close(); }
  const FIN = 'finally{for(const st of touches)st.score=borne(st.score,20,95);touches.clear();}', source = dilemmes.factory.toString();
  assert.ok(source.includes(FIN), 'fin de commande retrouvée dans dilemmes-carriere.cjs');
  const faute = `if(nativeCommand==='advance_day'&&(CDPreseason.pending(S)?.today??CDWorldCareer.calendarToday(S))===${JSON.stringify(plus(depart, 2))})S.clubs[S.club].players[0].condition=250;`;
  dilemmes.factory = new Function('return (' + source.replace(FIN, () => FIN.slice(0, -1) + faute + '}') + ')')();
});
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });

// Partie rouverte à J+1, une consigne donnée, puis le jour bloqué. `preparer` : fichiers changés avant l'ouverture.
function bloquer(preparer = () => {}, decision = true) {
  const dir = path.join(racine, 'copie-' + (++copies));
  fs.cpSync(origine, dir, { recursive: true }); fs.rmSync(fichier(dir, 'profil.lock'), { force: true });
  preparer(dir);
  const jeu = M.ouvrir({ dataDir: dir, ...OPTIONS });
  const host = { bridge: jeu.bridge, archivedOnExit: null, create: createBridge, options: { dataDir: dir, seed: 4242, now: 1794315600000, dailyCalendar: true, mandatoryPress: true, internationalCareer: true, matchHighlights: 'dynamique', ...OPTIONS } };
  const brut = (command, payload = {}) => host.bridge.handle({ id: 1, command, payload });
  const revenir = p => secours.command({ id: 2, command: 'restore_previous', payload: { confirmed: true, repere: p.repere, jour: p.jour } }, host);
  if (decision) accepte(brut('set_tactics', { attack: consigne, defense }));
  const premier = brut('advance_day', { fromDate: plus(depart, 1) });
  if (premier.ok) host.bridge.handle.flush();
  const refus = premier.ok ? brut('snapshot') : premier;
  assert.equal(refus.ok, false, 'journée refusée');
  assert.equal(refus.model.meta.calendarToday, plus(depart, 1), 'retour à la veille');
  return { dir, host, brut, revenir, refus, annulation: refus.model.meta.annulation };
}

test('journée bloquée : la sauvegarde précédente est proposée, on y revient, la partie quittée se rouvre telle quelle', { timeout: 900000 }, () => {
  const j = bloquer();
  try {
    const p = j.annulation.precedente;
    assert.equal(p?.jour, depart, 'date de jeu de la sauvegarde précédente');
    assert.match(j.annulation.texte, /ou reviens à ta sauvegarde précédente, au \d+(er)? \S+ \d{4}\.$/);
    assert.equal(accepte(j.brut('snapshot')).meta.annulation, undefined, 'proposée une seule fois par refus');
    // Sans confirmation : rien.
    assert.equal(secours.command({ id: 3, command: 'restore_previous', payload: { repere: p.repere } }, j.host).ok, false);
    const r = j.revenir(p), model = accepte(r);
    assert.equal(r.reopened, true);
    assert.equal(model.meta.calendarToday, depart); assert.ok(!model.meta.recoveryRequired);
    assert.notEqual(model.tactics.attack, consigne, 'partie d’avant la consigne');
    assert.equal(r.careerSlots.saved.length, 1, 'partie en cours dans « Mes carrières »');
    assert.equal(r.careerSlots.saved[0].avantRetour, true, 'dite « Avant retour »');
    // Second clic : refusé, rien ne bouge.
    const double = j.revenir(p);
    assert.equal(double.ok, false); assert.match(double.error, /plus disponible/);
    assert.equal(accepte(j.brut('snapshot')).meta.calendarToday, depart); assert.equal(slots.list(dossier(j.dir)).length, 1);
    // La partie reprise avance et s'enregistre.
    accepte(j.brut('save'));
    // La partie rangée se rouvre au jour où elle était, consigne comprise ; rien n'a disparu.
    const retour = accepte(slots.command({ id: 4, payload: { action: 'open', id: r.careerSlots.saved[0].id } }, j.host));
    assert.equal(retour.meta.calendarToday, plus(depart, 1)); assert.equal(retour.tactics.attack, consigne);
    assert.equal(slots.list(dossier(j.dir)).length, 1, 'l’autre partie est rangée à son tour');
  } finally { j.host.bridge.close(); }
});

test('rien à proposer : autre carrière, sauvegarde abîmée, refusée par le contrôle, absente ou identique ; le message seul', { timeout: 900000 }, () => {
  const P = 'donnees-precedentes.json', changer = geste => dir => {
    const file = fichier(dir, P), saved = JSON.parse(fs.readFileSync(file, 'utf8')), s = JSON.parse(saved.store['bdt-v1']);
    geste(s.state && typeof s.state === 'object' ? s.state : s); saved.store['bdt-v1'] = JSON.stringify(s); fs.writeFileSync(file, JSON.stringify(saved));
  };
  const cas = {
    'autre carrière': changer(s => { s.careerVariation.seed++; }),
    'abîmée': dir => { const o = fs.readFileSync(fichier(dir, P)); fs.writeFileSync(fichier(dir, P), o.subarray(0, o.length >> 1)); },
    'refusée par le contrôle': changer(s => { s.clubs[s.club].players[0].condition = 250; }),
    'absente': dir => fs.unlinkSync(fichier(dir, P)),
    'identique': dir => fs.copyFileSync(fichier(dir, 'donnees.json'), fichier(dir, P)),
  };
  for (const [nom, preparer] of Object.entries(cas)) {
    const j = bloquer(preparer, nom !== 'identique');
    try {
      assert.equal(j.annulation.precedente, undefined, nom);
      assert.match(j.annulation.texte, /ou rouvre une sauvegarde plus ancienne dans « Mes carrières »\.$/, nom);
    } finally { j.host.bridge.close(); }
  }
});

test('disque plein pendant le retour : refusé en clair, la partie reste ouverte au même jour', { timeout: 900000 }, () => {
  const j = bloquer(), vrai = fs.openSync;
  try {
    fs.openSync = (f, mode, ...r) => { if (mode === 'wx' || mode === 'w') throw Object.assign(Error('ENOSPC: no space left on device'), { code: 'ENOSPC', syscall: 'open' }); return vrai(f, mode, ...r); };
    let r; try { r = j.revenir(j.annulation.precedente); } finally { fs.openSync = vrai; }
    assert.equal(r.ok, false); assert.match(r.error, /le disque est plein/); assert.doesNotMatch(r.error, /ENOSPC/);
    const model = accepte(j.brut('snapshot'));
    assert.equal(model.meta.calendarToday, plus(depart, 1)); assert.equal(model.tactics.attack, consigne);
    assert.deepEqual(slots.list(dossier(j.dir)), []);
    // Place rendue : le même bouton marche.
    assert.equal(accepte(j.revenir(j.annulation.precedente)).meta.calendarToday, depart);
  } finally { fs.openSync = vrai; j.host.bridge.close(); }
});
