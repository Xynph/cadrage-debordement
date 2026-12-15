'use strict';
// Liste de suivi (maquette A du 14/12/2026) : épinglage de n'importe quel joueur du Monde, catégorie, anciennes étoiles
// lues telles quelles, dernier mouvement relevé après les commandes, carrière sans suivi inchangée.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, testVm: true });
const vm = jeu.bridge.vm;
const lire = expr => { const t = vm.run(`JSON.stringify(${expr})`); return t === undefined || t === 'undefined' ? undefined : JSON.parse(t); };
try {
  let model = creer(jeu, 102);
  const ids = lire(`({own:S.clubs[S.club].players[0].id,other:S.clubs[5].players[3].id,autre:S.clubs[6].players[1].id,pool:(S.market[0]||S.economy.freeAgents[0]).id})`);
  const rows = m => m.clubLife.listeSuivi.rows;
  const ctx = () => lire('({season:S.season,week:S.worldMode?.week??S.round,club:S.club})');

  // Carrière sans suivi : projection vide, rien n'est écrit dans la carrière.
  assert.deepEqual(model.clubLife.listeSuivi.rows, []);
  assert.equal(lire('S.listeSuivi'), undefined);
  const empreinte = vm.run('JSON.stringify(S.manager.watch)+JSON.stringify(S.interclubSuivis||null)');

  // Épingler un joueur d'un autre club, un des siens, puis changer de catégorie.
  model = jeu.call('suivi_epingler', { playerId: ids.other, categorie: 'adversaires' });
  model = jeu.call('suivi_epingler', { playerId: ids.own, categorie: 'a_vendre' });
  let r = rows(model);
  assert.deepEqual(r.map(x => [x.id, x.categorie, x.own, x.source]), [[ids.other, 'adversaires', false, 'epingle'], [ids.own, 'a_vendre', true, 'epingle']]);
  assert.equal(r[0].mouvement.texte, 'Ajouté au suivi');
  assert.ok(r[0].club && r[0].pos && Number.isInteger(r[0].age), 'club, poste et âge');
  assert.ok(!('salary' in r[0]) && !('hidden' in r[0]), 'rien de caché');
  model = jeu.call('suivi_epingler', { playerId: ids.other, categorie: 'cibles' });
  assert.equal(rows(model).find(x => x.id === ids.other).categorie, 'cibles');
  assert.equal(rows(model).length, 2, 'changer de catégorie ne duplique pas');
  // Le joueur d'un autre club allume aussi l'étoile du Marché entre clubs.
  assert.deepEqual(lire('S.interclubSuivis'), [ids.other]);

  // Anciennes étoiles lues telles quelles (catégorie Cibles par défaut) ; l'étoile du Recrutement marche à l'identique.
  model = jeu.call('manager_recruitment_watch', { context: ctx(), playerId: ids.pool });
  assert.deepEqual(lire('S.manager.watch'), [ids.pool]);
  let ligne = rows(model).find(x => x.id === ids.pool);
  assert.ok(ligne && ligne.categorie === 'cibles' && ligne.source === 'recrutement', 'ancien suivi dans la liste');
  model = jeu.call('interclub_follow', { playerId: ids.autre, follow: true });
  assert.equal(rows(model).find(x => x.id === ids.autre).source, 'marche');
  // Un relevé (commande qui touche les clubs) adopte les anciens suivis : rien n'est perdu.
  vm.run("nativeSystems.domain('listeSuivi').observe()");
  assert.deepEqual(lire('S.listeSuivi.entries.map(e=>[e.id,e.ep])'), [[ids.other, true], [ids.own, true], [ids.pool, false], [ids.autre, false]]);
  // Retirer l'ancienne étoile retire la ligne adoptée (aucune ligne fantôme), même avant le relevé suivant.
  model = jeu.call('manager_recruitment_watch', { context: ctx(), playerId: ids.pool });
  assert.equal(rows(model).some(x => x.id === ids.pool), false);
  vm.run("nativeSystems.domain('listeSuivi').observe()");
  assert.equal(lire('S.listeSuivi.entries.some(e=>e.id===' + JSON.stringify(ids.pool) + ')'), false);

  // Dernier mouvement : prolongation, blessure, rétablissement, transfert, libre, retraite.
  const joueur = id => `(()=>{for(const c of S.clubs){const p=c.players.find(x=>x.id==='${id}');if(p)return [p,c];}})()`;
  const mouvement = () => rows(jeu.call('suivi_epingler', { playerId: ids.other, categorie: 'cibles' })).find(x => x.id === ids.other).mouvement;
  const releve = () => vm.run("nativeSystems.domain('listeSuivi').observe()");
  vm.run(`${joueur(ids.other)}[0].contractEnd+=2`); releve();
  assert.deepEqual(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.other}').mv.k`), 'prolonge');
  vm.run(`${joueur(ids.other)}[0].injury=3`); releve();
  assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.other}').mv.k`), 'blesse');
  assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.other}').mv.d`), '3');
  vm.run(`${joueur(ids.other)}[0].injury=0`); releve();
  assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.other}').mv.k`), 'retabli');
  vm.run(`(()=>{const [p,c]=${joueur(ids.other)};c.players=c.players.filter(x=>x!==p);S.clubs[7].players.push(p);})()`); releve();
  assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.other}').mv.k`), 'transfert');
  const apres = mouvement();
  assert.equal(apres.texte, 'Rejoint ' + lire('S.clubs[7].name'));
  vm.run(`(()=>{const [p,c]=${joueur(ids.other)};c.players=c.players.filter(x=>x!==p);})()`); releve();
  // Départ du circuit (14/12/2026) : plus de ligne fantôme « Retraité ». Cette carrière à cadence hebdomadaire n'a pas de
  // courrier du club : le joueur sort de la liste sans lettre (la lettre : tests/courrier-depart-suivi.cjs).
  assert.equal(lire(`S.listeSuivi.entries.some(e=>e.id==='${ids.other}')`), false, 'joueur parti : sorti de la liste, aucune ligne fantôme');
  const parti = rows(jeu.call('suivi_epingler', { playerId: ids.own, categorie: 'jeunes' }));
  assert.equal(parti.some(x => x.id === ids.other), false);
  assert.equal(lire('S.interclubSuivis').includes(ids.other), false, 'sorti aussi du Marché entre clubs');

  // Une commande du jeu qui touche les clubs lance le relevé (advance_day).
  vm.run(`S.listeSuivi.entries.find(e=>e.id==='${ids.own}').snap.fin-=1`);
  model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  assert.equal(lire(`S.listeSuivi.entries.find(e=>e.id==='${ids.own}').mv.k`), 'prolonge');

  // Retirer : de la liste et des deux anciennes listes.
  model = jeu.call('suivi_retirer', { playerId: ids.autre });
  assert.equal(rows(model).some(x => x.id === ids.autre), false);
  assert.equal(lire('S.interclubSuivis').includes(ids.autre), false);

  // Refus : catégorie inconnue, joueur introuvable, champ en trop, 60 joueurs au plus.
  for (const p of [{ playerId: ids.own, categorie: 'x' }, { playerId: 'absent', categorie: 'cibles' }, { playerId: ids.own, categorie: 'cibles', plus: 1 }, { categorie: 'cibles' }]) {
    const avant = vm.run('JSON.stringify(S.listeSuivi)');
    const e = jeu.brut('suivi_epingler', p); assert.equal(e.ok, false, JSON.stringify(p));
    assert.equal(vm.run('JSON.stringify(S.listeSuivi)'), avant, 'refus sans effet');
  }
  // Plafond : 60 joueurs suivis au plus (entrées ajoutées d'un coup dans la carrière), un joueur déjà suivi reste modifiable.
  vm.run(`(()=>{const l=S.listeSuivi;const n=l.entries.length;let k=0;for(const c of S.clubs){for(const p of c.players){if(l.entries.length>=60)return;if(!l.entries.some(e=>e.id===p.id)&&c.id!==S.club){l.entries.push({id:p.id,nom:p.name,cat:'cibles',ep:true,since:[S.season,0],snap:{club:c.id,fin:p.contractEnd,bl:0,lib:false,parti:false},mv:null});}}}})()`);
  assert.equal(lire('S.listeSuivi.entries.length'), 60);
  const libre = lire('S.clubs.flatMap(c=>c.players).find(p=>!S.listeSuivi.entries.some(e=>e.id===p.id)).id');
  const plein = jeu.brut('suivi_epingler', { playerId: libre, categorie: 'cibles' });
  assert.equal(plein.ok, false); assert.match(plein.error, /60 joueurs/);
  assert.ok(empreinte.length > 0);
  console.log('Liste de suivi PASS : épinglage, catégories, anciennes étoiles lues et adoptées, mouvements, départ du circuit sans fantôme, retrait, refus, plafond de 60.');
} finally { jeu.fermer(); }
