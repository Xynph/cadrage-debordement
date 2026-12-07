'use strict';
// Imprévus rares (native/engine/imprevus.cjs, cadrage du 07/12/2026) : gel, car bloqué, polémique d'arbitrage.
// Règles du moteur seulement : rien d'actif sans le marqueur `imprevusVersion`, que le jeu n'écrit pas encore.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const I = require('../native/engine/imprevus.cjs');
const R = I.REGLES;

const CLUB = 3, MEMBRES = [...Array(14).keys()];
const dateDe = n => new Date(Date.parse('2026-09-05T00:00:00Z') + n * 7 * 86400000).toISOString().slice(0, 10);
// Saison synthétique : 26 journées hebdomadaires, domicile une fois sur deux, puis une demi-finale.
function rencontres(club = CLUB, competitionId = 'elite') {
  const out = [];
  for (let r = 1; r <= 26; r++) {
    const adv = MEMBRES.filter(x => x !== club)[(r - 1) % 13];
    const home = r % 2 === 1;
    out.push({ id: `${competitionId}:2026:league:${r}:0`, competitionId, round: r, phase: 'league', date: dateDe(r - 1), homeId: home ? club : adv, awayId: home ? adv : club });
  }
  out.push({ id: `${competitionId}:2026:semi:1:0`, competitionId, round: 1, phase: 'semi', date: dateDe(27), homeId: club, awayId: 0 });
  return out;
}
function etat(graine = 'g1', { marque = true, ligue = 'elite' } = {}) {
  const s = { season: 1, club: CLUB, careerVariation: { seed: graine }, worldMode: { leagues: { [ligue]: { members: MEMBRES } }, fixtures: rencontres(CLUB, ligue) } };
  if (marque) s.imprevusVersion = 1;
  return s;
}
const recule = (d, n) => new Date(Date.parse(d + 'T00:00:00Z') - n * 86400000).toISOString().slice(0, 10);
const avance = (d, n) => recule(d, -n);
const rencontreGel = s => s.worldMode.fixtures.find(f => f.phase === 'league' && f.homeId === CLUB && f.date.slice(5, 7) === '12');
const rencontreCar = s => s.worldMode.fixtures.find(f => f.phase === 'league' && f.awayId === CLUB && f.round < 26);
const rencontrePol = s => s.worldMode.fixtures.find(f => f.phase === 'league' && f.round === 5);
const ctxPol = f => ({ fixture: f, pour: 20, contre: 24, minuteFait: 77 });

test('Sans marqueur : rien ne s’ouvre, aucun bloc d’état, sauvegarde sans version refusée si bloc', () => {
  const s = etat('g1', { marque: false }), avant = JSON.stringify(s);
  for (const f of s.worldMode.fixtures) {
    assert.equal(I.tirer(s, 'gel', { fixture: f }, recule(f.date, 2)), null);
    assert.equal(I.ouvrir(s, 'car', { fixture: f }, f.date), null);
    assert.equal(I.ouvrir(s, 'polemique', ctxPol(f), avance(f.date, 1)), null);
  }
  assert.deepEqual(I.avancer(s, '2027-06-30'), []);
  assert.deepEqual(I.vue(s), { dossiers: [] });
  assert.equal(JSON.stringify(s), avant);
  assert.equal(I.valider(s), true);
  assert.throws(() => I.valider({ ...s, imprevus: { dossiers: [] } }), /sans version/);
});

test('Le jeu n’appelle pas le module : seul ce test le charge (rien d’actif en carrière)', () => {
  const racine = path.join(__dirname, '..');
  const lus = [];
  for (const dossier of ['native/engine', 'dist', 'native/godot']) {
    const pile = [path.join(racine, dossier)];
    while (pile.length) {
      const d = pile.pop();
      for (const e of fs.readdirSync(d, { withFileTypes: true })) {
        const p = path.join(d, e.name);
        if (e.isDirectory()) { if (!['node_modules', '.godot', 'art', 'assets'].includes(e.name)) pile.push(p); continue; }
        if (!/\.(c?js|gd)$/.test(e.name) || e.name === 'imprevus.cjs') continue;
        if (/imprevus(?:\.cjs|\.json)/.test(fs.readFileSync(p, 'utf8'))) lus.push(path.relative(racine, p));
      }
    }
  }
  assert.deepEqual(lus, []);
});

