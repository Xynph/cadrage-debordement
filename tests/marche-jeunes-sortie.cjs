'use strict';
// Marché des libres (décision de Léo, 14/12/2026) : un jeune sorti d'un centre de formation que aucun club n'a jamais recruté
// quitte le marché au bout d'une saison entière ; le manager garde ceux qu'il suit ou avec qui une discussion est en cours.
// Carrière Monde ; aucun réglage ni seuil modifié : on exerce `aiRosterTrimFreeAgents` (appelée à chaque bascule de saison).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

test('Marché : un jeune jamais recruté sort après une saison entière, sauf s\'il est suivi ou en discussion', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const run = src => jeu.bridge.vm.run(src);
    // Saison 3 : on fabrique des libres de chaque sorte à partir d'un joueur libre réel (mêmes champs que le moteur).
    run(`(()=>{
      globalThis.__saison=S.season;S.season=3;
      const base=S.economy.freeAgents.find(p=>p.age>=18)||S.economy.freeAgents[0];
      const faire=(id,origine,depuis,extra={})=>{
        const p=JSON.parse(JSON.stringify(base));
        Object.assign(p,{id,age:22,contractEnd:null,injury:0},extra);
        delete p.joinedSeason;Object.assign(p,extra);
        p.population={version:1,origin:origine,season:Math.min(depuis,S.season),clubId:origine==='academy'?1:null,availableSince:depuis};
        S.economy.freeAgents.push(p);return p;
      };
      globalThis.__cas={
        ancien:faire('t-ancien','academy',2),        // arrivé il y a une saison, jamais recruté : sort
        recent:faire('t-recent','academy',3),        // arrivé à cette bascule : reste
        signe:faire('t-signe','academy',2,{joinedSeason:2}), // recruté puis libéré : reste (pas la règle des jeunes)
        libere:faire('t-libere','released',2),       // ancien joueur de club : reste
        epingle:faire('t-epingle','academy',2),      // dans la liste de suivi : reste
        etoile:faire('t-etoile','academy',2),        // ancienne étoile du Recrutement : reste
        discussion:faire('t-discussion','academy',2),// négociation en cours : reste
        precontrat:faire('t-precontrat','academy',2),// pré-contrat : reste
        rapport:faire('t-rapport','academy',2),      // rapport du recruteur : reste
        observation:faire('t-observation','academy',2), // observation payée en cours : reste
        courrier:faire('t-courrier','academy',2),    // cité par le courrier du club : reste
        sorti2:faire('t-sorti2','academy',2),        // second jeune sans lien : sort
      };
      S.listeSuivi={version:1,entries:[{id:'t-epingle',nom:'x',cat:'jeunes',ep:true,since:[2,10],snap:{club:null,fin:null,bl:0,lib:true,parti:false},mv:null}]};
      S.manager.watch=['t-etoile'];
      // Formes réelles : négociation (clé saison:semaine:type:joueur, vue dans dist/economy.js), rapport (recherche-ciblee.cjs),
      // observation (player-knowledge.cjs), courrier (club-mail.cjs : S.clubMail.mails[].player).
      globalThis.__avant=JSON.stringify([S.economy.talks,S.manager.reports,S.playerKnowledge,S.clubMail]);
      S.economy.talks['3:10:recruit:t-discussion']={id:'t-discussion',kind:'recruit',week:S.economy.week,attempts:1,years:2,salary:900,status:'counter'};
      S.manager.reports=[{id:'report-9',mission:'mission-1',playerId:'t-rapport',name:'x',pos:'Centre',family:2,age:22,note:60,potential:65}].concat(S.manager.reports||[]);
      S.playerKnowledge={...(S.playerKnowledge||{version:1,records:[]}),jobs:[{id:'observation-9',playerId:'t-observation',remaining:1,status:'active',season:3,week:10,club:S.club,completedSeason:null,completedWeek:null,workCycles:1,sourceScoutId:null,sourceScoutLevel:null}]};
      S.clubMail=S.clubMail||{version:1,seq:0,mails:[]};
      S.clubMail.mails=S.clubMail.mails.concat([{id:'mail-t',type:'recrutement',date:'2027-01-10',f:0,vars:{},player:'t-courrier'}]);
      S.calendrierMutations.preContrats=(S.calendrierMutations.preContrats||[]).concat([{id:'pre-t',playerId:'t-precontrat'}]);
      S.market=aiRosterMarketPool([]);
    })()`);
    const marche = () => JSON.parse(run('JSON.stringify(S.market.map(p=>p.id))'));
    const libres = () => JSON.parse(run('JSON.stringify(S.economy.freeAgents.map(p=>p.id))'));
    assert.ok(marche().includes('t-ancien'), 'départ : le jeune est bien sur le marché');
    run('aiRosterTrimFreeAgents()');
    run('S.season=__saison;S.aiRoster.population.history=S.aiRoster.population.history.filter(r=>r.season<=__saison)');
    for (const liste of [marche(), libres()]) {
      for (const reste of ['t-recent', 't-signe', 't-libere', 't-epingle', 't-etoile', 't-discussion', 't-precontrat', 't-rapport', 't-observation', 't-courrier']) assert.ok(liste.includes(reste), reste + ' doit rester');
      for (const part of ['t-ancien', 't-sorti2']) assert.ok(!liste.includes(part), part + ' doit sortir');
    }
    // Aucune référence orpheline : le marché reste cohérent avec les libres, et la carrière (sans nos joueurs d'essai,
    // dont la saison fictive ne passe pas la validation) reste lisible et se projette.
    assert.deepEqual(marche().filter(id => !libres().includes(id)), []);
    run(`S.economy.freeAgents=S.economy.freeAgents.filter(p=>!p.id.startsWith('t-'));S.market=S.market.filter(p=>!p.id.startsWith('t-'));
      S.listeSuivi=undefined;delete S.listeSuivi;S.manager.watch=[];
      [S.economy.talks,S.manager.reports,S.playerKnowledge,S.clubMail]=JSON.parse(__avant);
      for(const k of ['playerKnowledge','clubMail'])if(S[k]===null)delete S[k];
      if(S.manager.reports===null)delete S.manager.reports;
      S.calendrierMutations.preContrats=S.calendrierMutations.preContrats.filter(x=>x.id!=='pre-t')`);
    assert.equal(run('!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
    // Une carrière déjà commencée : le modèle de l'interface se projette sans erreur après le départ.
    assert.ok(jeu.call('snapshot'));
    // Deuxième passage au même jour : rien ne bouge.
    const avant = libres().length;
    run('aiRosterTrimFreeAgents()');
    assert.equal(libres().length, avant, 'deuxième passage : idempotent');
  } finally { jeu.fermer(); }
});

