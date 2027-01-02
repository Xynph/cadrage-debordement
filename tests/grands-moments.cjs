'use strict';
// Grands moments du club (native/engine/grands-moments.cjs, 02/01/2027) : titre, montée, qualification pour une finale et finale
// perdue lus dans les faits de la carrière, avec les vrais héros et le chemin ; rien avant qu'ils arrivent, rien d'écrit dans S ;
// titres et montées des saisons closes retrouvés depuis la mémoire du club. Carrière Monde.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const fs = require('node:fs'), path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Grands moments : titre, montée, finale, finale perdue, souvenirs', { timeout: 600000 }, t => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, simulation: true });
  t.after(() => jeu.fermer());
  creer(jeu, 29);
  const run = src => jeu.bridge.vm.run(src, 600000), json = src => JSON.parse(run(`JSON.stringify(${src})`));
  assert.equal(jeu.call('snapshot').grandsMoments, null, 'rien au premier jour');
  run(`globalThis.DEPART=JSON.stringify(S);globalThis.neuf=()=>{S=JSON.parse(DEPART);
    S.matchNotes={version:2,saison:S.season,joueurs:{},detail:{},passees:{},confiance:{},semaine:null,recompenses:[],dernier:null,reg:{},regJ:{},equipes:{},saisons:[]};
    club().players.slice(0,8).forEach((p,i)=>{p.age=i===3?20:27;S.matchNotes.joueurs[p.id]={s:[12+i,70*(12+i),900,i,0,0,1,0,0,0,i*7]};
      S.matchNotes.detail[p.id]=[[4,5,'x',80,70,i,0,0,0,...Array(8).fill(0),i*7,0,19,16]];});};
    globalThis.jouer=(L,phase,jour,a,b,eux,opts={})=>{const id=L+':essai:'+phase;
      S.worldMode.fixtures.push({id,competitionId:L,phase,round:0,homeId:eux,awayId:S.club,week:40,date:jour,neutral:phase==='final'});
      if(a!==null)S.history.push({season:S.season,competitionId:L,phase,pair:[eux,S.club],score:[b,a],winner:opts.winner??(a>b?S.club:eux),date:jour,week:40,fixtureId:id,tries:[2,2]});};''`);
  const ligue = json('CDWorldCareer.leagueId(S)'), nous = json('S.club');
  assert.equal(ligue, 'accession');
  const projeter = () => {
    const avant = run('JSON.stringify(S)'), g = json('nativeGrandsMoments.project(S,id=>id)');
    assert.equal(run('JSON.stringify(S)'), avant, 'lecture seule');
    return g;
  };

  // Qualification : la finale est au calendrier, pas encore jouée.
  run(`neuf();jouer('${ligue}','semi','2027-06-12',24,17,3);''`);
  assert.equal(projeter(), null, 'une demi-finale gagnée ne suffit pas : l’affiche n’est pas encore connue');
  run(`jouer('${ligue}','final','2027-06-19',null,null,5);''`);
  let [f] = projeter().actuels;
  assert.equal(f.genre, 'finale'); assert.equal(f.adversaire.id, 5); assert.equal(f.rencontre.date, '2027-06-19'); assert.equal(f.date, '2027-06-12');
  assert.deepEqual(f.chemin.map(x => [x.phase, x.pour, x.contre, x.gagne]), [['semi', 24, 17, true]]);

  // Titre : la finale gagnée, les héros, la montée acquise avec lui.
  run(`neuf();jouer('${ligue}','semi','2027-06-12',24,17,3);jouer('${ligue}','final','2027-06-19',19,16,5);S.worldMode.leagues['${ligue}'].champion=S.club;S.worldMode.leagues['${ligue}'].finalist=5;''`);
  let g = projeter();
  assert.equal(g.actuels.length, 1, 'un seul moment : la qualification s’efface');
  [f] = g.actuels;
  const joueurs = json('club().players.slice(0,8).map(p=>[String(p.id),p.name])');
  assert.equal(f.genre, 'titre'); assert.deepEqual([f.pour, f.contre, f.adversaire.id, f.tour], [19, 16, 5, 0]);
  assert.deepEqual([f.realisateur.id, f.realisateur.n, f.marqueur.id, f.marqueur.n], [joueurs[7][0], 49, joueurs[7][0], 7]);
  assert.deepEqual([f.jeune.id, f.jeune.age, f.jeune.n], [joueurs[3][0], 20, 15]);
  assert.ok(f.capitaine.nom && f.capitaine.n >= 0); assert.deepEqual(f.bilan, { v: 2, n: 0, d: 0 });
  assert.equal(f.arrivee.id, 'elite', 'le champion monte : dit avec le titre');
  const vrai = jeu.call('snapshot').grandsMoments;
  assert.ok(vrai.actuels[0].competition.nom.length > 5, 'la compétition a son nom : ' + vrai.actuels[0].competition.nom);

  // Finale gagnée après un score nul : le vainqueur désigné compte, pas le score.
  run(`neuf();jouer('${ligue}','final','2027-06-19',20,20,5,{winner:5});S.worldMode.leagues['${ligue}'].champion=5;S.worldMode.leagues['${ligue}'].finalist=S.club;''`);
  [f] = projeter().actuels;
  assert.equal(f.genre, 'finale_perdue'); assert.equal(f.chemin[0].gagne, false);

  assert.ok(f.barrage && f.barrage.adversaire === null, 'finaliste d’Accession : la montée se joue encore, adversaire pas encore connu');
  run(`S.worldMode.fixtures.push({id:'access:essai',competitionId:'access',phase:'access',round:0,homeId:S.club,awayId:6,week:41,date:'2027-06-26'});''`);
  assert.deepEqual(projeter().actuels[0].barrage, { date: '2027-06-26', adversaire: { id: 6, nom: json('S.clubs[6].name') } });

  // Montée par le barrage, sans le titre : deux moments, la finale perdue puis la montée, sans attendre les autres divisions.
  run(`neuf();jouer('${ligue}','final','2027-06-12',10,20,5);jouer('access','access','2027-06-19',27,20,6);S.worldMode.leagues['${ligue}'].champion=5;S.worldMode.leagues['${ligue}'].finalist=S.club;''`);
  g = projeter();
  assert.deepEqual(g.actuels.map(x => x.genre), ['finale_perdue', 'montee']);
  assert.equal(g.actuels[0].barrage, undefined);
  const m = g.actuels[1];
  assert.deepEqual([m.depart.id, m.arrivee.id, m.pour, m.contre, m.adversaire.id, m.date], ['accession', 'elite', 27, 20, 6, '2027-06-19']);
  run(`neuf();jouer('access','access','2027-06-19',17,20,6);''`);
  assert.equal(projeter(), null, 'barrage perdu : pas de montée');

  // Le soir du match : résultat validé, journée pas encore close. La fiche est déjà là, avec la même clé que le lundi ; rien avant la validation.
  for (const [nous_, eux, genre] of [[24, 17, 'titre'], [17, 24, 'finale_perdue']]) {
    run(`neuf();jouer('${ligue}','final','2027-06-19',null,null,5);S.worldMode.day=5;
      S.live={finished:true,pair:[5,S.club],score:[${eux},${nous_}],tries:[2,2],stats:[{},{}],winner:${nous_}>${eux}?S.club:5,worldContext:{...S.worldMode.fixtures.at(-1)}};''`);
    assert.equal(projeter(), null, 'résultat pas encore validé');
    run(`S.worldMode.resultConfirmed=true;''`);
    const [soir] = projeter().actuels;
    assert.deepEqual([soir.genre, soir.pour, soir.contre, soir.date, soir.bilan.v + soir.bilan.d], [genre, nous_, eux, '2027-06-19', 1]);
    run(`{const l=S.live;S.history.push({season:S.season,competitionId:'${ligue}',phase:'final',pair:l.pair,score:l.score,winner:l.winner,date:'2027-06-19',week:40,fixtureId:l.worldContext.id,tries:[2,2]});
      S.live=null;delete S.worldMode.resultConfirmed;S.worldMode.leagues['${ligue}'].champion=l.winner;S.worldMode.leagues['${ligue}'].finalist=l.winner===5?S.club:5;}''`);
    assert.equal(projeter().actuels[0].cle, soir.cle, 'même moment une fois la semaine close');
  }

  // Doublé : la coupe de mai d'abord, le championnat de juin ensuite, jamais le même rang. Deux finales à venir : pareil.
  run(`neuf();jouer('challenge','final','2027-05-22',30,12,8);S.worldMode.europe.challenge.champion=S.club;jouer('${ligue}','final','2027-06-19',19,16,5);S.worldMode.leagues['${ligue}'].champion=S.club;''`);
  assert.deepEqual(projeter().actuels.map(x => [x.competition.id, x.tour]), [['challenge', 0], [ligue, 1]]);
  run(`neuf();jouer('challenge','final','2027-05-22',30,12,8);S.worldMode.europe.challenge.champion=S.club;jouer('${ligue}','semi','2027-06-12',24,17,3);jouer('${ligue}','final','2027-06-19',null,null,5);''`);
  assert.deepEqual(projeter().actuels.map(x => [x.genre, x.tour]), [['titre', 0], ['finale', 1]]);

  // Japon : barrage en deux manches, le total compte, même avec un retour perdu.
  run(`neuf();{const J=CDWorldJapan,table=(id,n,m)=>S.worldMode.leagues[id].members.slice(0,n).map((c,i)=>({id:c,rank:i+1,played:m,sportingTie:false}));
    const p=J.promotion({d1:table('jlo-d1',12,18),d2:table('jlo-d2',8,14),year:2026,anchor:'2026-08-31'}),pair=p.pairs[0];S.club=pair.lowerId;
    S.worldMode.japan={pairs:p.pairs,legs:[],outcomes:[],movement:null};
    [[40,10,[5,1],[3,1]],[17,24,[2,3],[2,3]]].forEach(([a,b,t,c],i)=>{const f=p.fixtures.find(f=>f.id===pair.id+':m0'+(i+1)),h=f.homeId===S.club,o=x=>h?x:x.slice().reverse();
      S.history.push({season:S.season,competitionId:'jlo-d1-d2',phase:'promotion',pair:[f.homeId,f.awayId],score:o([a,b]),tries:o(t),stats:o(c).map(n=>({conversions:n})),date:'2027-05-'+(20+i*7),fixtureId:f.id});});}''`);
  const [j] = projeter().actuels;
  assert.deepEqual([j.genre, j.pour, j.contre, j.manches], ['montee', 57, 34, [{ pour: 40, contre: 10 }, { pour: 17, contre: 24 }]]);

  // Coupe d'Europe : même règle que le championnat.
  run(`neuf();jouer('challenge','final','2027-05-22',30,12,8);S.worldMode.europe.challenge.champion=S.club;S.worldMode.europe.challenge.finalist=8;''`);
  [f] = projeter().actuels;
  assert.deepEqual([f.genre, f.competition.id, f.arrivee], ['titre', 'challenge', undefined]);

  // Saisons closes : mémoire du club et archives ; le rang tourne avec les titres.
  run(`neuf();S.season=4;S.matchNotes.saison=4;S.memoireClub={version:1,saisons:[1,2].map(n=>({saison:n,club:S.club,bilan:[20,1,6],pour:700,contre:400,largeVictoire:null,affluence:null,capitaine:{id:'c',nom:'Paul Ancien'},
      joueurs:[['b','Jean Buteur',25,1,210],[String(club().players[3].id),club().players[3].name,18,9,45]]})),
    moments:[{saison:1,club:S.club,semaine:44,date:'2027-06-19',genre:'montee',info:'accession',adversaire:5,pour:19,contre:16,champion:true},
      {saison:2,club:S.club,semaine:44,date:'2028-06-20',genre:'titre',info:'accession',adversaire:9,pour:40,contre:12}]};
    S.worldMode.yearbook=[{season:1,champions:{nationale:S.club},finalists:{},europe:{},detail:{tables:{},ko:[['nationale','semi',S.club,3,24,17,S.club],['nationale','final',5,S.club,16,19,S.club]]}},{season:2,champions:{accession:S.club},finalists:{elite:3},europe:{},detail:{tables:{},ko:[]}}];''`);
  g = projeter();
  assert.deepEqual(g.actuels, []);
  assert.deepEqual(g.passes.map(x => [x.genre, x.cle, x.tour]), [['titre', 'titre:1:nationale', 0], ['titre', 'titre:2:accession', 1]], 'titre et montée de la même saison : un seul moment');
  assert.deepEqual([g.passes[0].depart.id, g.passes[0].arrivee.id], ['nationale', 'accession']);
  assert.deepEqual(g.passes[0].chemin.map(x => [x.phase, x.pour, x.contre]), [['semi', 24, 17], ['final', 19, 16]]);
  assert.deepEqual([g.passes[0].realisateur.n, g.passes[0].marqueur.n, g.passes[0].capitaine.nom, g.passes[0].jeune], [210, 9, 'Paul Ancien', null]);
  // Une finale perdue se retrouve dans les archives.
  run(`S.worldMode.yearbook[1].champions={accession:5};S.worldMode.yearbook[1].finalists={accession:S.club};S.worldMode.yearbook[1].detail.ko=[['accession','final',5,S.club,21,18,5]];S.memoireClub.moments.pop();''`);
  const perdue = projeter().passes.find(x => x.genre === 'finale_perdue');
  assert.deepEqual([perdue.saison, perdue.pour, perdue.contre, perdue.tour, perdue.bilan.v], [2, 18, 21, 0, 20]);

  // Repris en cours de saison : le titre gagné avant notre arrivée n'est pas à nous, celui que nos joueurs ont joué si.
  run(`neuf();S.managerMobility={...(S.managerMobility||{}),history:[{fromClub:1,toClub:S.club,departureSeason:S.season,arrivalSeason:S.season}]};
    jouer('challenge','final','2027-05-22',30,12,8);S.worldMode.europe.challenge.champion=S.club;jouer('${ligue}','final','2027-06-19',19,16,5);S.worldMode.leagues['${ligue}'].champion=S.club;''`);
  assert.deepEqual(projeter().actuels.map(x => x.competition.id), [ligue]);

  // Sélectionneur sans club, match en cours : rien.
  run(`S.live={};''`); assert.equal(json('nativeGrandsMoments.project(S,id=>id)'), null);
  assert.ok(nous >= 0);
});

test('Textes des grands moments : au moins deux par liste, jamais deux fois le même, tutoiement', () => {
  const T = JSON.parse(fs.readFileSync(path.join(__dirname, '../native/godot/ui/contextual/grands-moments.json'), 'utf8'));
  for (const g of ['titre', 'montee', 'finale', 'finale_perdue']) for (const [cle, liste] of Object.entries(T[g])) {
    assert.ok(liste.length >= 2, g + '.' + cle);
    assert.equal(new Set(liste).size, liste.length, g + '.' + cle);
    for (const x of liste) { assert.doesNotMatch(x, /'|\.\.\.|\b(votre|vous|vos)\b|fictif/i, x); assert.ok(x.length <= 80, x); }
  }
});