test('Tirage par empreinte : même carrière, mêmes dossiers ; aucun appel à Math.random', () => {
  const orig = Math.random;
  Math.random = () => { throw Error('Math.random appelé'); };
  try {
    const jouer = graine => {
      const s = etat(graine), out = [];
      for (const f of s.worldMode.fixtures) {
        for (const [type, ctx, d] of [['gel', { fixture: f }, recule(f.date, 2)], ['car', { fixture: f }, f.date], ['polemique', ctxPol(f), avance(f.date, 1)]]) {
          const x = I.ouvrir(s, type, ctx, d);
          if (x) { I.decider(s, x.id, x.choix[1], d); out.push(x.id); }
        }
        I.avancer(s, avance(f.date, 1));
      }
      return JSON.stringify(s.imprevus);
    };
    assert.equal(jouer('g7'), jouer('g7'));
    assert.notEqual(jouer('g7'), jouer('g8'));
  } finally { Math.random = orig; }
});

test('Plafonds : 3 par saison, 42 jours d’écart, ni dernière journée ni phase finale, un dossier ouvert à la fois', () => {
  const s = etat('plafond'), F = s.worldMode.fixtures;
  const derniere = F.find(f => f.round === 26), finale = F.find(f => f.phase === 'semi');
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(derniere), avance(derniere.date, 1)).raison, 'derniere-journee');
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(finale), avance(finale.date, 1)).raison, 'phase');
  const a = I.ouvrir(s, 'polemique', ctxPol(F[0]), avance(F[0].date, 1));
  assert.ok(a);
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(F[8]), avance(F[8].date, 1)).raison, 'en-cours');
  I.decider(s, a.id, 'se_taire', avance(F[0].date, 1));
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(F[3]), avance(F[3].date, 1)).raison, 'ecart');
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(F[0]), avance(F[0].date, 1)).raison, 'deja');
  const b = I.ouvrir(s, 'polemique', ctxPol(F[6]), avance(F[6].date, 1)); I.decider(s, b.id, 'regretter', avance(F[6].date, 1));
  const c = I.ouvrir(s, 'polemique', ctxPol(F[12]), avance(F[12].date, 1)); I.decider(s, c.id, 'regretter', avance(F[12].date, 1));
  assert.equal(I.peutOuvrir(s, 'polemique', ctxPol(F[20]), avance(F[20].date, 1)).raison, 'plafond');
  // Polémique : défaite de 7 points au plus, fait tardif.
  const t = etat('score');
  const j1 = avance(F[0].date, 1);
  assert.equal(I.peutOuvrir(t, 'polemique', { fixture: F[0], pour: 10, contre: 18, minuteFait: 75 }, j1).raison, 'score');
  assert.equal(I.peutOuvrir(t, 'polemique', { fixture: F[0], pour: 20, contre: 20, minuteFait: 75 }, j1).raison, 'score');
  assert.equal(I.peutOuvrir(t, 'polemique', { fixture: F[0], pour: 20, contre: 22, minuteFait: 40 }, j1).raison, 'fait');
  // Gel : domicile en décembre-février ; car : à l'extérieur.
  const ete = F.find(f => f.homeId === CLUB && f.date.slice(5, 7) === '09');
  assert.equal(I.peutOuvrir(t, 'gel', { fixture: ete }, ete.date).raison, 'rencontre');
  assert.equal(I.peutOuvrir(t, 'car', { fixture: rencontreGel(t) }, rencontreGel(t).date).raison, 'rencontre');
});

test('Étranger : polémique seule, instance « Ligue » ; règles françaises en France', () => {
  const s = etat('etr', { ligue: 'prem' });
  assert.equal(I.france(s), false);
  const fg = rencontreGel(s), fc = rencontreCar(s), fp = rencontrePol(s);
  assert.equal(I.peutOuvrir(s, 'gel', { fixture: fg }, recule(fg.date, 2)).raison, 'etranger');
  assert.equal(I.peutOuvrir(s, 'car', { fixture: fc }, fc.date).raison, 'etranger');
  const d = I.ouvrir(s, 'polemique', ctxPol(fp), avance(fp.date, 1));
  I.decider(s, d.id, 'accuser', avance(fp.date, 1));
  assert.equal(I.effets(s, d.id).instance, R.polemique.instances.autre);
  const f = etat('fr');
  const e = I.ouvrir(f, 'polemique', ctxPol(rencontrePol(f)), avance(rencontrePol(f).date, 1));
  I.decider(f, e.id, 'accuser', avance(rencontrePol(f).date, 1));
  assert.equal(I.effets(f, e.id).instance, R.polemique.instances.france);
});