test('Marché : la règle des jeunes ne touche que les jeunes sortis des centres', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const run = src => jeu.bridge.vm.run(src);
    const compte = JSON.parse(run(`JSON.stringify((()=>{
      S.season=2;
      const avant=S.economy.freeAgents.filter(p=>p.population?.origin!=='academy').length;
      aiRosterTrimFreeAgents();
      return {avant,apres:S.economy.freeAgents.filter(p=>p.population?.origin!=='academy').length};
    })())`));
    assert.equal(compte.apres, compte.avant, 'les libres d\'autre provenance ne sont pas visés');
  } finally { jeu.fermer(); }
});

test('Marché : à la vraie bascule, chaque jeune sorti du centre reste une saison entière (centre du manager comme centres des autres clubs)', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const run = src => jeu.bridge.vm.run(src);
    // Vrais joueurs de la carrière créée (attributs complets), vieillis à 21 ans : ils sortent des centres à la bascule.
    run(`{
      const prendre=(liste,n)=>liste.filter(p=>p.age<=21).slice(0,n);
      const [propre]=prendre(S.development.academy,1),[autre,carnet]=prendre(aiRosterAcademy(S.clubs[1]).players,2);
      for(const p of [propre,autre,carnet]){p.age=21;p.dev.retireAge=37}
      globalThis.__ids={propre:propre.id,autre:autre.id,carnet:carnet.id};
    }`);
    const present = id => run(`S.economy.freeAgents.some(p=>p.id===${JSON.stringify(id)})&&S.market.some(p=>p.id===${JSON.stringify(id)})`);
    const ids = JSON.parse(run('JSON.stringify(__ids)'));
    const bascule = () => run('S.phase="ended";advanceSeason();S.season');
    assert.equal(bascule(), 2);
    for (const id of Object.values(ids)) assert.ok(present(id), id + ' : sur le marché à la bascule même de sa sortie');
    // Note personnelle du manager (forme enregistrée par coach_note_save, coach-notes.cjs) : le jeune reste.
    run(`S.coachNotebook={version:1,entries:[{target:__ids.carnet,textCodes:[65],season:S.season,week:0,club:S.club}]}`);
    run('S.phase="league"');
    assert.equal(bascule(), 3);
    assert.ok(!present(ids.propre), 'jeune du centre du manager : sorti après une saison entière');
    assert.ok(!present(ids.autre), 'jeune d\'un autre centre : sorti après une saison entière');
    assert.ok(present(ids.carnet), 'jeune avec une note personnelle : gardé');
    const note = jeu.call('snapshot').clubLife.coachNotebook.entries.find(e => e.target === ids.carnet);
    assert.ok(note && note.available !== false, 'le carnet retrouve le dossier');
  } finally { jeu.fermer(); }
});

test('Marché : le manager change de club à la bascule, les jeunes de son ancien centre restent une saison entière', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    jeu.call('new_career', { mode: 'world-champ', club: 29 });
    const run = src => jeu.bridge.vm.run(src);
    run(`{const [propre]=S.development.academy.filter(p=>p.age<=21);propre.age=21;propre.dev.retireAge=37;globalThis.__id=propre.id;}`);
    const present = () => run('S.economy.freeAgents.some(p=>p.id===__id)&&S.market.some(p=>p.id===__id)');
    // Vraie mutation de poste : candidature, acceptation, puis changement d'année (managerMobilityOnSeasonStart).
    assert.equal(run('managerMobilityEnable()'), true);
    run('S.phase="ended";worldClub(S.club).coachConfidence=100;worldClub(S.club).reputation=100');
    const cible = run('S.clubs.filter(c=>c.id!==S.club).map(c=>managerMobilityDecision(c.id)).find(c=>c.accepted)?.clubId');
    assert.ok(Number.isInteger(cible), 'un club accepte le manager');
    assert.equal(run(`managerMobilityApply(${cible})`), true);
    assert.equal(run(`managerMobilityAccept("job-1-"+${cible})`), true);
    run('advanceSeason()');
    assert.equal(run('S.club'), cible, 'le manager est dans son nouveau club');
    assert.ok(present(), 'jeune de l\'ancien centre : sur le marché à la première semaine');
    run('aiRosterTrimFreeAgents()');
    assert.ok(present(), 'jeune de l\'ancien centre : encore là après le premier tri (une saison entière)');
    run('S.phase="ended";advanceSeason()');
    assert.ok(!present(), 'jeune de l\'ancien centre : sorti à la bascule suivante');
  } finally { jeu.fermer(); }
});
