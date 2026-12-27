'use strict';
// Sauvegardes, derniers cas de perte (P1-11, 25/12/2026), fichiers seuls : aucune situation ne fait perdre la dernière copie
// de secours d'une carrière, ni ne la montre deux fois. Avec le moteur : tests/sauvegardes-pertes-moteur.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const slots = require('../native/engine/career-slots.cjs');

const lire = file => JSON.parse(fs.readFileSync(file, 'utf8'));
const profil = (graine, round) => JSON.stringify({ protocol: 1, seed: graine, clock: 1000 + round, store: { 'bdt-reglages': 'x',
  'bdt-v1': JSON.stringify({ club: 0, season: 2026, round, clubs: [{ name: 'Club ' + graine }], careerVariation: { version: 1, seed: graine, varyCurrent: true } }) } });
const carte = store => { const s = store?.['bdt-v1'] ? JSON.parse(store['bdt-v1']) : null; return s && s.careerVariation.seed + '/' + s.round; };
function vue(dir) {
  const contenu = file => { try { return carte(lire(file).store); } catch { return null; } };
  return { ouverte: contenu(path.join(dir, 'donnees.json')), secours: contenu(path.join(dir, 'donnees-precedentes.json')), liste: slots.list(dir).map(e => e.club.slice(5) + '/' + e.round).sort() };
}
// Toutes les copies de carrière présentes sur le disque, où qu'elles soient.
const copies = dir => fs.readdirSync(dir, { recursive: true }).filter(n => /\.json$/.test(n) && !/resume\.json$/.test(n))
  .map(n => { try { return carte(lire(path.join(dir, n)).store); } catch { return null; } }).filter(Boolean).sort();
function dossier(t) {
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-pertes-')), dir = path.join(temp, 'PrototypeGodot');
  fs.mkdirSync(dir);
  t.after(() => fs.rmSync(temp, { recursive: true, force: true }));
  const ecrire = (graine, round, precedente = round - 1) => {
    fs.writeFileSync(path.join(dir, 'donnees.json'), profil(graine, round));
    if (precedente !== null) fs.writeFileSync(path.join(dir, 'donnees-precedentes.json'), profil(graine, precedente));
  };
  return { temp, dir, ecrire };
}
// Ancien doublon : copie rangée de la carrière ouverte, sans secours, comme en laissaient les versions d'avant.
function doublon(dir) {
  const id = slots.sauverSous(dir, { nom: 'provisoire' });
  for (const nom of ['carriere.json', 'resume.json']) { const file = path.join(dir, 'Carrieres', id, nom), value = lire(file); delete value.nom; delete value.empreinte; fs.writeFileSync(file, JSON.stringify(value)); }
  return id;
}
const panne = (code, methode, quand, geste) => {
  const original = fs[methode];
  fs[methode] = (...args) => { if (quand(...args.map(String))) throw Object.assign(Error(code), { code, syscall: methode }); return original(...args); };
  try { return geste(); } finally { fs[methode] = original; }
};

test('point 1 : dossier rangé qui ne part pas, puis décision : pas de doublon, et le supprimer garde le secours', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(7, 5);
  const id = slots.stash(dir);
  panne('ENOSPC', 'renameSync', (de, vers) => path.basename(vers).startsWith('.supprimee-'), () => slots.restore(dir, id));
  assert.deepEqual(vue(dir), { ouverte: '7/5', secours: '7/4', liste: [] });
  ecrire(7, 6);
  assert.deepEqual(vue(dir), { ouverte: '7/6', secours: '7/5', liste: [] });
});

test('point 2 : supprimer le doublon qui porte le seul secours le rend à la carrière restante', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(7, 5);
  const ancien = doublon(dir), rangee = slots.stash(dir);
  // Aucune carrière ouverte : le secours passe à l'autre copie de la liste.
  slots.remove(dir, rangee, true);
  slots.restore(dir, ancien);
  assert.equal(vue(dir).secours, '7/4');
  // Carrière ouverte par son doublon sans secours, l'autre supprimé ensuite.
  const second = doublon(dir), encore = slots.stash(dir);
  slots.restore(dir, second);
  assert.equal(vue(dir).secours, null);
  slots.remove(dir, encore, true);
  assert.deepEqual(vue(dir), { ouverte: '7/5', secours: '7/4', liste: [] });
});