test('Gel : 4 choix avec avis du staff, frise alerte → décision → verdict → facture, match toujours le même jour', () => {
  const issues = new Set();
  for (let g = 0; g < 300; g++) {
    const s = etat('gel' + g), f = rencontreGel(s), alerte = recule(f.date, 2);
    const d = I.ouvrir(s, 'gel', { fixture: f }, alerte);
    assert.equal(d.choix.length, 4);
    const v = I.vue(s).dossiers[0];
    assert.deepEqual(v.choix.map(c => c.id), ['bacher', 'substitution', 'attendre', 'decaler_heure']);
    assert.ok(v.choix.every(c => R.avis.tons.includes(c.ton) && typeof c.role === 'string'));
    assert.ok(['leger', 'dur'].includes(v.faits.expert));
    // Jamais l'effet exact avant d'agir.
    assert.equal(JSON.stringify(v).match(/montant|billetterie|gravite|coupEnvoi|fraicheur/), null);
    assert.equal(I.effets(s, d.id), null);
    const choix = d.choix[g % 4];
    I.decider(s, d.id, choix, recule(f.date, 1));
    const r = I.effets(s, d.id);
    issues.add(r.issue);
    if (choix === 'substitution') assert.equal(r.issue, 'substitution');
    if (r.gravite === 'leger' && choix !== 'substitution') assert.equal(r.issue, 'maintenu');
    assert.ok(r.coupEnvoiDecale <= 30);
    assert.equal(I.vue(s).dossiers[0].verdict, undefined);
    assert.deepEqual(I.avancer(s, f.date).map(x => x.etape), ['verdict']);
    assert.ok(I.vue(s).dossiers[0].verdict.issue);
    const fin = I.avancer(s, avance(f.date, R.gel.factureJoursApres));
    if (r.facture.length) {
      assert.deepEqual(fin.map(x => x.etape), ['facture']);
      assert.deepEqual(I.vue(s).dossiers[0].frise.map(x => x.etape), ['alerte', 'decision', 'verdict', 'facture']);
      assert.ok(I.vue(s).dossiers[0].facture.every(l => l.montant > 0));
    }
    assert.equal(s.imprevus.dossiers[0].etat, 'clos');
    I.valider(JSON.parse(JSON.stringify(s)));
  }
  assert.deepEqual([...issues].sort(), ['maintenu', 'substitution', 'urgence']);
});

test('Car bloqué : coup d’envoi décalé de 30 min au plus, jamais de forfait, délai demandé sans convocation', () => {
  let convoc = 0, ecourte = 0;
  for (let g = 0; g < 400; g++) {
    const s = etat('car' + g), f = rencontreCar(s);
    const d = I.ouvrir(s, 'car', { fixture: f }, f.date);
    assert.ok(d.choix.length >= 3 && d.choix.length <= 4);
    const choix = d.choix[g % d.choix.length];
    I.decider(s, d.id, choix, f.date);
    const r = I.effets(s, d.id);
    assert.ok(r.coupEnvoiDecale >= 0 && r.coupEnvoiDecale <= R.car.decalageMax);
    assert.ok(R.car.presenceAvantMinutes - r.retard + r.coupEnvoiDecale >= 0, 'arrivée après le coup d’envoi décalé');
    assert.ok(r.fraicheur >= 1 && r.fraicheur <= R.car.fraicheurMax);
    assert.ok(['complet', 'ecourte', 'bacle'].includes(r.echauffement));
    if (choix === 'demander_delai') assert.equal(r.convocation, false);
    if (r.convocation) { convoc++; assert.equal(r.amende, R.car.amende); }
    if (r.echauffement !== 'complet') ecourte++;
    I.avancer(s, avance(f.date, 30));
    assert.equal(s.imprevus.dossiers[0].etat, 'clos');
    I.valider(JSON.parse(JSON.stringify(s)));
  }
  assert.ok(convoc > 0 && ecourte > 0);
});

