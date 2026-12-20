'use strict';
// États de partie pour « une défaite laisse une histoire » : carrière Monde (veille du premier match) où le moteur a écrit,
// comme en jeu, les récits de défaites marquantes. Même montage que defaite-recit.cjs : le match est posé dans S.history et les
// fiches de match, puis le courrier du jour est écrit par le moteur (réception des jours passés, observe le soir du match).
//  vide : aucune défaite ; normal : une défaite lourde ce soir ; plein : cinq défaites marquantes (derby, d'un rien, lourde,
//  blessé, série) étalées sur trois mois, la dernière ce soir.
const M = require('./carriere-monde.cjs');
const JOUR = 86400000;
const plus = (iso, n) => new Date(Date.parse(iso + 'T00:00:00Z') + n * JOUR).toISOString().slice(0, 10);

function preparer(dossier, etat, club = 13) {
  const jeu = M.ouvrir({ dataDir: dossier, deferredCommits: true, testVm: true, journal: true, savePolicy: 'semaine', mandatoryPress: false, internationalCareer: false });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'veille' }));
    const vm = c => jeu.bridge.vm.run(c, 600000);
    const json = c => JSON.parse(vm('JSON.stringify(' + c + ')'));
    jeu.brut('set_delegation', { key: 'feuille', mode: 'manuel' });
    const c = json(`(()=>{const lid=CDWorldCareer.leagueId(S);const adv=(S.worldMode.leagues[lid].members||[]).map(Number).filter(x=>x!==S.club);
      if(!S.lineup.slice(0,15).every(Boolean))autoLineup();return {j0:CDWorldCareer.calendarToday(S),adv,xv:S.lineup.slice(0,15)};})()`);
    const notesAvant = vm('JSON.stringify(S.matchNotes===undefined?null:S.matchNotes)');
    let n = 0;
    const jouer = (date, adv, us, them) => {
      const id = 'etat-' + (++n), st = { possession: 50, territory: 50, scrums: 8, scrumsWon: 6, lineouts: 10, lineoutsWon: 8, lineoutThrows: 10, penalties: 8, yellows: 0, conversions: 0, conversionAttempts: 0, goals: 0, goalAttempts: 0 };
      vm(`(()=>{const xv=${JSON.stringify(c.xv)},adv=${adv};
        S.history.push({pair:[S.club,adv],score:[${us},${them}],tries:[0,0],stats:[${JSON.stringify(st)},${JSON.stringify(st)}],fixtureId:'${id}',competitionId:'elite',leagueId:'elite',season:S.season,round:${n},week:${n},date:'${date}',phase:'league'});
        S.matchNotes=S.matchNotes||{version:2,saison:S.season,joueurs:{},detail:{},passees:{},confiance:{},semaine:null,recompenses:[],dernier:null,reg:{},regJ:{},equipes:{},saisons:[]};const d=S.matchNotes.detail;
        xv.forEach(pid=>{(d[pid]=d[pid]||[]).push([${n},adv,'elite',80,60,0,8,20,0,5,5,0,1,0,0,0,0,0,0,${us},${them}]);});})()`);
    };
    const club_ = () => `nativeSystems.domain('clubMail')`;
    const recevoir = d => vm(`${club_()}.recevoir(S,'${d}')`);
    const soir = () => vm(`${club_()}.observe('advance_day')`);
    vm('globalThis.isDerby=()=>false');
    if (etat === 'plein') {
      recevoir(plus(c.j0, -100));
      vm(`globalThis.isDerby=(s,a,b)=>b===${JSON.stringify(c.adv[0])}`); jouer(plus(c.j0, -80), c.adv[0], 12, 22); recevoir(plus(c.j0, -79));
      jouer(plus(c.j0, -70), c.adv[4], 30, 12);
      vm(`S.clubs[S.club].players.forEach(p=>{p.age=28;});S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[10])}).age=20`);
      jouer(plus(c.j0, -60), c.adv[1], 23, 25); recevoir(plus(c.j0, -59));
      jouer(plus(c.j0, -52), c.adv[4], 30, 10);
      jouer(plus(c.j0, -45), c.adv[2], 6, 41); recevoir(plus(c.j0, -44));
      jouer(plus(c.j0, -30), c.adv[3], 12, 22);
      vm(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[3])}).injury=3`); recevoir(plus(c.j0, -29));
      vm(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(c.xv[3])}).injury=0`);
      jouer(plus(c.j0, -15), c.adv[4], 28, 10);
      jouer(plus(c.j0, -8), c.adv[5], 10, 20);
      recevoir(plus(c.j0, -7));
      jouer(c.j0, c.adv[6], 13, 24);
      soir();
    } else if (etat === 'normal') {
      recevoir(plus(c.j0, -1));
      jouer(c.j0, c.adv[2], 6, 41);
      soir();
    }
    vm("delete globalThis.isDerby");
    if (process.env.CD_RECIT_DEBUG) console.log("GENRES", vm("JSON.stringify((S.memoireClub?.souvenirs||[]).map(x=>x.genre+\":\"+x.date))"));
    // Les matchs posés ici n'existent pas au calendrier du Monde : seuls leurs récits (courriers, souvenirs) sont gardés.
    vm(`S.history=S.history.filter(h=>!String(h.fixtureId).startsWith('etat-'));const nb=${notesAvant};if(nb===null)delete S.matchNotes;else S.matchNotes=nb;`);
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save', {});
    return c;
  } finally { jeu.fermer(); }
}
module.exports = { preparer };
