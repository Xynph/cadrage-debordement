'use strict';
// Négociation : pas de baisse de salaire sans contrepartie (native/engine/nego-donnant.cjs, décision de Léo du 30/12/2026,
// marque de journal « contrepartieSalaire »). Mode Monde : clubs 9 (gros budget) et 102 (petit budget).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const N = require('../native/engine/nego-donnant.cjs');

// Joué dans le moteur, dossiers remis à l'identique entre deux essais, rien gardé dans la carrière.
const sonde = () => {
  const D = nativeSystems.domain('negoDonnant'), garde = JSON.stringify(S.negoDonnant ?? null), out = [];
  const etaler = (l, n) => l.length <= n ? l : Array.from({ length: n }, (_, i) => l[Math.floor(i * l.length / n)]);
  const qui = etaler(club().players.filter(p => !p.espoirLoan).sort((a, b) => b.salary - a.salary), 14).map(p => [p, 'renew'])
    .concat(etaler(S.market.filter(p => p.salary >= 1000).sort((a, b) => b.salary - a.salary), 14).map(p => [p, 'recruit']));
  for (const [p, kind] of qui) {
    const cle = kind + ':' + p.id, l = {};
    for (const regle of ['avant', 'apres']) {
      globalThis.nativeAncienContrepartieSalaire = regle === 'avant';
      delete S.negoDonnant?.dossiers[cle];
      try { D.execute('nego_ouvrir', { playerId: p.id, kind }); } catch { continue; }
      const base = JSON.stringify(S.negoDonnant.dossiers[cle]), d0 = JSON.parse(base), s0 = d0.accord.salaire, dos = () => S.negoDonnant.dossiers[cle];
      if (d0.statut !== 'ouvert') continue;
      const remettre = () => { S.negoDonnant.dossiers[cle] = JSON.parse(base); };
      const jouer = (donne, n, sans) => { try { D.execute('nego_echange', { cle, donne, demande: { ...(n ? { salaire: n } : {}), ...(sans ? { sans } : {}) } }); } catch { return null; } return dos().echanges.at(-1); };
      const insister = donne => { let x = null; for (let n = Math.ceil(s0 * .15 / 100) * 100, k = 0; k < 8 && n >= 100; k++) {
        if (dos().statut !== 'ouvert' || dos().patience <= 1 && x && x.issue !== 'accepte') break;
        x = jouer(donne, n); if (!x) break;
        if (x.issue === 'contre') { n = x.contre.salaire; continue; }
        if (x.issue === 'accepte') donne = []; else n = Math.floor(n / 2 / 100) * 100;
      } return dos().statut === 'rompu' ? 0 : s0 - dos().accord.salaire; };
      const r = l[regle] = { salaire: s0, B: d0.B };
      remettre(); r.sans = insister([]); r.echanges = dos().echanges;
      const v = j => D.valeur(d0, { ...d0.accord, [j.sujet]: j.valeur }) - D.valeur(d0, d0.accord);
      const fort = D.jetons(S, d0).filter(j => j.sujet !== 'primeMatch').sort((a, b) => v(b) - v(a))[0];
      if (fort) {
        remettre(); r.fort = insister([fort.sujet]);
        // Donné d'abord sans rien demander : la baisse peut encore se réclamer au tour suivant.
        remettre(); jouer([fort.sujet], 0); const e = jouer([], 100); r.differe = e?.issue; r.fort1 = (() => { remettre(); return jouer([fort.sujet], 100)?.issue; })();
        // Baisse obtenue contre un logement, puis logement repris : non.
        if (D.jetons(S, d0).some(j => j.sujet === 'logement')) for (const f of [.3, .2, .12, .06]) {
          remettre(); const x = jouer(['logement'], Math.floor(s0 * f / 100) * 100); if (x?.issue === 'contre') jouer(['logement'], x.contre.salaire);
          if (dos().accord.salaire < s0 && dos().accord.logement) { r.repris = jouer([], 0, ['logement'])?.issue; break; }
        }
      }
      // Suivre la piste donnée par l'agent fait vraiment baisser le salaire.
      if (regle === 'apres') { remettre(); const n = Math.max(100, Math.floor(s0 * .08 / 100) * 100), x = jouer([], n), piste = Object.keys(dos().pistes || {})[0];
        if (piste) { const j = D.jetons(S, dos()).find(y => y.sujet === piste), avant = dos().accord.salaire; r.piste = piste; r.raison = x.raison; const y = j && jouer([piste], 100); r.suivie = y?.issue; r.gagne = avant - dos().accord.salaire; } }
      delete S.negoDonnant.dossiers[cle];
    }
    delete globalThis.nativeAncienContrepartieSalaire;
    if (l.avant && l.apres) out.push(l);
  }
  const G = JSON.parse(garde); if (G) S.negoDonnant = G; else delete S.negoDonnant;
  return out;
};
const somme = (l, f) => l.reduce((a, x) => a + f(x), 0);

