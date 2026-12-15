'use strict';
// Lettre de départ du suivi (version B de Léo, 14/12/2026) : quand un joueur suivi quitte le circuit (ici : retraite à la vraie
// bascule de saison, commande `next_season`), le responsable du recrutement écrit UNE lettre avec une carte par joueur
// parti ; le joueur sort proprement des trois sources de la liste de suivi ; la lettre n'arrête pas « Continuer » ;
// les anciennes sauvegardes se rechargent sans lettre rétroactive. Carrière Monde.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const continuer = require('../native/engine/continuer.cjs');

const OPTIONS = { testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false };

// Carrière Monde en fin de saison (calendrier synthétique), cinq joueurs d'autres clubs suivis par les trois voies :
// épinglés (partants et restant) et ancienne étoile du Recrutement. `partants` prennent leur retraite à la bascule.
function preparer(partants) {
  const jeu = ouvrir(OPTIONS);
  const run = src => jeu.bridge.vm.run(src);
  const lire = src => JSON.parse(run(`JSON.stringify(${src})`));
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, start: 'premiers-clubs' }));
  const ids = lire('S.clubs.slice(1,9).map(c=>c.players.filter(p=>p.age>=24&&p.age<=29).slice(0,2).map(p=>p.id)).flat()');
  const [a, b, c, reste, etoile] = ids;
  for (const id of ids.slice(0, 3)) jeu.call('suivi_epingler', { playerId: id, categorie: 'cibles' });
  jeu.call('suivi_epingler', { playerId: reste, categorie: 'jeunes' });
  jeu.call('interclub_follow', { playerId: etoile, follow: true });
  // Les partants : fin de carrière annoncée pour cette bascule (le moteur les retire de leur club).
  for (const id of [a, b, c].slice(0, partants)) run(`(()=>{for(const c of S.clubs){const p=c.players.find(x=>x.id==='${id}');if(p)p.dev.retireAge=p.age;}})()`);
  // Un relevé de plus, comme après n'importe quelle commande : la fiche de chacun est notée.
  run("nativeSystems.domain('listeSuivi').observe()");
  terminerCalendrier(jeu.bridge.vm);
  return { jeu, run, lire, ids, a, b, c, reste, etoile };
}
const lettres = (model) => model.clubLife.clubMail.mails.filter(m => m.type === 'depart_suivi');

test('Départ du suivi : plusieurs joueurs suivis partent à la bascule, une seule lettre avec une carte chacun', () => {
  const { jeu, run, lire, a, b, c, reste, etoile } = preparer(3);
  try {
    const avantAge = Object.fromEntries([a, b, c].map(id => [id, lire(`S.listeSuivi.entries.find(e=>e.id==='${id}').fiche`)]));
    for (const id of [a, b, c]) assert.ok(avantAge[id] && avantAge[id].pos && avantAge[id].age > 0 && avantAge[id].look, 'fiche relevée avant le départ');
    const model = jeu.call('next_season', { confirmed: true });
    for (const id of [a, b, c]) assert.equal(run(`S.clubs.some(c=>c.players.some(p=>p.id==='${id}'))||S.economy.freeAgents.some(p=>p.id==='${id}')||S.market.some(p=>p.id==='${id}')`), false, 'le joueur a bien quitté le circuit');
    const l = lettres(model);
    assert.equal(l.length, 1, 'une seule lettre pour tous');
    assert.deepEqual(l[0].cartes.map(x => x.id).sort(), [a, b, c].sort());
    assert.equal(l[0].expediteur, 'Le responsable du recrutement');
    assert.equal(l[0].nature, 'routine', 'n\'arrête pas Continuer');
    assert.equal(l[0].arret, false);
    assert.deepEqual(l[0].reponses, []);
    for (const carte of l[0].cartes) {
      const f = avantAge[carte.id];
      assert.equal(carte.pos, f.pos);
      assert.equal(carte.age, f.age + 1, 'l\'âge suit la saison qui change');
      assert.ok(carte.name.length > 0 && Number.isInteger(carte.look.portraitIndex), 'nom et portrait');
      assert.ok(!('niv' in carte) && !('rating' in carte) && !('salary' in carte), 'aucun chiffre caché');
    }
    assert.match(l[0].sujet, /^3 joueurs suivis ont quitté|Du changement dans ton suivi/);
    assert.equal(l[0].corps.split('\n').length, 2, 'deux lignes');
    assert.ok(!/fictif/i.test(l[0].sujet + l[0].corps));
    // Sortie propre des trois sources, sans fantôme ; les autres restent.
    assert.deepEqual(model.clubLife.listeSuivi.ids.sort(), [reste, etoile].sort());
    assert.deepEqual(model.clubLife.listeSuivi.rows.map(r => r.available), [true, true]);
    assert.deepEqual(lire('S.listeSuivi.entries.map(e=>e.id)').sort(), [reste, etoile].sort(), 'l\'étoile du Recrutement est adoptée, les partants n\'y sont plus');
    for (const id of [a, b, c]) assert.ok(!lire('JSON.stringify([S.manager.watch||[],S.interclubSuivis||[]])').includes(id));
    // Les rapports déjà écrits gardent son nom (le courrier garde la carte avec son nom).
    // Rien de plus à la bascule suivante : la lettre n'est pas rejouée.
    run("nativeSystems.domain('listeSuivi').observe()");
    assert.equal(lettres(jeu.call('snapshot')).length, 1);
    // Sauvegarde : se valide et se recharge sans perte.
    assert.equal(run('!!parseSaveDocument(JSON.stringify(createSaveDocument()))'), true);
    const texte = jeu.call('export').meta.exportText;
    jeu.call('import', { text: texte });
    assert.equal(lettres(jeu.call('snapshot'))[0].cartes.length, 3);
  } finally { jeu.fermer(); }
});

