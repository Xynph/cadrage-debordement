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
        sorti2:faire('t-sorti2','academy',2),        // second jeune sans lien : sort
      };
      S.listeSuivi={version:1,entries:[{id:'t-epingle',nom:'x',cat:'jeunes',ep:true,since:[2,10],snap:{club:null,fin:null,bl:0,lib:true,parti:false},mv:null}]};
      S.manager.watch=['t-etoile'];
      S.economy.talks['t-discussion']={};
      S.calendrierMutations.preContrats=(S.calendrierMutations.preContrats||[]).concat([{id:'pre-t',playerId:'t-precontrat'}]);
      S.market=aiRosterMarketPool([]);
    })()`);
    const marche = () => JSON.parse(run('JSON.stringify(S.market.map(p=>p.id))'));
    const libres = () => JSON.parse(run('JSON.stringify(S.economy.freeAgents.map(p=>p.id))'));
    assert.ok(marche().includes('t-ancien'), 'départ : le jeune est bien sur le marché');
    run('aiRosterTrimFreeAgents()');
    run('S.season=__saison;S.aiRoster.population.history=S.aiRoster.population.history.filter(r=>r.season<=__saison)');
    for (const liste of [marche(), libres()]) {
      for (const reste of ['t-recent', 't-signe', 't-libere', 't-epingle', 't-etoile', 't-discussion', 't-precontrat']) assert.ok(liste.includes(reste), reste + ' doit rester');
      for (const part of ['t-ancien', 't-sorti2']) assert.ok(!liste.includes(part), part + ' doit sortir');
    }
    // Aucune référence orpheline : le marché reste cohérent avec les libres, et la carrière (sans nos joueurs d'essai,
    // dont la saison fictive ne passe pas la validation) reste lisible et se projette.
    assert.deepEqual(marche().filter(id => !libres().includes(id)), []);
    run(`S.economy.freeAgents=S.economy.freeAgents.filter(p=>!p.id.startsWith('t-'));S.market=S.market.filter(p=>!p.id.startsWith('t-'));
      S.listeSuivi=undefined;delete S.listeSuivi;S.manager.watch=[];delete S.economy.talks['t-discussion'];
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
