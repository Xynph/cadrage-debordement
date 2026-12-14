'use strict';
// Sonde « certitudes de classement » (14/12/2026) : joue des saisons Monde jusqu'au bout et, à chaque pas (y compris
// pendant un match en cours), relève les mots annoncés par la projection du moteur (model.leagues[].rows[].certitude).
// En fin de saison, chaque mot est confronté au classement final réel : ce qui est annoncé doit se réaliser, et ne
// jamais changer en cours de route. Usage : node scripts/sonde-certitudes.cjs --graine 7 [--saisons 1] [--club 29]
const assert = require('node:assert/strict');
const { ouvrirSaison, jouerSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('../tests/helpers/scene-match-talks.cjs');

const arg = (nom, defaut) => { const i = process.argv.indexOf('--' + nom); return i > 0 ? process.argv[i + 1] : defaut; };
const graine = Number(arg('graine', 7)), saisons = Number(arg('saisons', 1)), club = Number(arg('club', 29));

function releve(model, journal, pas) {
  for (const l of model.leagues) {
    const groupes = l.pools ? l.pools.map(p => p.rows) : [l.rows];
    groupes.forEach((rows, g) => {
      for (const r of rows) {
        const cle = l.id + '|' + g + '|' + r.id, vu = journal.get(cle) || new Map();
        if (r.certitude) {
          // Un mot peut se préciser (« Maintenu » puis « Qualifié »), jamais disparaître : chaque mot vu est vérifié.
          if (!vu.has(r.certitude)) vu.set(r.certitude, { mot: r.certitude, pas, ligue: l.id, groupe: g, club: r.id, rang: r.rank, points: r.points });
          journal.set(cle, vu);
        } else if (vu.size) throw new Error(`${cle} : ${[...vu.keys()].join('/')} puis rien (pas ${pas})`);
      }
    });
  }
}

function verifier(model, journal, jeu) {
  const run = src => jeu.bridge.vm.run(src);
  const finaux = new Map(), tailles = new Map();
  for (const l of model.leagues) {
    const groupes = l.pools ? l.pools.map(p => p.rows) : [l.rows];
    groupes.forEach((rows, g) => { tailles.set(l.id + '|' + g, rows.length); for (const r of rows) finaux.set(l.id + '|' + g + '|' + r.id, r.rank); });
  }
  const zones = JSON.parse(run('JSON.stringify(CDWorldStandingsZones.competitions)'));
  const bilan = {};
  const faux = [];
  for (const [cle, vus] of journal) for (const e of vus.values()) {
    const rang = finaux.get(cle), z = zones[e.ligue]?.zones || [];
    const fin = Math.max(0, ...z.filter(x => ['bye', 'playoff'].includes(x.kind)).map(x => x.to));
    const dir = z.find(x => x.kind === 'relegation'), barrage = z.find(x => x.kind === 'relegation-playoff');
    const prem = Math.min(...[dir, barrage].filter(Boolean).map(x => x.from));
    const pool = ['champions', 'challenge'].includes(e.ligue);
    const ok = {
      'Qualifié': pool ? rang <= 3 : rang <= fin,
      'Non qualifié': rang > fin,
      'Maintenu': rang < prem,
      'Relégué': !!dir && rang >= dir.from,
    }[e.mot];
    bilan[e.ligue + ' ' + e.mot] = (bilan[e.ligue + ' ' + e.mot] || 0) + 1;
    if (!ok) faux.push({ ...e, rangFinal: rang });
  }
  return { bilan, faux, nbLignes: finaux.size };
}

(function main() {
  const t0 = Date.now();
  const { jeu, model: depart } = ouvrirSaison({ graine, saison: 1, carriere: { club } });
  let model = depart;
  const resumes = [];
  for (let s = 1; s <= saisons; s++) {
    const journal = new Map();
    let pas = 0;
    releve(model, journal, pas++);
    for (let g = 0; g < 200 && jeu.bridge.vm.run('S.phase') !== 'ended'; g++) {
      model = jeu.regler(model);
      releve(model, journal, pas++);
      if (jeu.bridge.vm.run('S.phase') === 'ended') break;
      if (model.next) {
        model = jouerLeMatch(jeu, model, { delegue: false });
        releve(model, journal, pas++); // match en cours
        model = skipMatchTalk(jeu.call('delegate'), jeu.call);
        model = model.meta.calendarCadence ? model : jeu.regler(jeu.call('finish_round'));
      } else model = jeu.regler(jeu.call('finish_round'));
      releve(model, journal, pas++);
    }
    releve(model, journal, pas++);
    const { bilan, faux, nbLignes } = verifier(model, journal, jeu);
    resumes.push({ saison: s, pas, nbLignes, annonces: [...journal.values()].reduce((n, v) => n + v.size, 0), bilan, faux });
    console.log(JSON.stringify({ graine, saison: s, pas, annonces: [...journal.values()].reduce((n, v) => n + v.size, 0), bilan, faux: faux.length, exemples: faux.slice(0, 5), secondes: Math.round((Date.now() - t0) / 1000) }));
    if (s < saisons) model = saisonSuivante(jeu);
  }
  jeu.fermer();
  assert.equal(resumes.reduce((n, r) => n + r.faux.length, 0), 0, 'certitude fausse annoncée');
})();
