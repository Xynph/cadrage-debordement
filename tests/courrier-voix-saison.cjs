'use strict';
// Lettres réécrites au long de l'automne (marque voixCourrier, 02/01/2027) : du début de saison jusqu'à la première lettre du président, d'un
// joueur qui ne joue pas et du directeur sportif sur les contrats. La veille de chacune, la carrière est reprise avec les réglages du
// vrai jeu et jouée jusqu'à elle, puis coupée net : rouverte, même carrière et mêmes textes. Familles de plaisanteries relues au passage.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const V = require('../native/engine/club-mail-voix.json');
const R = require('../native/engine/club-mail-routine.json');

const CIBLES = ['president', 'contrats', 'temps_de_jeu'];
const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));
const sha = t => crypto.createHash('sha256').update(t, 'utf8').digest('hex');
const avancer = (jeu, m) => m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical' ? M.jouerLeMatch(jeu, m) : jeu.call('advance_day', { fromDate: m.meta.calendarToday });
const texte = m => { const p = V[m.type] ?? R.courrier[m.type] ?? R[m.type]; return (Array.isArray(p) ? p : p?.[m.vars?.cas])?.[m.t]; };

test('Président, temps de jeu, contrats : reçus, coupés net, rouverts à l’identique', { timeout: 880000 }, () => {
  const veilles = {}, recus = new Map(), jeu = M.ouvrir({ testVm: true, rapide: true, projectionMinimale: true, partieJoueur: true, arriveeClub: true, seed: 7 });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff', start: 'premiers-clubs', varyCurrent: true, detailedLeagues: ['elite', 'accession', 'nationale'] }));
    for (let n = 0; n < 240 && Object.keys(veilles).length < CIBLES.length && m.meta.calendarToday < '2026-12-20'; n++) {
      m = jeu.regler(m);
      const libre = !m.meta.calendarCadence?.matchReady && m.meta.calendarToday >= '2026-09-01' ? jeu.bridge.vm.etat() : null;
      m = avancer(jeu, m);
      for (const x of lire(jeu, 'S.clubMail?.mails||[]')) if (!recus.has(x.id)) { recus.set(x.id, x); if (libre && CIBLES.includes(x.type)) veilles[x.type] ??= libre; }
    }
  } finally { jeu.fermer(); }
  assert.deepEqual(Object.keys(veilles).sort(), [...CIBLES].sort(), 'les trois lettres sont arrivées');
  // Jamais deux plaisanteries de la même famille en moins d'une semaine, sauf quand tous les textes neufs d'une lettre en sont (une sur dix au plus).
  const droles = [...recus.values()].filter(x => Number.isInteger(x.t) && texte(x)?.blague && R[x.type] === undefined), proches = droles.filter((x, i) => droles.slice(0, i).some(y => y.date < x.date && texte(y).blague === texte(x).blague && Date.parse(x.date) - Date.parse(y.date) < 7 * 86400000));
  console.log(recus.size + ' lettres, ' + droles.length + ' plaisanteries, ' + proches.length + ' de la même famille dans la semaine');
  assert.ok(proches.length * 10 <= droles.length, proches.map(x => x.date + ' ' + x.type).join(', '));
  for (const cible of CIBLES) {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-voixs-')), coupe = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-voixs-')), options = { testVm: true, partieJoueur: true, arriveeClub: true, deferredCommits: true, journal: true, savePolicy: 'mois', seed: 7 };
    try {
      let etat, lus;
      const mails = j => lire(j, "nativeSystems.domain('clubMail').project(S).mails.map(m=>[m.id,m.type,m.sujet,m.corps])");
      const vrai = M.ouvrir({ ...options, dataDir: dir });
      try {
        vrai.call('new_career', { mode: 'world-champ', club: 29, feuille: 'staff' }); vrai.bridge.vm.reprendre(veilles[cible]); vrai.call('save');
        let m = vrai.regler(vrai.call('snapshot'));
        for (let j = 0; j < 4 && !lire(vrai, 'S.clubMail.mails').some(x => x.type === cible); j++) m = avancer(vrai, m);
        etat = lire(vrai, 'S'); lus = mails(vrai);
        fs.cpSync(dir, coupe, { recursive: true, filter: f => !f.endsWith('.lock') });
      } finally { vrai.fermer(); }
      const recue = etat.clubMail.mails.find(x => x.type === cible);
      assert.ok(recue, cible + ' : reçue'); assert.ok(Number.isInteger(recue.t) && texte(recue), cible + ' : tournure neuve');
      const lu = lus.find(x => x[0] === recue.id); assert.doesNotMatch(lu[2] + lu[3], /\{|\}|undefined|NaN| {2}/, lu[3]); console.log(cible + ' · ' + lu[2] + ' · ' + lu[3].replace(/\n+/g, ' / '));
      const apres = M.ouvrir({ ...options, dataDir: coupe });
      try { assert.deepEqual(mails(apres), lus, cible); assert.equal(sha(JSON.stringify(lire(apres, 'S'))), sha(JSON.stringify(etat)), cible + ' : même carrière'); } finally { apres.fermer(); }
    } finally { for (const d of [dir, coupe]) fs.rmSync(d, { recursive: true, force: true }); }
  }
});
