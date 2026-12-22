'use strict';
// Berceaux des jeunes (lot 1 des origines, 22/12/2026, captures/origines-joueurs/PROPOSITION.md) : un jeune français né
// dans la carrière reçoit un bassin et un premier club amateur inventé (berceaux.cjs), lisibles sur sa fiche.
// 1. Effet (échoue sans la règle) : un centre toulousain sort surtout des jeunes du Toulousain, un centre parisien peu.
// 2. Anciennes carrières à l'abri : sans le repère (rejeu d'une ligne sans la marque `berceaux`), jeunes identiques à
//    l'octet près, sans origine. 3. Hasard intact : la suite des tirages du moteur ne bouge pas.
// 4. Table : chaque bassin a ses clubs amateurs, aucun nom de club du registre, chaque club français et chaque poule de la
//    Nationale a un bassin. 5. Fiche : berceau et club formateur projetés pour un jeune neuf, rien pour un joueur de la base.
const assert = require('node:assert/strict');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const table = require(path.join(__dirname, '../native/engine/berceaux.json'));
const registre = require(path.join(__dirname, '../native/engine/world-registry.json'));
const nationale = require(path.join(__dirname, '../native/engine/world-nationale-extension.json'));

// 4. Table.
{
  assert.equal(table.bassins.length, 20, '18 bassins, l’outre-mer et le Pacifique');
  const ids = new Set(table.bassins.map(b => b.id));
  const clubsReels = [...registre.clubs, ...nationale.clubs].map(c => String(c.name).toLowerCase());
  const amateurs = table.bassins.flatMap(b => b.clubs);
  assert.equal(new Set(amateurs).size, amateurs.length, 'club amateur en double');
  for (const b of table.bassins) {
    assert.ok(b.clubs.length >= 3 && b.clubs.length <= 5, 'clubs amateurs du bassin ' + b.id);
    assert.ok(Number.isInteger(b.poids) && b.poids > 0, 'poids du bassin ' + b.id);
  }
  for (const nom of amateurs) assert.ok(!clubsReels.some(c => c.includes(nom.toLowerCase()) || nom.toLowerCase().includes(c)), 'nom de club du registre : ' + nom);
  for (const c of [...registre.clubs.filter(c => c.country === 'FR'), ...nationale.clubs.filter(c => c.country === 'FR')])
    assert.ok(ids.has(table.clubs[String(c.id)]), 'club français sans bassin : ' + c.id + ' ' + c.name);
  for (const zone of new Set(nationale.clubs.map(c => c.region).filter(Boolean))) assert.ok(ids.has(table.zones[zone]), 'poule sans bassin : ' + zone);
  for (const [club, r] of Object.entries(table.reseau)) assert.ok(ids.has(r.bassin), 'club du réseau sans bassin : ' + club);
}

const etat = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify((()=>{' + code + '})())'));
const jeunes = jeu => etat(jeu, `const l=[...S.development.academy,...S.aiRoster.academies.flatMap(a=>a.players)];
  return l.map(p=>({id:p.id,name:p.name,rating:p.rating,age:p.age,potential:p.dev?.potential,origine:p.origine??null,nation:nativeFacts.origin(p.id)}));`);
// 300 jeunes d'un centre : bassin tiré pour chacun (aucune écriture dans la carrière).
const centre = (jeu, club) => etat(jeu, `const out=[];for(let i=0;i<300;i++){const p=academyPlayer(${club},i%15,S.season,5000+i,false,S.clubs[${club}]);
  if(p.origine)out.push(p.origine.bassin);else out.push(nativeFacts.origin(p.id)==='FRA'?'SANS':null);}return out;`);

function carriere(ancienne) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  if (ancienne) jeu.bridge.vm.run('globalThis.nativeAncienBerceaux = true;');
  jeu.call('new_career', { mode: 'world-champ', club: 0 });
  if (ancienne) jeu.bridge.vm.run('delete globalThis.nativeAncienBerceaux;');
  return jeu;
}