test('point 2 : la copie supprimée devient le secours quand il n’y en a aucun ; une autre carrière part en entier', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(8, 3);
  const autre = slots.stash(dir);
  ecrire(7, 5, null);
  const nommee = slots.sauverSous(dir, { nom: 'A' });
  fs.writeFileSync(path.join(dir, 'donnees.json'), profil(7, 6));
  // Disque plein : la suppression est refusée, rien ne bouge.
  assert.throws(() => panne('ENOSPC', 'openSync', file => file.includes('donnees-precedentes.json.tmp-'), () => slots.remove(dir, nommee, true)));
  assert.equal(slots.list(dir).length, 2);
  slots.remove(dir, nommee, true);
  assert.deepEqual(vue(dir), { ouverte: '7/6', secours: '7/5', liste: ['8/3'] });
  slots.remove(dir, autre, true);
  assert.deepEqual(copies(dir), ['7/5', '7/6'], 'la carrière supprimée ne laisse rien');
});

test('point 2 : carrière identique à une sauvegarde nommée, le secours suit', t => {
  const { temp, dir, ecrire } = dossier(t);
  const bridge = { handle: () => ({ ok: true, model: {} }), close() {} };
  const commander = (action, charge) => { const r = slots.command({ id: 1, payload: { action, ...charge } }, { bridge, create: () => bridge, options: { dataDir: temp } }); assert.equal(r.ok, true, r.error); };
  ecrire(8, 3);
  const autre = slots.stash(dir);
  ecrire(7, 5);
  const nommee = slots.sauverSous(dir, { nom: 'A' });
  commander('open', { id: autre });
  assert.deepEqual(vue(dir), { ouverte: '8/3', secours: '8/2', liste: ['7/5'] });
  commander('open', { id: nommee });
  slots.remove(dir, nommee, true);
  assert.deepEqual(vue(dir), { ouverte: '7/5', secours: '7/4', liste: ['8/3'] });
});

test('sauvegarde précédente tenue un instant pendant une réouverture : gardée, comme un journal qui a des décisions', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(8, 3);
  const id = slots.stash(dir);
  fs.writeFileSync(path.join(dir, 'donnees-precedentes.json'), profil(7, 9));
  fs.writeFileSync(path.join(dir, 'journal-actions.jsonl'), '{"journal":1,"base":"x"}\n{"c":"train"}\n');
  panne('EBUSY', 'openSync', file => path.basename(file) === 'donnees-precedentes.json', () => slots.restore(dir, id));
  assert.ok(copies(dir).includes('7/9'));
  assert.equal(fs.readdirSync(dir).filter(n => n.startsWith('journal-actions-conservees-')).length, 1);
});

test('ancienne version d’une sauvegarde remplacée : elle ne revient pas après une suppression', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(7, 5);
  const id = slots.sauverSous(dir, { nom: 'A' }), carrieres = path.join(dir, 'Carrieres');
  fs.cpSync(path.join(carrieres, id), path.join(carrieres, '.remplacee-' + id), { recursive: true });
  slots.remove(dir, id, true);
  assert.deepEqual(slots.list(dir), []);
});

// Points 6 et 10 : le disque est relevé avant chaque écriture d'un geste ; chaque relevé est une coupure possible.
let numero = 0;
function coupures(dir, geste) {
  const releves = [], gestes = ['renameSync', 'unlinkSync', 'rmSync', 'mkdirSync', 'openSync', 'writeFileSync'], originaux = {};
  const relever = nom => { const vers = path.join(path.dirname(dir), 'coupure-' + (++numero), 'PrototypeGodot'); releves.push({ dir: vers, nom }); for (const g of gestes) fs[g] = originaux[g]; try { fs.cpSync(dir, vers, { recursive: true }); } finally { poser(); } };
  const poser = () => { for (const g of gestes) fs[g] = (...args) => { if (g !== 'openSync' || args[1] !== undefined && args[1] !== 'r' && typeof args[1] !== 'number') relever(g + ' ' + path.basename(String(args[0]))); for (const h of gestes) fs[h] = originaux[h]; try { return originaux[g](...args); } finally { poser(); } }; };
  for (const g of gestes) originaux[g] = fs[g];
  poser();
  try { geste(); } finally { for (const g of gestes) fs[g] = originaux[g]; }
  assert.ok(releves.length > 1, 'coupures relevées : ' + releves.length);
  return releves;
}