function verifier(jeu, nom) {
  const r = JSON.parse(jeu.bridge.vm.run('JSON.stringify((' + sonde + ')())'));
  assert.ok(r.length >= 20, r.length + ' négociations');
  const part = (regle, k) => somme(r, x => x[regle][k] || 0) / somme(r, x => x[regle].salaire);
  console.log(nom, r.length, 'sans', part('avant', 'sans').toFixed(3), '→', part('apres', 'sans').toFixed(3), '· avec', part('avant', 'fort').toFixed(3), '→', part('apres', 'fort').toFixed(3));
  for (const x of r) assert.equal(x.apres.salaire, x.avant.salaire, 'même demande d’ouverture');
  assert.ok(part('avant', 'sans') > 0.05, 'règle d’avant : insister suffisait');
  assert.ok(part('apres', 'sans') <= 0.01, 'insister sans rien donner : ' + part('apres', 'sans'));
  for (const x of r) assert.ok(x.apres.sans <= x.apres.salaire * 0.021, 'un petit geste au plus : ' + x.apres.sans + ' / ' + x.apres.salaire);
  assert.ok(part('apres', 'fort') >= part('avant', 'fort') * 0.95, 'avec ce qui compte pour lui, la baisse d’avant');
  // Rien ne piège : donné d'abord, réclamé ensuite.
  for (const x of r) if (x.apres.fort1 === 'accepte') assert.equal(x.apres.differe, 'accepte', 'ce qui est donné reste acquis');
  const repris = r.filter(x => x.apres.repris);
  assert.ok(repris.length >= 5 && repris.every(x => x.apres.repris !== 'accepte'), 'le logement ne se reprend pas une fois payé en baisse');
  // L'agent dit ce qui le ferait bouger, et c'est vrai.
  const pistes = r.filter(x => x.apres.piste);
  assert.ok(pistes.length >= r.length / 2, pistes.length + ' pistes sur ' + r.length);
  for (const x of pistes) { assert.ok(x.apres.raison.length > 5); assert.doesNotMatch(x.apres.raison, /[{}]|undefined|NaN/); assert.equal(x.apres.suivie, 'accepte', JSON.stringify(x.apres)); assert.equal(x.apres.gagne, 100); }
  assert.ok(new Set(pistes.map(x => x.apres.raison)).size >= Math.min(8, pistes.length / 2), 'phrases variées');
  for (const x of r) for (const e of x.avant.echanges) assert.equal(e.raison, undefined, 'ancienne règle : aucune piste');
}
const options = { timeout: 900000 };

test('Grand club : sans contrepartie presque rien, avec contrepartie comme avant', options, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try { creer(jeu, 9); verifier(jeu, 'grand club'); } finally { jeu.fermer?.(); }
});

test('Répliques : assez de tournures, sans doublon', () => {
  const L = N.REGLAGES.contrepartie.repliques, toutes = Object.values(L).flat();
  for (const [k, l] of Object.entries(L)) assert.ok(l.length >= 4, k);
  for (const s of ['role', 'saisons', 'prime', 'clause', 'logement', 'primeMatch', 'primeSelection', 'hausse', 'departDescente']) assert.ok(L['piste:' + s], s);
  assert.equal(new Set(toutes).size, toutes.length);
});

// Moteur d'avant : la négociation se joue sans la règle, puis la marque est ôtée des lignes écrites. Même carrière ensuite
// (petit club) : règle d'avant et nouvelle comparées.
test('Petit club : ancienne ligne de journal rejouée avec l’ancienne règle ; sans contrepartie presque rien', options, () => {
  const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
  const E = require('./helpers/effets-simules.cjs'), J = require('../native/engine/action-journal.cjs');
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-nego-contrepartie-')), partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe');
  const reglages = { mandatoryPress: false, savePolicy: 'mois' }, lire = j => j.bridge.vm.run('JSON.stringify(S.negoDonnant)');
  let jeu = E.ouvrir(partie, reglages), fin;
  try {
    const m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    jeu.call('save');
    jeu.bridge.vm.run('globalThis.nativeAncienContrepartieSalaire=true');
    // Un dossier où insister suffisait.
    let e = null;
    for (const p of m.squad.filter(x => x.renewal?.available).sort((a, b) => b.salary - a.salary)) {
      const cle = 'renew:' + p.id;
      if (!jeu.brut('nego_ouvrir', { playerId: p.id, kind: 'renew' }).ok) continue;
      jeu.brut('nego_echange', { cle, donne: [], demande: { salaire: 100 } });
      e = JSON.parse(lire(jeu)).dossiers[cle].echanges[0];
      if (e?.issue === 'accepte') break;
    }
    assert.equal(e?.issue, 'accepte', 'règle d’avant : insister suffisait');
    fin = lire(jeu);
    E.couper(partie, coupe);
    verifier(jeu, 'petit club');
  } finally { jeu.bridge.close(); }
  try {
    const f = path.join(E.profil(coupe), J.FILE), l = E.lignes(coupe), nego = l.filter(x => x.c?.startsWith('nego_'));
    assert.ok(nego.length >= 2 && nego.every(x => x.contrepartieSalaire === true), 'marque écrite');
    fs.writeFileSync(f, l.map(({ contrepartieSalaire, ...reste }) => JSON.stringify(reste)).join('\n') + '\n');
    jeu = E.ouvrir(coupe, reglages);
    try { assert.equal(jeu.call('snapshot').meta.autosave.notice?.alert, false); assert.equal(lire(jeu), fin, 'même négociation après reprise'); } finally { jeu.bridge.close(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