const neuve = carriere(false), ancienne = carriere(true);
try {
  // 1. Effet.
  assert.equal(etat(neuve, 'return S.berceauxVersion??null'), 1, 'repère de la carrière neuve');
  const toulouse = centre(neuve, 0), paris = centre(neuve, 11);
  for (const [nom, l] of [['Toulouse', toulouse], ['Paris', paris]]) {
    assert.deepEqual(l.filter(b => b === 'SANS'), [], 'jeune français sans berceau (' + nom + ')');
    assert.ok(l.filter(Boolean).length >= 200, 'jeunes français du centre de ' + nom);
  }
  const part = (l, b) => l.filter(x => x === b).length / l.filter(x => x && x !== 'SANS').length;
  assert.ok(part(toulouse, 'toulousain') >= 0.45, 'centre toulousain : jeunes du Toulousain ' + part(toulouse, 'toulousain'));
  assert.ok(part(paris, 'toulousain') < 0.15, 'centre parisien : jeunes du Toulousain ' + part(paris, 'toulousain'));
  assert.ok(part(paris, 'idf') >= 0.45, 'centre parisien : jeunes d’Île-de-France ' + part(paris, 'idf'));
  assert.ok(new Set(paris).size >= 10, 'centre parisien : un peu de tout');

  // Les vrais jeunes de la carrière (centre du club et centres des autres clubs) : berceau pour les Français des clubs
  // français seulement, jamais pour un étranger.
  const vrais = jeunes(neuve);
  assert.ok(vrais.filter(j => j.origine).length >= 20, 'jeunes de la carrière avec un berceau');
  assert.deepEqual(vrais.filter(j => j.origine && j.nation !== 'FRA').map(j => j.id), [], 'étranger avec un berceau');
  const amateurs = new Map(table.bassins.map(b => [b.id, new Set(b.clubs)]));
  for (const j of vrais.filter(j => j.origine)) {
    assert.ok(amateurs.get(j.origine.bassin)?.has(j.origine.club), 'club amateur hors de son bassin : ' + JSON.stringify(j.origine));
    assert.ok(j.origine.premiersPas < j.origine.entree, 'premiers pas avant le centre');
  }
  assert.ok(vrais.some(j => j.id.startsWith('youth-0-') && j.origine), 'jeune du centre du manager avec un berceau');

  // 2. Anciennes carrières à l'abri : mêmes jeunes à l'octet près, sans origine.
  assert.equal(etat(ancienne, 'return S.berceauxVersion??null'), null, 'aucun repère dans une ancienne carrière');
  const anciens = jeunes(ancienne);
  assert.deepEqual(anciens.filter(j => j.origine).map(j => j.id), [], 'origine posée dans une ancienne carrière');
  assert.deepEqual(anciens, vrais.map(j => ({ ...j, origine: null })), 'jeunes différents avec ou sans la règle');
  assert.deepEqual(centre(ancienne, 0).filter(b => b && b !== 'SANS'), [], 'berceau tiré sans le repère');

  // 3. Hasard intact : même suite de tirages, puis une semaine jouée identique.
  const tirages = jeu => etat(jeu, 'return Array.from({length:8},()=>Math.random())');
  assert.deepEqual(tirages(neuve), tirages(ancienne), 'suite des tirages du moteur');
  const empreinte = jeu => etat(jeu, `return S.clubs.map(c=>c.players.map(p=>[p.id,p.rating,p.condition,p.injury]))`);
  assert.deepEqual(empreinte(neuve), empreinte(ancienne), 'effectifs identiques');

  // 5. Fiche : la projection porte le berceau du jeune, rien pour un joueur de la base.
  const fiche = etat(neuve, `const j=S.development.academy.find(p=>p.origine),b=S.clubs[0].players.find(p=>!/^(youth|academy)-/.test(p.id));
    return {j:nativeFacts.project(j.id,undefined,j),b:nativeFacts.project(b.id,undefined,b),o:j.origine};`);
  const bassin = table.bassins.find(b => b.id === fiche.o.bassin);
  assert.equal(fiche.j.berceau, bassin.nom, 'berceau sur la fiche');
  assert.equal(fiche.j.clubFormateur, fiche.o.club, 'club formateur sur la fiche');
  assert.match(fiche.j.clubFormateurArticle, /^(à l'|au |à )$/, 'article du club formateur');
  assert.equal(fiche.j.premiersPas, fiche.o.premiersPas, 'premiers pas sur la fiche');
  for (const k of ['berceau', 'clubFormateur', 'premiersPas']) assert.equal(Object.hasOwn(fiche.b, k), false, 'joueur de la base : ' + k);

  // Sauvegarde : la carrière avec des berceaux reste valide.
  const r = neuve.bridge.handle({ id: 9001, command: 'save_game', payload: {} });
  assert.notEqual(String(r.error ?? ''), 'berceau invalide.', 'sauvegarde');
  assert.equal(etat(neuve, 'try{validateCareer(S);return true}catch(e){return String(e.message||e)}'), true, 'carrière valide');
} finally {
  neuve.close?.(); ancienne.close?.();
}
console.log('ok berceaux');