test('points 6 et 10 : coupure à n’importe quel moment d’un rangement ou d’une réouverture', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(8, 3);
  const autre = slots.stash(dir);
  ecrire(7, 5);
  let rangee;
  const verifier = (releves, ouvertes) => {
    for (const r of releves) {
      const v = vue(r.dir), toutes = [v.ouverte, ...v.liste].filter(Boolean).sort();
      assert.deepEqual(toutes, ['7/5', '8/3'], r.nom + ' : chaque carrière une seule fois');
      assert.ok(ouvertes.includes(v.ouverte), r.nom);
      for (const secours of ['7/4', '8/2']) assert.ok(copies(r.dir).includes(secours), r.nom + ' : secours ' + secours);
      // Une décision sauvegardée ensuite ne fait pas réapparaître la carrière ouverte dans la liste (point 6).
      if (v.ouverte === '7/5') { fs.writeFileSync(path.join(r.dir, 'donnees.json'), profil(7, 6)); assert.deepEqual(vue(r.dir).liste, ['8/3'], r.nom); }
      // Sans carrière ouverte, chaque carrière se rouvre avec son secours.
      if (!v.ouverte) for (const e of slots.list(r.dir)) {
        slots.restore(r.dir, e.id);
        const o = vue(r.dir);
        assert.equal(o.secours, { '7/5': '7/4', '8/3': '8/2' }[o.ouverte], r.nom);
        slots.stash(r.dir);
      }
    }
  };
  verifier(coupures(dir, () => { rangee = slots.stash(dir); }), ['7/5', null]);
  verifier(coupures(dir, () => slots.restore(dir, autre)), [null, '8/3']);
  slots.stash(dir);
  assert.ok(rangee);
});

test('coupure à n’importe quel moment d’une suppression : la carrière ouverte garde un secours', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(7, 5);
  const ancien = doublon(dir), rangee = slots.stash(dir);
  slots.restore(dir, ancien);
  for (const r of coupures(dir, () => slots.remove(dir, rangee, true))) {
    assert.equal(vue(r.dir).ouverte, '7/5', r.nom);
    assert.ok(copies(r.dir).includes('7/4'), r.nom);
  }
});

test('disque plein ou fichier tenu à n’importe quelle écriture : aucune carrière ni aucun secours ne manque', t => {
  const { dir, ecrire } = dossier(t);
  ecrire(8, 3);
  const autre = slots.stash(dir);
  ecrire(7, 5);
  const gestes = ['renameSync', 'unlinkSync', 'rmSync', 'mkdirSync', 'openSync', 'writeFileSync'];
  // La panne touche la n-ième écriture seulement, ou toutes à partir d'elle.
  const essayer = (depart, geste, code, n, durable) => {
    const vers = path.join(path.dirname(dir), 'panne-' + (++numero), 'PrototypeGodot'), originaux = {};
    fs.cpSync(depart, vers, { recursive: true });
    let vu = 0, touche = false;
    for (const g of gestes) { originaux[g] = fs[g]; fs[g] = (...args) => {
      if (g !== 'openSync' || args[1] !== 'r' && args[1] !== undefined && typeof args[1] !== 'number') if (++vu === n || durable && vu > n) { touche = true; throw Object.assign(Error(code), { code, syscall: g }); }
      return originaux[g](...args); }; }
    try { geste(vers); } catch { /* refus : rien ne doit avoir bougé à moitié */ } finally { for (const g of gestes) fs[g] = originaux[g]; }
    const v = vue(vers), nom = [geste.name, code, n, durable].join(' ');
    assert.deepEqual([v.ouverte, ...v.liste].filter(Boolean).sort(), ['7/5', '8/3'], nom);
    for (const secours of ['7/4', '8/2']) assert.ok(copies(vers).includes(secours), nom + ' : secours ' + secours);
    return touche;
  };
  const ranger = d => slots.stash(d), rouvrir = d => slots.restore(d, autre);
  const tout = (depart, geste) => { for (const code of ['ENOSPC', 'EBUSY']) for (const durable of [false, true]) { let n = 1; while (essayer(depart, geste, code, n, durable)) n++; assert.ok(n > 5, 'pannes essayées : ' + n); } };
  tout(dir, ranger);
  slots.stash(dir);
  tout(dir, rouvrir);
});

