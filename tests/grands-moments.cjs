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
  assert.deepEqual([f.buteur.id, f.buteur.n, f.marqueur.id, f.marqueur.n], [joueurs[7][0], 49, joueurs[7][0], 7]);
  assert.deepEqual([f.jeune.id, f.jeune.age, f.jeune.n, f.jeune.revelation], [joueurs[3][0], 20, 15, true]);
  assert.ok(f.capitaine.nom && f.capitaine.n >= 0); assert.deepEqual(f.bilan, { v: 2, n: 0, d: 0 });
  assert.equal(f.arrivee.id, 'elite', 'le champion monte : dit avec le titre');
  const vrai = jeu.call('snapshot').grandsMoments;
  assert.ok(vrai.actuels[0].competition.nom.length > 5, 'la compétition a son nom : ' + vrai.actuels[0].competition.nom);

  // Finale gagnée après un score nul : le vainqueur désigné compte, pas le score.
  run(`neuf();jouer('${ligue}','final','2027-06-19',20,20,5,{winner:5});S.worldMode.leagues['${ligue}'].champion=5;S.worldMode.leagues['${ligue}'].finalist=S.club;''`);
  [f] = projeter().actuels;
  assert.equal(f.genre, 'finale_perdue'); assert.equal(f.chemin[0].gagne, false);

  // Montée par le barrage, sans le titre : deux moments, la finale perdue puis la montée.
  run(`neuf();jouer('${ligue}','final','2027-06-12',10,20,5);jouer('access','access','2027-06-19',27,20,6);S.worldMode.leagues['${ligue}'].champion=5;S.worldMode.leagues['${ligue}'].finalist=S.club;
    {const w=S.worldMode;w.movement={promoted:[5,S.club],relegated:[6,7],elite:[S.club,5],accession:[6,7]};}''`);
  g = projeter();
  assert.deepEqual(g.actuels.map(x => x.genre), ['finale_perdue', 'montee']);
  const m = g.actuels[1];
  assert.deepEqual([m.depart.id, m.arrivee.id, m.pour, m.contre, m.adversaire.id, m.date], ['accession', 'elite', 27, 20, 6, '2027-06-19']);

  // Coupe d'Europe : même règle que le championnat.
  run(`neuf();jouer('challenge','final','2027-05-22',30,12,8);S.worldMode.europe.challenge.champion=S.club;S.worldMode.europe.challenge.finalist=8;''`);
  [f] = projeter().actuels;
  assert.deepEqual([f.genre, f.competition.id, f.arrivee], ['titre', 'challenge', undefined]);

  // Saisons closes : mémoire du club et archives ; le rang tourne avec les titres.
  const jeune = json('club().players[3]');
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
  assert.deepEqual([g.passes[0].buteur.n, g.passes[0].marqueur.n, g.passes[0].capitaine.nom], [210, 9, 'Paul Ancien']);
  assert.deepEqual([g.passes[0].jeune.id, g.passes[0].jeune.age, g.passes[0].jeune.revelation], [String(jeune.id), 17, false]);

  // Montée connue seulement au passage de saison (division anglaise) : jouée au début de la nouvelle.
  run(`S.season=3;S.memoireClub.moments=[{saison:2,club:S.club,semaine:44,date:'2028-06-20',genre:'montee',info:'prem',adversaire:null,pour:null,contre:null}];''`);
  g = projeter();
  assert.deepEqual(g.actuels.map(x => [x.cle, x.genre, x.depart.id]), [['montee:2', 'montee', 'champ']]);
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
