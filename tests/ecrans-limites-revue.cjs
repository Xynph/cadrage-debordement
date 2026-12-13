'use strict';
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { after, test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

let jeu;
function monde() {
  if (!jeu) {
    jeu = ouvrir({ hebdomadaire: true, testVm: true });
    creer(jeu, 0);
  }
  return jeu.bridge.vm.run;
}
after(() => jeu?.fermer());

test('Monde : score égal et vainqueur officiel cohérents dans les trois lectures de la fiche', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const fixtures=S.worldMode.fixtures,history=S.history;
    try {
      const f={id:'finale-revue',homeId:1,awayId:S.club,date:'2027-06-26',competitionId:'elite',phase:'final',neutral:true};
      S.worldMode.fixtures=[f];
      S.history=[{fixtureId:f.id,date:f.date,competitionId:f.competitionId,phase:f.phase,pair:[1,S.club],score:[20,20],winner:S.club,neutral:true}];
      const read=id=>nativeSystems.domain('clubSheet').sheet(id);
      const a=read(1), b=read(S.club);
      return {outcomes:[a.results[0].outcome,a.fixtures[0].outcome,a.headToHead.last[0].outcome,b.results[0].outcome],
        scores:[a.results[0].for,a.results[0].against,a.fixtures[0].for,a.fixtures[0].against], bilan:a.headToHead.won};
    } finally { S.worldMode.fixtures=fixtures;S.history=history; }
  })())`));
  assert.deepEqual(resultat, { outcomes:['D','D','V','V'], scores:[20,20,20,20], bilan:1 });
});

test('Monde : les deux manches japonaises archivées comptent une seule fois après la saison', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const own=S.club,history=S.history,season=S.season,yearbook=S.worldMode.yearbook,registre=S.interclubWorld;
    try {
      const [a,b]=['jlo-d1','jlo-d2'].map(id=>S.worldMode.leagues[id].members[0]);
      S.club=a;S.season=2;S.interclubWorld=undefined;
      const legs=[{fixtureId:'jlo:barrage-1',pair:[a,b],score:[28,24]},{fixtureId:'jlo:barrage-2',pair:[b,a],score:[18,18]}];
      S.worldMode.yearbook=[{season:1,japan:{legs}}];
      S.history=[{...legs[0],phase:'promotion',competitionId:'jlo-d1-d2',season:1,date:'2027-05-22'}];
      const read=()=>{const h=nativeSystems.domain('clubSheet').sheet(b).headToHead;return [h.played,h.won,h.drawn,h.lost];};
      const retenu=read();S.history=[];
      return {retenu,archive:read()};
    } finally {S.club=own;S.history=history;S.season=season;S.worldMode.yearbook=yearbook;S.interclubWorld=registre;}
  })())`));
  assert.deepEqual(resultat, { retenu:[2,1,1,0], archive:[2,1,1,0] });
});

test('Monde : l’ouverture du championnat transmet la date et l’heure de la même rencontre', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const id=CDWorldCareer.leagueId(S,S.club);
    const fixtures=S.worldMode.fixtures;
    const f=fixtures.filter(f=>f.competitionId===id).sort((a,b)=>a.date.localeCompare(b.date))[0];
    try {
      S.worldMode.fixtures=[{...f,id:'a-tard',kickoffLocal:'21:00'},{...f,id:'z-tot',kickoffLocal:'19:05'},...fixtures.filter(g=>g.competitionId!==id||g.date>f.date)];
      const league=nativeModel().leagues.find(l=>l.id===id);
      return {date:league.openingDate,heure:league.openingKickoffLocal,dateFixture:f.date};
    } finally {S.worldMode.fixtures=fixtures;}
  })())`));
  assert.equal(resultat.date, resultat.dateFixture);
  assert.equal(resultat.heure, '19:05');
});

test('Monde : le bilan rempli conserve la date, l’heure et le stade du prochain rendez-vous', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const fixtures=S.worldMode.fixtures,history=S.history;
    try {
      const f={id:'finale-a-venir',homeId:1,awayId:S.club,date:'2027-06-26',kickoffLocal:'19:05',competitionId:'elite',phase:'final',neutral:true};
      S.worldMode.fixtures=[f];
      S.history=[{fixtureId:'match-joue',season:S.season,pair:[1,S.club],score:[8,17],phase:'league'}];
      const {headToHead,next}=nativeSystems.domain('clubSheet').sheet(1);
      return {played:headToHead.played,match:[headToHead.upcoming.date,headToHead.upcoming.kickoffLocal,headToHead.upcoming.stadium],prochain:[next.date,next.kickoffLocal,next.venue]};
    } finally {S.worldMode.fixtures=fixtures;S.history=history;}
  })())`));
  assert.deepEqual(resultat, { played:1, match:['2027-06-26','19:05','Terrain désigné'], prochain:['2027-06-26','19:05','Terrain désigné'] });
});