// Retour à la sauvegarde précédente d'une carrière bloquée (décision de Léo, 25/12/2026) : 7/6 en mémoire, 7/5 enregistrée, 7/4
// précédente. L'enregistrement qui précède le changement remplace la précédente, comme le vrai (worker.cjs, persistNow).
const secours = require('../native/engine/profil-secours.cjs');
function bloquee(t) {
  const d = dossier(t);
  d.ecrire(8, 3); slots.stash(d.dir); d.ecrire(7, 5);
  return d;
}
function revenir(dir, { repere = secours.precedenteDe(dir, 'graine:7')?.repere, confirmed = true, refusee = false } = {}) {
  const poser = (nom, texte) => { const temp = path.join(dir, nom + '.essai'); fs.writeFileSync(temp, texte); fs.renameSync(temp, path.join(dir, nom)); };
  let relances = 0;
  const creer = () => {
    const relance = relances++ > 0;
    const handle = ({ command }) => {
      if (command === 'save') {
        try { poser('donnees-precedentes.json', fs.readFileSync(path.join(dir, 'donnees.json'))); poser('donnees.json', profil(7, 6)); }
        catch { return { ok: false, model: null, error: 'Écriture de sauvegarde impossible : le disque est plein.' }; }
      }
      return { ok: true, model: { meta: { recoveryRequired: refusee && relance && carte(lire(path.join(dir, 'donnees.json')).store) === '7/4' } } };
    };
    return { handle, close() {} };
  };
  const host = { bridge: creer(), create: creer, options: { dataDir: path.dirname(dir) } };
  return secours.command({ id: 1, payload: { confirmed, repere, jour: '2026-10-05' } }, host);
}

test('retour à la sauvegarde précédente : elle s’ouvre, la partie en cours est rangée, un second clic ne fait rien', t => {
  const { dir } = bloquee(t), repere = secours.precedenteDe(dir, 'graine:7').repere;
  const r = revenir(dir, { repere });
  assert.equal(r.ok, true, r.error); assert.equal(r.reopened, true);
  assert.deepEqual(vue(dir), { ouverte: '7/4', secours: null, liste: ['7/6', '8/3'] });
  assert.ok(copies(dir).includes('7/5'), 'la dernière sauvegarde suit la partie rangée');
  const double = revenir(dir, { repere });
  assert.equal(double.ok, false); assert.match(double.error, /plus disponible/);
  assert.deepEqual(vue(dir), { ouverte: '7/4', secours: null, liste: ['7/6', '8/3'] });
  // Elle seule est dite « Avant retour », même si son résumé est perdu et refait depuis la carrière.
  const marquees = () => slots.list(dir).filter(e => e.avantRetour).map(e => e.round);
  assert.deepEqual(marquees(), [6]);
  const id = slots.list(dir).find(e => e.round === 6).id;
  fs.unlinkSync(path.join(dir, 'Carrieres', id, 'resume.json'));
  assert.deepEqual(marquees(), [6], 'résumé refait');
  assert.equal(slots.list(dir).find(e => e.id === id).nom, undefined, 'pas une sauvegarde nommée');
  // La partie rangée se rouvre telle quelle, avec son secours.
  slots.stash(dir); slots.restore(dir, id);
  assert.deepEqual(vue(dir), { ouverte: '7/6', secours: '7/5', liste: ['7/4', '8/3'] });
  // Rouverte puis rangée comme les autres : elle ne porte plus ce nom.
  slots.stash(dir); assert.deepEqual(marquees(), []);
});