test('Polémique : se taire ou regretter sans amende, accuser souvent puni, verdict une semaine après', () => {
  const amendes = { se_taire: 0, regretter: 0, accuser: 0, saisir_prive: 0 };
  for (let g = 0; g < 200; g++) {
    for (const choix of Object.keys(amendes)) {
      const s = etat('pol' + g), f = rencontrePol(s), j1 = avance(f.date, 1);
      const d = I.ouvrir(s, 'polemique', ctxPol(f), j1);
      I.decider(s, d.id, choix, j1);
      const r = I.effets(s, d.id), [a, b] = R.polemique.choix[choix].amende;
      if (r.amende) { amendes[choix]++; assert.ok(r.amende >= a && r.amende <= b && r.convocation); }
      assert.equal(s.imprevus.dossiers[0].verdict, avance(j1, R.polemique.verdictJoursApres));
      assert.deepEqual(I.avancer(s, avance(j1, 6)), []);
      I.avancer(s, avance(j1, 7));
      assert.equal(s.imprevus.dossiers[0].etat, 'clos');
    }
  }
  assert.equal(amendes.se_taire + amendes.regretter + amendes.saisir_prive, 0);
  assert.ok(amendes.accuser > 140);
});

test('Sans réponse à l’échéance : le staff choisit (avis le plus favorable)', () => {
  const s = etat('staff'), f = rencontrePol(s), j1 = avance(f.date, 1);
  const d = I.ouvrir(s, 'polemique', ctxPol(f), j1);
  assert.deepEqual(I.avancer(s, avance(j1, 2)), []);
  I.avancer(s, avance(j1, 3));
  assert.equal(d.choisi.parStaff, true);
  assert.equal(d.choisi.id, I.choixStaff(d));
  assert.equal(d.choisi.date, d.echeance);
  assert.throws(() => I.decider(s, d.id, 'accuser', avance(j1, 3)), /déjà tranché/);
});

test('Gel et car sans réponse : le staff tranche avant le match, effets connus au coup d’envoi', () => {
  for (let g = 0; g < 50; g++) {
    const s = etat('avant' + g), f = rencontreGel(s);
    const d = I.ouvrir(s, 'gel', { fixture: f }, recule(f.date, 2));
    assert.equal(d.echeance, recule(f.date, 1));
    assert.deepEqual(I.avancer(s, recule(f.date, 1)), []);
    // Jour du match : la décision du staff existe déjà, datée de la veille.
    assert.ok(I.avancer(s, f.date).some(x => x.etape === 'decision'));
    assert.equal(d.choisi.parStaff, true);
    assert.equal(d.choisi.date, recule(f.date, 1));
    assert.ok(I.effets(s, d.id));
    const t = etat('avantcar' + g), fc = rencontreCar(t);
    const c = I.ouvrir(t, 'car', { fixture: fc }, fc.date);
    assert.equal(c.echeance, fc.date);
    const avant = I.avantCoupEnvoi(t, fc.id);
    assert.equal(avant.length, 1);
    assert.ok(avant[0].effets && avant[0].effets.coupEnvoiDecale <= 30);
    assert.deepEqual(c.choisi, { id: I.choixStaff(c), date: fc.date, parStaff: true });
    // Décision déjà prise : rien ne change, les mêmes effets reviennent.
    assert.deepEqual(I.avantCoupEnvoi(t, fc.id), avant);
  }
});

test('Ouverture hors fenêtre refusée (jamais après le match pour gel et car), avancer ne bloque jamais', () => {
  const s = etat('fenetre'), fg = rencontreGel(s), fc = rencontreCar(s), fp = rencontrePol(s);
  for (const [type, ctx, d] of [
    ['gel', { fixture: fg }, fg.date], ['gel', { fixture: fg }, avance(fg.date, 1)], ['gel', { fixture: fg }, recule(fg.date, 3)],
    ['car', { fixture: fc }, avance(fc.date, 1)], ['car', { fixture: fc }, recule(fc.date, 1)],
    ['polemique', ctxPol(fp), fp.date], ['polemique', ctxPol(fp), avance(fp.date, 3)],
  ]) {
    assert.equal(I.peutOuvrir(s, type, ctx, d).raison, 'date', type + ' ' + d);
    assert.equal(I.ouvrir(s, type, ctx, d), null);
  }
  assert.equal(s.imprevus, undefined);
  // Un dossier régulier suivi d'avancées tardives ne lève jamais d'erreur.
  I.ouvrir(s, 'gel', { fixture: fg }, recule(fg.date, 2));
  for (let j = 0; j < 30; j++) assert.doesNotThrow(() => I.avancer(s, avance(fg.date, j)));
  assert.equal(s.imprevus.dossiers[0].etat, 'clos');
});

