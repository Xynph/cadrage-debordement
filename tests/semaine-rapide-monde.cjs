'use strict';
// Semaine plus rapide (24/12/2026) : ce qui a été accéléré garde exactement le même résultat.
//  - Contrôle de la carrière (dist/saves.js, world-career.cjs) : chaque état abîmé
//    ci-dessous est refusé avec le même message qu'avant, puis la carrière remise en état passe de nouveau.
//  - Liste « Entre clubs » (interclub-market.cjs) : la mémoire d'une passe de lecture (recrueMemoValeur) ne change aucune ligne.
// Mode Monde uniquement.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

// Joueur d'un autre club venu de la base mondiale, et membre du staff créé par le jeu.
const J = `const j=S.clubs[S.club===30?31:30].players.find(p=>String(p.id).startsWith('world:')&&p.worldProfile&&p.attributesV2);`;
const F = `const f=S.staffCareer.people.flat().find(p=>p.sourceKind==='generated'&&p.generation);`;
// [nom, code qui abîme et rend la fonction de remise en état, message attendu]
const changer = (objet, cle, valeur) => `const o=${objet},v=o[${cle}];o[${cle}]=${valeur};return ()=>{o[${cle}]=v;};`;
const ABIMES = [
  ['profil de référence modifié', J + `const v=j.worldProfile;j.worldProfile={...JSON.parse(JSON.stringify(v)),ajout:1};return ()=>{j.worldProfile=v;};`, /référence initiale mondiale modifiée/],
  ['profil de référence, champs dans un autre ordre', J + `const v=j.worldProfile;j.worldProfile=Object.fromEntries(Object.entries(v).reverse());return ()=>{j.worldProfile=v;};`, /référence initiale mondiale modifiée/],
  ['profil de référence absent', J + `const v=j.worldProfile;j.worldProfile=null;return ()=>{j.worldProfile=v;};`, /référence initiale mondiale modifiée/],
  ['potentiel modifié', J + changer('j', "'potential'", 'v+1'), /profil de joueur mondial incompatible : potential/],
  ['date de naissance modifiée', J + changer('j', "'birthYear'", "'1990'"), /profil de joueur mondial incompatible : birthYear/],
  ['trait caché modifié', J + `const k=Object.keys(j.hiddenTraitsV2)[0];` + changer('j.hiddenTraitsV2', 'k', 'v+1'), /traits initiaux mondiaux modifiés/],
  ['qualité hors bornes', J + changer('j.attributesV2', "'tackling'", '98'), /attributs mondiaux invalides/],
  ['qualité en texte', J + changer('j.attributesV2', "'tackling'", "'60'"), /attributs mondiaux invalides/],
  ['qualité remplacée par une autre', J + `const a=j.attributesV2;j.attributesV2=Object.fromEntries(Object.entries(a).map(([k,v])=>[k==='tackling'?'autre':k,v]));return ()=>{j.attributesV2=a;};`, /attributs mondiaux invalides/],
  ['nom d’un membre du staff', F + changer('f', "'name'", "'Autre Nom'"), /profil ou visage fictif incohérent/],
  ['niveau d’un membre du staff', F + changer('f', "'level'", '1'), /estimation ou coût invalide/],
  ['réglage d’un membre du staff', F + changer('f.generation', "'nameSalt'", 'v+1'), /profil ou visage fictif incohérent/],
  ['origine de club du staff', changer('S.staffCareer.completionOrigins[0]', "'country'", "'fr'"), /origine initiale de club incohérente/],
  ['texte interdit au fond d’une section', changer('S.clubs[3].players[2]', "'name'", "'<b>'"), /texte non autorisé/],
  ['nom de champ interdit', `const o=S.clubs[3].players[2];o['a<b']=1;return ()=>{delete o['a<b'];};`, /données de carrière incohérentes/],
  ['nom de champ réservé', `const o=S.clubs[3].players[2];Object.defineProperty(o,'__proto__',{value:1,enumerable:true,configurable:true,writable:true});return ()=>{delete o['__proto__'];};`, /structure non autorisée/],
  ['nombre invalide', changer('S.clubs[3]', "'cash'", 'NaN'), /données de carrière incohérentes/],
  ['valeur absente dans une liste', `S.news.push(undefined);return ()=>{S.news.pop();};`, /données de carrière incohérentes/],
  ['liste trop longue', `const v=S.news;S.news=Array.from({length:2001},()=>v[0]??'x');return ()=>{S.news=v;};`, /données de carrière incohérentes/],
];

test('contrôle de la carrière accéléré : mêmes refus ; liste « Entre clubs » : même texte avec et sans mémoire', { timeout: 300000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: 7 });
  try {
    const run = src => jeu.bridge.vm.run(src);
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const controle = () => run(`(()=>{try{validateCareer(S);return '';}catch(e){return e.message;}})()`);
    assert.equal(controle(), '', 'carrière saine acceptée');
    const depart = run('JSON.stringify(S)');
    for (const [nom, code, attendu] of ABIMES) {
      run(`globalThis.__remettre=(()=>{${code}})();`);
      const message = controle();
      run('__remettre();');
      assert.match(message, attendu, nom + ' : refus attendu, reçu « ' + message + ' »');
    }
    assert.equal(run('JSON.stringify(S)'), depart, 'carrière remise en état');
    assert.equal(controle(), '', 'carrière saine acceptée après les refus');

    // Liste du marché entre clubs, puis la même sans mémoire de passe (chaque valeur relue à chaque ligne).
    const liste = () => run(`JSON.stringify(nativeSystems.domain('interclubMarket').project())`);
    const avec = liste();
    run('globalThis.__valeur=recrueMemoValeur;globalThis.__trouver=recrueMemoTrouver;globalThis.recrueMemoValeur=(cle,fn)=>fn();globalThis.recrueMemoTrouver=(cle,liste,garde,id)=>liste().find(x=>x.playerId===id&&garde(x))||null;');
    const sans = liste();
    run('globalThis.recrueMemoValeur=__valeur;globalThis.recrueMemoTrouver=__trouver;');
    assert.ok(JSON.parse(avec).candidates.length > 3000, 'liste complète');
    assert.ok(avec === sans, 'la mémoire de passe ne change aucune ligne');
    // Changement réel entre deux lectures : la passe suivante le voit (rien n'est gardé d'une passe à l'autre).
    run('S.clubs[S.club].cash-=5e7;');
    const pauvre = liste();
    run('S.clubs[S.club].cash+=5e7;');
    assert.ok(pauvre !== avec, 'trésorerie changée : liste refaite');
    assert.ok(liste() === avec, 'trésorerie remise : même liste');
    assert.equal(run('JSON.stringify(S)'), depart, 'lectures sans effet sur la carrière');
  } finally { jeu.fermer(); }
});
