'use strict';
// Vrais défis du conseil, un par genre, produits par le moteur (defis-conseil.cjs) sur une carrière Monde (club 29) dont
// on pose la situation (résultats officiels, blessés, trésorerie, jeunes, derby) : aucun défi fabriqué à la main.
// Sert aux tests du moteur (tuiles, lettres, variété) et à l'écran Godot (tests/godot-defis-conseil.cjs).
const M = require('./carriere-monde.cjs');
const vm = (jeu, code) => jeu.bridge.vm.run(code);
const json = (jeu, code) => JSON.parse(vm(jeu, 'JSON.stringify(' + code + ')'));
const observe = jeu => vm(jeu, "nativeSystems.domain('defisConseil').observe()");
const vue = jeu => json(jeu, "nativeSystems.domain('defisConseil').project()");
const etat = jeu => json(jeu, 'S.defisConseil ?? null');
const rencontres = jeu => json(jeu, `S.worldMode.fixtures.filter(f=>f.homeId===S.club||f.awayId===S.club).sort((a,b)=>a.week-b.week||(a.date<b.date?-1:1))
  .map(f=>({id:f.id,week:f.week,phase:f.phase,competitionId:f.competitionId,homeId:f.homeId,awayId:f.awayId,date:f.date}))`);
function jouer(jeu, f, gagne) {
  vm(jeu, `(()=>{const f=${JSON.stringify(f)},nous=f.homeId===S.club?0:1,score=[0,0],essais=[0,0];score[nous]=${gagne ? 30 : 10};score[1-nous]=${gagne ? 10 : 30};
    essais[nous]=${gagne ? 4 : 1};essais[1-nous]=${gagne ? 1 : 4};
    S.history.push({pair:[f.homeId,f.awayId],score,tries:essais,fixtureId:f.id,competitionId:f.competitionId,leagueId:f.competitionId,season:S.season,week:f.week,date:f.date,phase:f.phase});})()`);
}
const semaine = (jeu, w) => vm(jeu, 'S.worldMode.week=' + w);
const derbys = (jeu, ids) => vm(jeu, `isDerby=(s,a,b)=>${JSON.stringify(ids)}.includes(b)`);
const blesser = (jeu, n) => vm(jeu, `S.clubs[S.club].players.forEach((p,i)=>{p.injury=i<${n}?3:0;})`);
const masse = jeu => vm(jeu, 'S.clubs[S.club].players.reduce((n,p)=>n+(Number(p.salary)||0),0)');
const tresor = (jeu, c) => vm(jeu, `S.clubs[S.club].cash=${c}`);
const confiance = (jeu, t) => vm(jeu, `(()=>{if(!S.nativeBoardCalendar||S.nativeBoardCalendar.season!==S.season)S.nativeBoardCalendar=CDBoardCalendar.create('club-'+S.club,S.season);S.nativeBoardCalendar.trust=${t};return S.nativeBoardCalendar.trust;})()`);

function carriere() {
  const jeu = M.ouvrir({ testVm: true, rapide: true });
  M.creer(jeu, 29);
  return jeu;
}
// Saison à mi-parcours après les issues données ; boîte du club ouverte ; rien d'autre qui puisse déclencher un défi.
function terrain(jeu, issues = [true, true, true]) {
  const fx = rencontres(jeu), ligue = fx.filter(f => f.phase === 'league');
  ligue.slice(0, issues.length).forEach((f, i) => jouer(jeu, f, issues[i]));
  const w = ligue[issues.length - 1].week + 1;
  semaine(jeu, w);
  vm(jeu, "S.clubMail?.last||nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S))");
  derbys(jeu, []);
  blesser(jeu, 0);
  vm(jeu, 'S.clubs[S.club].players.forEach(p=>{if(p.age<=21)p.age=24;})');
  confiance(jeu, 60);
  return { fx, ligue, w };
}
const GENRES = ['redressement', 'derby', 'infirmerie', 'tresorerie', 'jeunes', 'classement'];
const PREPARE = {
  redressement: jeu => terrain(jeu, [true, false, false]),
  derby: jeu => { const t = terrain(jeu); const f = t.fx.filter(x => x.week >= t.w && x.phase === 'league')[1]; derbys(jeu, [f.homeId === vm(jeu, 'S.club') ? f.awayId : f.homeId]); return t; },
  infirmerie: jeu => { const t = terrain(jeu); blesser(jeu, 6); return t; },
  tresorerie: jeu => { const t = terrain(jeu); tresor(jeu, Math.round(2 * masse(jeu))); return t; },
  jeunes: jeu => { const t = terrain(jeu); vm(jeu, `(()=>{const ps=S.clubs[S.club].players.filter(p=>!(p.injury>0));ps.slice(0,3).forEach(p=>{p.age=20;});S.matchNotes&&(S.matchNotes.detail={});})()`); return t; },
  classement: jeu => terrain(jeu),
};
// Un défi réel du genre demandé : { defi (état), vue (entrée du projet), jeu }. L'appelant ferme le jeu.
function defiDuGenre(genre) {
  const jeu = carriere();
  const t = PREPARE[genre](jeu);
  observe(jeu);
  const actif = etat(jeu).actifs;
  const proj = vue(jeu).actif;
  return { jeu, genre, obtenu: actif.map(d => d.genre), defi: actif[0] || null, vue: proj[0] || null, ...t };
}
module.exports = { GENRES, defiDuGenre, carriere, terrain, observe, vue, etat, vm, json, jouer, semaine, rencontres, derbys, blesser, tresor, masse, confiance };
