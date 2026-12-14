'use strict';
// Sonde : effectif du club géré (passif), entrées/sorties avec cause, semaine par semaine. Usage : --graine N --saisons 3
const fs = require('node:fs');
const { ouvrirSaison, saisonSuivante } = require('../tests/helpers/carriere-reprise.cjs');
const { jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const arg = (n, d) => { const i = process.argv.indexOf(n); return i >= 0 ? process.argv[i + 1] : d; };
const graine = Number(arg('--graine', 7)), saisons = Number(arg('--saisons', 3));
const out = arg('--sortie', 'temp/effectif-g' + graine + '.json');
const { jeu } = ouvrirSaison({ graine, saison: 1, options: {} });
const run = s => jeu.bridge.vm.run(s);
const lire = () => JSON.parse(run(`JSON.stringify({season:S.season,phase:S.phase,round:S.round,week:S.worldMode&&S.worldMode.week,club:S.club,
 mine:S.clubs[S.club].players.map(p=>[p.id,p.name,p.pos,p.age,p.contractEnd,p.dev&&p.dev.retireAge,p.rating,p.loan?1:0]),
 sizes:S.clubs.map(c=>c.players.length), academy:(S.development&&S.development.academy||[]).length,
 free:(S.economy.freeAgents||[]).map(p=>p.id), retired:(S.development.retired||[]).map(r=>r.id),
 owner:Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,c.id])))})`));
let prev = lire(); const journal = []; const bilans = [];
function diff(etiq) {
  const cur = lire(), a = new Map(prev.mine.map(x => [x[0], x])), b = new Map(cur.mine.map(x => [x[0], x]));
  const evt = [];
  for (const [id, x] of a) if (!b.has(id)) {
    let cause = 'inconnu';
    if (cur.retired.includes(id)) cause = 'retraite';
    else if (cur.free.includes(id)) cause = 'fin_contrat_libre';
    else if (cur.owner[id] !== undefined) cause = 'transfert->club' + cur.owner[id];
    evt.push({ sens: 'sortie', id, name: x[1], pos: x[2], age: x[3], fin: x[4], retire: x[5], note: x[6], cause });
  }
  for (const [id, x] of b) if (!a.has(id)) evt.push({ sens: 'entree', id, name: x[1], pos: x[2], age: x[3], fin: x[4], note: x[6], prete: x[7] });
  if (evt.length) journal.push({ etiq, season: cur.season, phase: cur.phase, week: cur.week, round: cur.round, avant: prev.mine.length, apres: cur.mine.length, evt });
  prev = cur;
  return cur;
}
const t0 = Date.now();
for (let s = 1; s <= saisons; s++) {
  let model = jeu.regler(jeu.call('snapshot'));
  const debut = lire();
  let tours = 0;
  for (let g = 0; g < 200 && run('S.phase') !== 'ended'; g++) {
    model = jeu.regler(model);
    if (run('S.phase') === 'ended') break;
    model = model.next ? jouerLeMatch(jeu, model) : jeu.regler(jeu.call('finish_round'));
    diff('s' + s + '-tour' + (++tours));
  }
  const fin = diff('s' + s + '-fin-de-saison');
  const ia = fin.sizes.filter((_, i) => i !== fin.club);
  const ageMoy = fin.mine.reduce((t, x) => t + x[3], 0) / fin.mine.length;
  const echeance = n => fin.mine.filter(x => x[4] <= fin.season + n).length;
  bilans.push({ saison: s, finDeSaison: { effectif: fin.mine.length, ageMoy: +ageMoy.toFixed(1), contratsFinis: echeance(0), contratsN1: echeance(1), retraiteProche: fin.mine.filter(x => x[5] - x[3] <= 1).length, academie: fin.academy,
    ia: { moy: +(ia.reduce((t, x) => t + x, 0) / ia.length).toFixed(1), min: Math.min(...ia), max: Math.max(...ia) } } });
  console.error('graine', graine, 'saison', s, 'fin: eff', fin.mine.length, 'contrats finis', echeance(0), 'retraites', fin.mine.filter(x => x[5] - x[3] <= 1).length, 'IA', JSON.stringify(bilans[bilans.length - 1].finDeSaison.ia), (Date.now() - t0) / 1000 + ' s');
  jeu.regler(jeu.call('snapshot'));
  saisonSuivante(jeu);
  const apres = diff('s' + s + '-bascule');
  const iaA = apres.sizes.filter((_, i) => i !== apres.club);
  bilans[bilans.length - 1].apresBascule = { effectif: apres.mine.length, academie: apres.academy, ia: { moy: +(iaA.reduce((t, x) => t + x, 0) / iaA.length).toFixed(1), min: Math.min(...iaA), max: Math.max(...iaA) } };
  console.error('  bascule -> eff', apres.mine.length, 'IA', JSON.stringify(bilans[bilans.length - 1].apresBascule.ia));
}
fs.writeFileSync(out, JSON.stringify({ graine, bilans, journal }, null, 1));
console.error('ecrit', out);