test('Monde : la fiche compte le match dès sa validation, avant la clôture', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const { worldMode, history, live } = S, vue = view;
    try {
      const f = { id:'match-a-valider', homeId:1, awayId:S.club, date:'2027-06-26', competitionId:'elite', phase:'final', neutral:true };
      const suivant = { ...f, id:'match-suivant', date:'2027-06-27', phase:'league' };
      const match = { pair:[1,S.club], score:[20,20], tries:[2,2], winner:S.club, decision:{}, stats:[], finished:true, worldContext:f };
      S.worldMode = { ...worldMode, day:0, fixtures:[f,suivant] };
      S.history = [];
      S.live = match;
      const lire = () => {
        const fiche = nativeSystems.domain('clubSheet').sheet(1);
        const [ligne] = fiche.fixtures;
        const { played, won, drawn, lost, last, upcoming } = fiche.headToHead;
        return { next:fiche.next?.fixtureId, upcoming:upcoming?.fixtureId, joues:fiche.team.matches,
          calendrier:[ligne.played,ligne.for,ligne.against,ligne.outcome],
          resultats:fiche.results.map(r=>[r.fixtureId,r.outcome]), bilan:[played,won,drawn,lost,last[0]?.outcome??null] };
      };
      const avant = lire();
      nativeConfirmMatchResult();
      const valide = lire();
      const historiqueAvantCloture = S.history.length;
      S.history = [{ ...match, fixtureId:f.id, date:f.date, competitionId:f.competitionId, phase:f.phase, season:S.season }];
      return { avant, valide, historiqueAvantCloture, archive:lire() };
    } finally { S.worldMode=worldMode; S.history=history; S.live=live; view=vue; }
  })())`));
  assert.deepEqual(resultat.avant, { next:'match-a-valider', upcoming:'match-a-valider', joues:0,
    calendrier:[false,null,null,null], resultats:[], bilan:[0,0,0,0,null] });
  const attendu = { next:'match-suivant', upcoming:'match-suivant', joues:1,
    calendrier:[true,20,20,'D'], resultats:[['match-a-valider','D']], bilan:[1,1,0,0,'V'] };
  assert.deepEqual(resultat.valide, attendu);
  assert.equal(resultat.historiqueAvantCloture, 0);
  assert.deepEqual(resultat.archive, attendu);
});

function sourceGodot(file) {
  return readFileSync(path.join(__dirname,'../native/godot/ui/immersive08',file),'utf8').replace(/\r\n/g, '\n');
}

test('Câblage des compétitions : à égalité, la rencontre précédente lit le vainqueur officiel', () => {
  const source = sourceGodot('competition_colonne.gd');
  const corps = source.match(/^func _meeting_text\(result: Dictionary\) -> String:\n([\s\S]*?)(?=\n\n)/m)?.[1];
  assert.ok(corps, 'la ligne de la rencontre précédente est présente');
  assert.match(corps, /result\.get\("winner"\)/, 'le libellé consulte le vainqueur officiel');
  assert.match(corps, /_score\(result\)/, 'le score affiché provient du résultat');
});

test('Câblage du courrier : la fiche reconnaît un prêt depuis notre club et un courrier sans acheteur', () => {
  const source = sourceGodot('reception_reponses.gd');
  assert.ok(/dossier\.get\("loanFromClubId"\)/.test(source), 'le dossier expose le club prêteur');
  assert.ok(/acheteur == null or/.test(source), 'l’acheteur est facultatif');
});

test('Monde : le dossier montre le club d’accueil et la provenance du prêt en cours', () => {
  const resultat = JSON.parse(monde()(`JSON.stringify((()=>{
    const origine=club(),accueil=S.clubs[1],p=origine.players[0];
    const avant=origine.players, effectif=accueil.players, parcours=S.v78to81;
    try {
      origine.players=avant.filter(x=>x.id!==p.id);
      accueil.players=[...effectif,p];
      S.v78to81={...parcours,loans:[{id:p.id,from:origine.id,to:accueil.id,season:S.season}]};
      const read=()=>nativeSystems.domain('interclubMarket').project().candidates.find(x=>x.id===p.id);
      const pret=read();
      S.v78to81.loans=[];
      return {accueil:pret.clubId,preteur:pret.loanFromClubId,apres:Object.hasOwn(read(),'loanFromClubId')};
    } finally {origine.players=avant;accueil.players=effectif;S.v78to81=parcours;}
  })())`));
  assert.deepEqual(resultat, { accueil:1, preteur:0, apres:false });
});

test('Câblage des confrontations : la ligne sous le bilan reçoit la prochaine date et le stade', () => {
  const source = sourceGodot('club_sheet_canvas.gd');
  assert.match(source, /func _rivalry_panel\(\)[\s\S]*?if played > 0 and upcoming is Dictionary:\n\s*var stade: Variant = upcoming\.get\("stadium"\)\n\s*pied = _date\(upcoming\.get\("date"\), upcoming\.get\("kickoffLocal"\)\)\n\s*if stade is String and not stade\.is_empty\(\): pied \+= " · " \+ stade\n\s*D\.text\(panel, 332, 264, pied,/);
});

test('Monde : Biarritz–Nice ouvre la Pro D2 à 19 h', () => {
  jeu?.fermer();
  jeu = ouvrir({ testVm: true });
  const model = creer(jeu, 29);
  const ouverture = model.leagues.find(l => l.id === 'accession');
  assert.deepEqual([ouverture.openingDate, ouverture.openingKickoffLocal], ['2026-08-27', '19:00']);
});
