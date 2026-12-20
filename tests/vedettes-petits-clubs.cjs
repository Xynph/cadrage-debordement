'use strict';
// Petits clubs (choix de Léo, 07/12/2026 : « les vedettes refusent les petits clubs » ; son second volet, qualités floues
// d'un joueur non observé, est remplacé le 09/12/2026 : qualités visibles, Niveau et Potentiel inconnus). Constat d'origine : au plus petit club, 41 des 90 joueurs libres s'affichaient S+ pour 2 à 5 k€ par semaine,
// qualités connues exactement sans les avoir vus (leurs qualités dépassaient leur niveau d'une douzaine de points).
const assert = require('node:assert/strict');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const knowledge = require('../native/engine/player-knowledge.cjs').factory();

const MOTIF = 'Il vise un club plus ambitieux.';
const jeu = ouvrir({ reglesOfficielles: true, testVm: true });
try {
  const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 90 }));
  const vm = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + code + ')'));

  // 1. Joueurs libres des petits clubs : qualités au niveau du joueur.
  const bassin = vm("S.economy.freeAgents.filter(p=>String(p.id).startsWith('small-')).map(p=>[p.rating,CDNiveauCalcule.niveauJoueur(p).niveau])");
  assert.ok(bassin.length >= 30, 'bassin des petits clubs présent');
  const moyenne = bassin.reduce((n, [r, c]) => n + c - r, 0) / bassin.length;
  assert.ok(Math.abs(moyenne) <= 3, 'qualités au niveau du joueur (écart moyen ' + moyenne.toFixed(1) + ')');

  // 2. Les vedettes refusent : pastille dans la liste, offre refusée quel que soit le salaire.
  const notes = vm('S.clubs[S.club].players.map(p=>p.rating)').sort((a, b) => b - a).slice(0, 15);
  const nous = notes.reduce((n, v) => n + v, 0) / notes.length;
  const vrais = new Map(vm('S.market.map(p=>[p.id,p.rating])'));
  const vedettes = model.market.filter(p => vrais.get(p.id) > nous + 16);
  assert.ok(vedettes.length > 0, 'des joueurs bien au-dessus du club existent sur le marché');
  for (const p of vedettes) { assert.equal(p.available, false, p.name); assert.equal(p.reason, MOTIF, p.name); }
  const refus = jeu.brut('recruit', { playerId: vedettes[0].id, salary: 30000, years: 2, confirmed: true });
  assert.equal(refus.ok, false, 'offre à une vedette refusée');
  assert.match(refus.error, /club plus ambitieux/);
  const devis = jeu.brut('transfer_offer_quote', { playerId: vedettes[0].id });
  if (devis.ok) assert.ok(JSON.stringify(devis.model).includes(MOTIF), 'le devis dit pourquoi');
  // Relève du recrutement : même refus, signalé sur la ligne.
  const releve = (model.clubLife.regenScouting?.candidates || []).filter(p => p.reason === MOTIF.slice(0, -1));
  assert.ok(releve.length > 0, 'des vedettes dans la relève');
  for (const p of releve) { assert.equal(p.available, false, p.name); assert.equal(p.vedette, true, p.name); }
  assert.ok(vedettes.every(p => p.vedette === true), 'refus signalé sur la ligne');
  // Un joueur de notre niveau vient toujours.
  assert.ok(model.market.some(p => vrais.get(p.id) <= nous + 5 && p.reason !== MOTIF), 'des joueurs à notre portée restent');
  // Écart de 5 points (audit d'équilibre du 20/12/2026, affaires-transferts.json) : des joueurs qui venaient avec l'écart
  // d'avant (10 points, ligne de journal sans marque « vedettesEcart ») refusent désormais, et seulement eux en plus.
  assert.equal(vm('nativeAffairesReglages.vedette.ecart'), 5, 'écart réglé dans les données');
  const reponses = vm('(()=>{const neuf=S.market.map(p=>[p.id,vedetteRefus(p)]);globalThis.nativeAncienEcartVedettes=true;const avant=S.market.map(p=>vedetteRefus(p));delete globalThis.nativeAncienEcartVedettes;return neuf.map(([id,r],i)=>[id,r,avant[i]]);})()');
  const nouveaux = reponses.filter(([, r, avant]) => r === MOTIF && avant === '');
  assert.ok(nouveaux.length > 0, 'des joueurs qui venaient refusent avec l’écart de 5');
  assert.ok(reponses.every(([, r, avant]) => avant === '' || r === MOTIF), 'un refus d’avant reste un refus');
  for (const [id] of nouveaux) { const p = model.market.find(q => q.id === id); assert.equal(p.available, false, p.name); assert.equal(p.reason, MOTIF, p.name); }
  // Le meilleur club du monde : aucun club plus ambitieux ; un joueur entre l'écart réglé et l'écart d'avant y vient comme
  // avant (sinon Toulouse perdait ses vedettes « pour un club plus ambitieux » qui n'existe pas). Trente copies de joueurs du
  // marché, notées 6 à 8 points au-dessus de ses 15 meilleurs, entrent dans cette bande.
  const sommet = vm(`(()=>{const moy=c=>{const n=c.players.map(q=>q.rating).filter(Number.isFinite).sort((a,b)=>b-a).slice(0,15);return n.length<15?-1:n.reduce((s,v)=>s+v,0)/15;};
    const ici=S.club,haut=S.clubs.reduce((a,c)=>moy(c)>moy(a)?c:a);S.club=haut.id;
    try{const m=moy(haut),L=[...S.market,...S.market.slice(0,30).map((p,i)=>({...p,id:p.id+'-sommet-'+i,age:25,rating:Math.round(m)+6+(i%3)}))],bande=L.filter(p=>p.rating>m+5&&p.rating<=m+8).length,neuf=L.map(p=>vedetteRefus(p));globalThis.nativeAncienEcartVedettes=true;
      const avant=L.map(p=>vedetteRefus(p));delete globalThis.nativeAncienEcartVedettes;return {bande,ecarts:neuf.filter((r,i)=>r!==avant[i]).length};}
    finally{S.club=ici;}})()`);
  assert.ok(sommet.bande > 0, 'des joueurs entre l’écart réglé et l’écart d’avant pour le meilleur club : ' + sommet.bande);
  assert.equal(sommet.ecarts, 0, 'au meilleur club du monde, mêmes réponses qu’avec l’écart d’avant');

  // 3. Jamais observé (« Précises ») : qualités visibles comme dans Football Manager (Léo, 09/12/2026), Niveau inconnu.
  const libre = model.market.find(p => p.knowledge?.stage === 'unobserved');
  assert.ok(libre, 'joueur jamais observé sur le marché');
  assert.equal(libre.knowledge.exact, true, 'qualités exactes');
  assert.equal(libre.knowledge.qualitesLargeur, undefined);
  assert.equal(libre.attributesV2Range, undefined);
  assert.equal(libre.rating, null);
  assert.equal(libre.ratingRange, null, 'Niveau inconnu');
  assert.equal(libre.niveauCalcule, undefined);
  // Liste entre clubs : jamais le Niveau calculé du moteur pour un joueur jamais vu.
  const entre = (model.clubLife.interclubMarket?.candidates || model.clubLife.interclubMarket?.players || []).filter(p => p.knowledge?.stage === 'unobserved');
  for (const p of entre.slice(0, 200)) assert.equal(p.niveauCalcule, undefined, 'entre clubs : ' + p.name);
  const adverse = jeu.call('club_sheet', { club: 0 }).clubSheet.squad.filter(p => p.knowledge?.stage === 'unobserved');
  assert.ok(adverse.length > 20);
  for (const p of adverse) assert.equal(p.niveauCalcule, undefined, 'fiche adverse : ' + p.name);
} finally { jeu.fermer(); }

// 4. Projection seule : jamais observé et observé.
const etat = {
  season: 1, club: 0, round: 0, clubs: [{ id: 0, players: [{ id: 'a', rating: 60, age: 25 }] }, { id: 1, players: [{ id: 'b', rating: 80, age: 25 }, { id: 'c', rating: 80, age: 25 }] }],
  manager: { reports: [{ playerId: 'c', mission: 'm1', note: 80, potential: 85, season: 1, week: 0 }] }, market: [], economy: { week: 0 },
};
const vue = knowledge.visibility(etat);
assert.equal(vue.a.knowledge.owned, true);
assert.equal(vue.b.knowledge.exact, true, 'jamais observé : qualités précises');
assert.equal(vue.b.knowledge.qualitesLargeur, undefined);
assert.equal(vue.b.ratingRange, null, 'jamais observé : Niveau inconnu');
assert.equal(vue.c.knowledge.exact, true, 'observé : précis');
assert.notEqual(vue.c.sansNiveau, true);
console.log('vedettes-petits-clubs : OK');
