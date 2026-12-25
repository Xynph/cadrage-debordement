'use strict';
// Sonde du programme de pré-saison (programme-presaison.cjs, 25/12/2026) : une saison Monde par graine, avec ou sans lui.
// Condition, charge et blessés à la 1re journée (club du manager, clubs gérés de son championnat, monde), blessés de l'été,
// cinq premiers résultats, progression annuelle des joueurs présents toute la saison.
// Usage : node scripts/sonde-presaison.cjs --graine 7 [--sans] [--club 6] [--court] [--sortie f.json] (--court : arrêt après 5 matchs)
const fs = require('node:fs');
const { ouvrir, jouerLeMatch } = require('../tests/helpers/carriere-monde.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i < 0 ? d : args[i + 1]; };
const graine = Number(opt('--graine', 7)), sans = args.includes('--sans'), club = Number(opt('--club', 6)), court = args.includes('--court');
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine, choixFormation: true, preSaison: !sans });
const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + src + ')'));
const releve = () => lire(`(()=>{const ligue=S.worldMode.leagues[Object.keys(S.worldMode.leagues).find(k=>S.worldMode.leagues[k].members.includes(S.club))].members;
 const moy=(L,f)=>L.length?+(L.reduce((n,x)=>n+f(x),0)/L.length).toFixed(2):null;
 const bloc=ids=>{const cs=ids.map(i=>S.clubs[i]),top=cs.flatMap(c=>[...c.players].filter(p=>!p.injury).sort((a,b)=>b.rating-a.rating).slice(0,23));
  return {condition:moy(top,p=>p.condition),charge:moy(top,p=>p.physicalLoad?.fatigue||0),blesses:moy(cs,c=>c.players.filter(p=>p.injury>0).length)}};
 return {moi:bloc([S.club]),ligue:bloc(ligue.filter(i=>i!==S.club)),monde:bloc(S.clubs.map(c=>c.id).filter(i=>i!==S.club))}})()`);
const niveaux = () => lire('Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,[c.id,p.rating+(p.dev?.xp||0),p.age,Object.values(p.skills||{}).reduce((n,x)=>n+x,0)/Math.max(1,Object.keys(p.skills||{}).length)]])))');
const t0 = Date.now();
try {
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs' }));
  const depart = niveaux(), out = { graine, sans, club };
  for (let g = 0, n = 0; g < 200 && lire('S.phase') !== 'ended'; g++) {
    model = jeu.regler(model);
    if (lire('S.phase') === 'ended') break;
    if (model.next) {
      if (!out.journee1) out.journee1 = { semaine: lire('S.round'), ...releve(), reprise: lire('S.reprise.report?.effects??null') };
      model = jouerLeMatch(jeu, model);
      if (++n === 5) {
        out.resultats = lire('S.history.filter(r=>r.pair.includes(S.club)).map(r=>{const i=r.pair.indexOf(S.club);return r.score[i]+"-"+r.score[1-i]})');
        out.apres5 = releve();
        if (court) break;
      }
    } else model = jeu.regler(jeu.call('finish_round'));
  }
  const fin = niveaux(), gains = { moi: [], ligue: [], monde: [] }, comp = { moi: [], monde: [] }, moitie = { jeunes: [], murs: [], anciens: [] };
  const ligue = new Set(lire('S.worldMode.leagues[Object.keys(S.worldMode.leagues).find(k=>S.worldMode.leagues[k].members.includes(S.club))].members'));
  for (const [id, [c, v, age, q]] of Object.entries(depart)) {
    const f = fin[id]; if (!f || f[0] !== c) continue;
    const d = f[1] - v;
    gains[c === club ? 'moi' : 'monde'].push(d); if (ligue.has(c) && c !== club) gains.ligue.push(d);
    comp[c === club ? 'moi' : 'monde'].push(f[3] - q);
    if (c !== club) moitie[age <= 23 ? 'jeunes' : age <= 29 ? 'murs' : 'anciens'].push(d);
  }
  const m = L => L.length ? +(L.reduce((a, b) => a + b, 0) / L.length).toFixed(3) : null, moyennes = o => Object.fromEntries(Object.entries(o).map(([k, L]) => [k, m(L)]));
  out.progression = moyennes(gains); out.competences = moyennes(comp); out.parAge = moyennes(moitie);
  out.secondes = Math.round((Date.now() - t0) / 1000);
  console.log(JSON.stringify(out));
  if (opt('--sortie')) fs.writeFileSync(opt('--sortie'), JSON.stringify(out, null, 1));
} finally { jeu.fermer(); }