test('Départ du suivi : un seul joueur suivi part, une lettre à une carte', () => {
  const { jeu, run, lire, a, b, c, reste, etoile } = preparer(1);
  try {
    const model = jeu.call('next_season', { confirmed: true });
    const l = lettres(model);
    assert.equal(l.length, 1);
    assert.deepEqual(l[0].cartes.map(x => x.id), [a]);
    assert.ok(l[0].sujet.includes(lire(`S.clubMail.mails.find(m=>m.type==='depart_suivi').cartes[0].name`)), 'le sujet porte son nom');
    assert.deepEqual(model.clubLife.listeSuivi.rows.map(r => r.id).sort(), [b, c, reste, etoile].sort());
    assert.ok(run(`S.listeSuivi.entries.every(e=>e.id!=='${a}')`));
  } finally { jeu.fermer(); }
});

test('Départ du suivi : aucun joueur suivi ne part, aucune lettre et la liste est intacte', () => {
  const { jeu, lire, run, ids } = preparer(0);
  try {
    const avant = lire('S.listeSuivi.entries.map(e=>e.id)');
    const model = jeu.call('next_season', { confirmed: true });
    assert.equal(lettres(model).length, 0);
    assert.deepEqual(lire('S.listeSuivi.entries.map(e=>e.id)'), avant);
    assert.equal(model.clubLife.listeSuivi.rows.length, 5, 'les cinq joueurs suivis sont toujours là');
    assert.equal(run("(S.clubMail?.mails||[]).some(m=>m.type==='depart_suivi')"), false);
  } finally { jeu.fermer(); }
});

test('Départ du suivi : ancienne sauvegarde, une ligne fantôme sort sans lettre ; le journal d\'avant la règle rejoue comme avant', () => {
  const { jeu, run, lire, a, reste } = preparer(0);
  try {
    // Ligne « parti » d'avant la règle : un fantôme, jamais une lettre rétroactive.
    run(`(()=>{const e=S.listeSuivi.entries.find(x=>x.id==='${a}');e.snap.parti=true;e.mv={k:'retraite',s:S.season,w:0,d:''};delete e.fiche;S.clubs.forEach(c=>{c.players=c.players.filter(p=>p.id!=='${a}')});})()`);
    run('validateCareer(S)');
    run("nativeSystems.domain('listeSuivi').observe()");
    assert.equal(lire(`S.listeSuivi.entries.some(e=>e.id==='${a}')`), false, 'le fantôme sort');
    assert.equal(run("(S.clubMail?.mails||[]).some(m=>m.type==='depart_suivi')"), false, 'aucune lettre rétroactive');
    // Entrée sans fiche (sauvegarde d'avant) : valide ; la fiche se note au relevé suivant.
    run(`delete S.listeSuivi.entries.find(x=>x.id==='${reste}').fiche`);
    run('validateCareer(S)');
    run("nativeSystems.domain('listeSuivi').observe()");
    assert.ok(lire(`S.listeSuivi.entries.find(e=>e.id==='${reste}').fiche`), 'fiche notée au relevé suivant');
    // Rejeu d'un ancien journal (marque `departSuivi` absente) : comme avant, la ligne reste, sans lettre.
    run(`globalThis.nativeAncienDepartSuivi=true;(()=>{for(const c of S.clubs)c.players=c.players.filter(p=>p.id!=='${reste}');S.market=S.market.filter(p=>p.id!=='${reste}');S.economy.freeAgents=S.economy.freeAgents.filter(p=>p.id!=='${reste}');})();nativeSystems.domain('listeSuivi').observe();delete globalThis.nativeAncienDepartSuivi`);
    assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${reste}').snap.parti`), true, 'ancien comportement : ligne « parti » gardée');
    assert.equal(run("(S.clubMail?.mails||[]).some(m=>m.type==='depart_suivi')"), false);
  } finally { jeu.fermer(); }
});