test('retour refusé : sans confirmation, autre carrière, fichier changé, illisible ou absent ; rien ne bouge', t => {
  const { dir } = bloquee(t), file = path.join(dir, 'donnees-precedentes.json');
  const essai = (nom, options) => { const avant = copies(dir), r = revenir(dir, options); assert.equal(r.ok, false, nom); assert.deepEqual(copies(dir), avant, nom); assert.equal(vue(dir).ouverte, '7/5', nom); assert.deepEqual(vue(dir).liste, ['8/3'], nom); };
  essai('sans confirmation', { confirmed: false });
  essai('autre fichier que celui montré', { repere: '1-2-3' });
  fs.writeFileSync(file, profil(8, 2));
  assert.equal(secours.precedenteDe(dir, 'graine:7'), null, 'autre carrière : jamais proposée');
  essai('autre carrière', { repere: secours.precedenteDe(dir, 'graine:8').repere });
  fs.writeFileSync(file, profil(7, 4).slice(0, 200));
  assert.equal(secours.precedenteDe(dir, 'graine:7'), null); essai('illisible', {});
  fs.unlinkSync(file);
  assert.equal(secours.precedenteDe(dir, 'graine:7'), null); essai('absente', {});
});

test('retour vers une sauvegarde que le moteur refuse : la partie quittée est rouverte', t => {
  const { dir } = bloquee(t), r = revenir(dir, { refusee: true });
  assert.equal(r.ok, false); assert.match(r.error, /ne s’ouvre pas/);
  assert.deepEqual(vue(dir), { ouverte: '7/6', secours: '7/5', liste: ['7/4', '8/3'] });
});

test('retour coupé, disque plein ou fichier tenu à n’importe quelle écriture : ni la partie ni la sauvegarde précédente ne manque', t => {
  const { dir } = bloquee(t), depart = path.join(path.dirname(dir), 'depart', 'PrototypeGodot');
  fs.cpSync(dir, depart, { recursive: true });
  const verifier = (d, nom) => {
    const v = vue(d), toutes = [v.ouverte, ...v.liste];
    assert.ok(toutes.includes('7/6') || v.ouverte === '7/5', nom + ' : partie en cours ' + JSON.stringify(v));
    assert.ok(copies(d).includes('7/4'), nom + ' : sauvegarde précédente');
    assert.ok(copies(d).includes('7/5'), nom + ' : dernière sauvegarde');
    assert.equal(new Set(toutes).size, toutes.length, nom + ' : aucune partie en double ' + JSON.stringify(v));
    assert.ok(toutes.includes('8/3'), nom + ' : autre carrière');
  };
  for (const r of coupures(dir, () => assert.equal(revenir(dir).ok, true))) verifier(r.dir, 'coupure ' + r.nom);
  const gestes = ['renameSync', 'unlinkSync', 'rmSync', 'mkdirSync', 'openSync', 'writeFileSync'];
  for (const code of ['ENOSPC', 'EBUSY']) for (const durable of [false, true]) for (let n = 1, touche = true; touche; n++) {
    const vers = path.join(path.dirname(dir), 'panne-' + (++numero), 'PrototypeGodot'), originaux = {};
    fs.cpSync(depart, vers, { recursive: true });
    touche = false; let vu = 0, reponse;
    for (const g of gestes) { originaux[g] = fs[g]; fs[g] = (...args) => {
      if (g !== 'openSync' || args[1] !== 'r' && args[1] !== undefined && typeof args[1] !== 'number') if (++vu === n || durable && vu > n) { touche = true; throw Object.assign(Error(code), { code, syscall: g }); }
      return originaux[g](...args); }; }
    try { reponse = revenir(vers); } finally { for (const g of gestes) fs[g] = originaux[g]; }
    const nom = [code, durable, n].join(' ');
    verifier(vers, nom);
    if (!reponse.ok) { assert.ok(reponse.error && !/ENOSPC|EBUSY/.test(reponse.error), nom + ' : ' + reponse.error); assert.notEqual(vue(vers).ouverte, '7/4', nom + ' : refusé, la partie en cours reste ouverte'); }
  }
});