test('Réponse du manager après l’échéance refusée', () => {
  const s = etat('tard'), f = rencontreGel(s);
  const d = I.ouvrir(s, 'gel', { fixture: f }, recule(f.date, 2));
  assert.throws(() => I.decider(s, d.id, 'bacher', f.date), /Échéance/);
  assert.equal(d.etat, 'alerte');
  const t = etat('tardpol'), fp = rencontrePol(t), j1 = avance(fp.date, 1);
  const p = I.ouvrir(t, 'polemique', ctxPol(fp), j1);
  assert.throws(() => I.decider(t, p.id, 'accuser', avance(j1, 3)), /Échéance/);
  assert.doesNotThrow(() => I.decider(t, p.id, 'accuser', avance(j1, 2)));
});

test('Car bloqué par la neige seulement de décembre à février', () => {
  const vues = { ete: new Set(), hiver: new Set() };
  for (let g = 0; g < 300; g++) {
    for (const saison of ['ete', 'hiver']) {
      const s = etat('neige' + g);
      const f = s.worldMode.fixtures.find(x => x.phase === 'league' && x.awayId === CLUB && (saison === 'hiver' ? x.date.slice(5, 7) === '01' : x.date.slice(5, 7) === '09'));
      vues[saison].add(I.ouvrir(s, 'car', { fixture: f }, f.date).cause);
    }
  }
  assert.equal(vues.ete.has('neige'), false);
  assert.ok(vues.hiver.has('neige'));
});

test('Sauvegarde : aller-retour JSON valide, altérations refusées', () => {
  const s = etat('save'), f = rencontreGel(s);
  const d = I.ouvrir(s, 'gel', { fixture: f }, recule(f.date, 2));
  assert.equal(I.valider(JSON.parse(JSON.stringify(s))), true);
  const casse = fn => { const c = JSON.parse(JSON.stringify(s)); fn(c); return () => I.valider(c); };
  assert.throws(casse(c => { c.imprevusVersion = 2; }), /Version/);
  assert.throws(casse(c => { c.imprevus.dossiers[0].etat = 'inconnu'; }), /invalide/);
  assert.throws(casse(c => { c.imprevus.dossiers[0].choix.push('forfait'); }), /invalide/);
  assert.throws(casse(c => { c.imprevus.dossiers[0].resultat = {}; }), /invalide/);
  assert.throws(casse(c => { c.imprevus.extra = 1; }), /invalide/);
  I.decider(s, d.id, 'bacher', recule(f.date, 1));
  assert.equal(I.valider(JSON.parse(JSON.stringify(s))), true);
  assert.throws(casse(c => { c.imprevus.dossiers[0].frise.pop(); }), /Frise/);
});

test('Fréquences sur 1 500 saisons : environ 1,5 par saison, jamais plus de 3, 42 jours d’écart', () => {
  const N = 1500, total = { gel: 0, car: 0, polemique: 0 };
  let max = 0;
  for (let g = 0; g < N; g++) {
    const s = etat('freq' + g);
    for (const f of s.worldMode.fixtures) {
      const candidats = [['gel', { fixture: f }, recule(f.date, 2)], ['car', { fixture: f }, f.date]];
      // Quatre défaites serrées avec fait tardif par saison (occasionsParDefaut).
      if ([4, 10, 16, 22].includes(f.round)) candidats.push(['polemique', ctxPol(f), avance(f.date, 1)]);
      for (const [type, ctx, d] of candidats) {
        const x = I.tirer(s, type, ctx, d);
        if (x) { total[type]++; I.decider(s, x.id, I.choixStaff(x), d); }
      }
      I.avancer(s, avance(f.date, 1));
    }
    const L = s.imprevus?.dossiers ?? [];
    max = Math.max(max, L.length);
    const dates = L.map(d => d.ouvert).sort();
    for (let i = 1; i < dates.length; i++) assert.ok((Date.parse(dates[i]) - Date.parse(dates[i - 1])) / 86400000 >= 42);
  }
  const moy = Object.fromEntries(Object.entries(total).map(([k, v]) => [k, v / N]));
  const somme = moy.gel + moy.car + moy.polemique;
  console.log('Imprévus par saison :', JSON.stringify(moy), 'total', somme.toFixed(2), 'max', max);
  assert.ok(max <= 3);
  assert.ok(somme > 1.1 && somme < 1.7, 'total ' + somme);
  assert.ok(moy.gel > 0.3 && moy.gel < 0.6, 'gel ' + moy.gel);
  assert.ok(moy.car > 0.15 && moy.car < 0.4, 'car ' + moy.car);
  assert.ok(moy.polemique > 0.45 && moy.polemique < 0.9, 'polémique ' + moy.polemique);
});