test('Départ du suivi : en pré-saison la lettre porte la date du jour vu, ne retient pas « Continuer » (équilibré, complet) et un autre courrier l\'arrête toujours', () => {
  const jeu = ouvrir(OPTIONS);
  const run = src => jeu.bridge.vm.run(src);
  const lire = src => JSON.parse(run(`JSON.stringify(${src})`));
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
    const ids = lire('S.clubs.slice(1,6).map(c=>c.players.find(p=>p.age>=24&&p.age<=29).id)');
    // Deux noms pour l'élision : voyelle (« d’Aphiwe ») et consonne (« de Benoît »).
    run(`(()=>{const nom=(id,n)=>{for(const c of S.clubs){const p=c.players.find(x=>x.id===id);if(p)p.name=n;}};nom('${ids[0]}','Aphiwe HLONGWANE');nom('${ids[1]}','Benoît MARION');})()`);
    jeu.call('suivi_epingler', { playerId: ids[0], categorie: 'cibles' });
    jeu.call('suivi_epingler', { playerId: ids[1], categorie: 'cibles' });
    const jour = lire('CDPreseason.pending(S)?.today');
    assert.match(jour, /^\d{4}-\d{2}-\d{2}$/, 'la carrière neuve est en pré-saison');
    const etat = () => JSON.parse(run('JSON.stringify(' + continuer.SIGNAL_SOURCE + ')'));
    const avant = etat();
    const regle = rythme => continuer.validate({ fromDate: avant.today, stops: { courrier: true, rythme } });
    // Un joueur suivi quitte le circuit : le relevé écrit la lettre, aujourd'hui (jour de la pré-saison), jamais plus tard.
    run(`(()=>{for(const c of S.clubs)c.players=c.players.filter(p=>p.id!=='${ids[0]}');S.market=(S.market||[]).filter(p=>p.id!=='${ids[0]}');})();nativeSystems.domain('listeSuivi').observe()`);
    let lettre = lire("S.clubMail.mails.filter(m=>m.type==='depart_suivi')");
    assert.equal(lettre.length, 1);
    assert.equal(lettre[0].date, jour, 'datée du jour de la pré-saison, pas du calendrier du monde');
    assert.equal(jeu.call('snapshot').clubLife.clubMail.mails.find(m => m.type === 'depart_suivi').sujet.length > 0, true);
    const apres = etat();
    assert.equal(apres.boite.some(m => /quitté le circuit|Plus de nouvelles/.test(m.sujet)), false, 'la lettre n\'arrive pas dans les courriers qui retiennent « Continuer »');
    for (const rythme of ['equilibre', 'complet']) {
      assert.equal(continuer.arrets(avant, apres, regle(rythme)).stop, null, rythme + ' : la lettre n\'arrête pas « Continuer »');
    }
    // Un autre courrier, lui, arrête toujours « Continuer ».
    run("nativeSystems.domain('clubMail').deposer(S,'imprevu_verdict','controle',{signature:'Le staff',sujet:'Autre courrier',texte:'Un autre courrier.',heure:'10:00'})");
    const autre = etat();
    for (const rythme of ['equilibre', 'complet']) {
      const arret = continuer.arrets(avant, autre, regle(rythme)).stop;
      assert.ok(arret && arret.detail.includes('Autre courrier'), rythme + ' : un autre courrier arrête (' + JSON.stringify(arret) + ')');
    }
    // La lettre reste visible dans la fenêtre Traitement (liste des courriers reçus).
    const recus = lire(`nativeSystems.domain('clubMail').recus(S,'${new Date(Date.parse(jour) - 86400000).toISOString().slice(0, 10)}',30)`);
    assert.ok(recus.some(m => m.type === 'depart_suivi'), 'la lettre est dans les courriers reçus');
    // Élision : « d’Aphiwe » (voyelle), « de Benoît » (consonne) dans la formulation « Plus de nouvelles … ».
    run(`(()=>{for(const c of S.clubs)c.players=c.players.filter(p=>p.id!=='${ids[1]}');S.market=(S.market||[]).filter(p=>p.id!=='${ids[1]}');})();nativeSystems.domain('listeSuivi').observe();S.clubMail.mails.filter(m=>m.type==='depart_suivi').forEach(m=>{m.f=1})`);
    const sujets = jeu.call('snapshot').clubLife.clubMail.mails.filter(m => m.type === 'depart_suivi').map(m => m.sujet).sort();
    assert.deepEqual(sujets, ['Plus de nouvelles d’Aphiwe HLONGWANE', 'Plus de nouvelles de Benoît MARION'].sort());
  } finally { jeu.fermer(); }
});
