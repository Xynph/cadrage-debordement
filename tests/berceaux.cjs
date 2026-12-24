'use strict';
// Berceaux des jeunes (lot 1 des origines, 22/12/2026) : tout jeune né dans la carrière, quelle que soit sa nationalité,
// reçoit un bassin de son pays et un premier club amateur inventé (berceaux.cjs), lisibles sur sa fiche.
// 1. Effet (échoue sans la règle) : un centre toulousain sort surtout des jeunes du Toulousain, un centre parisien peu.
// 2. Anciennes carrières à l'abri : sans le repère (rejeu d'une ligne sans la marque `berceaux`), jeunes identiques à
//    l'octet près, sans origine. 3. Hasard intact : la suite des tirages du moteur ne bouge pas.
// 4. Table : chaque bassin a ses clubs amateurs, aucun nom de club du registre, chaque club du registre a un bassin de son
//    pays. 5. Fiche : berceau et club formateur projetés pour un jeune neuf, rien pour un joueur de la base.
// 6. Toutes les nations du jeu : un berceau pour 100 % des jeunes (repli au nom du pays pour une nation sans table).
const assert = require('node:assert/strict');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const table = require(path.join(__dirname, '../native/engine/berceaux.json'));
const registre = require(path.join(__dirname, '../native/engine/world-registry.json'));
const nationale = require(path.join(__dirname, '../native/engine/world-nationale-extension.json'));

// 4. Table.
const tousBassins = Object.entries(table.pays).flatMap(([code, p]) => p.bassins.map(b => ({ ...b, cle: code + ':' + b.id })));
{
  assert.ok(Object.keys(table.pays).length >= 20, 'pays couverts');
  assert.equal(table.pays.FRA.bassins.length, 20, '18 bassins de France, l’outre-mer et le Pacifique');
  const ids = new Set(tousBassins.map(b => b.cle));
  const clubsReels = [...registre.clubs, ...nationale.clubs].map(c => String(c.name).toLowerCase());
  const amateurs = [...tousBassins.flatMap(b => b.clubs), ...table.repli.clubs];
  assert.equal(new Set(amateurs).size, amateurs.length, 'club amateur en double');
  for (const [code, p] of Object.entries(table.pays)) {
    assert.match(code, /^[A-Z]{3}$/, 'code de nation ' + code);
    assert.ok(p.bassins.length >= 4 && p.bassins.length <= 20, 'nombre de bassins ' + code);
    assert.equal(new Set(p.bassins.map(b => b.nom)).size, p.bassins.length, 'bassin en double ' + code);
  }
  for (const b of tousBassins) {
    assert.ok(b.clubs.length >= 3 && b.clubs.length <= 5, 'clubs amateurs du bassin ' + b.cle);
    assert.ok(Number.isInteger(b.poids) && b.poids > 0, 'poids du bassin ' + b.cle);
  }
  for (const nom of amateurs) assert.ok(!clubsReels.some(c => c.includes(nom.toLowerCase()) || nom.toLowerCase().includes(c)), 'nom de club du registre : ' + nom);
  const nationDuClub = require(path.join(__dirname, '../native/engine/noms-nationalite.cjs')).nationDuClubRegistre;
  for (const c of [...registre.clubs, ...nationale.clubs]) {
    const cle = table.clubs[String(c.id)], code = nationDuClub(c) ?? '';
    assert.ok(ids.has(cle) && cle.startsWith(code + ':'), 'club sans bassin de son pays : ' + c.id + ' ' + c.name + ' ' + cle);
  }
  for (const zone of new Set(nationale.clubs.map(c => c.region).filter(Boolean))) assert.ok(ids.has(table.zones[zone]), 'poule sans bassin : ' + zone);
  for (const [club, r] of Object.entries(table.reseau)) assert.ok(ids.has(r.bassin), 'club du réseau sans bassin : ' + club);
}

const etat = (jeu, code) => JSON.parse(jeu.bridge.vm.run('JSON.stringify((()=>{' + code + '})())'));
const jeunes = jeu => etat(jeu, `const l=[...S.development.academy,...S.aiRoster.academies.flatMap(a=>a.players)];
  return l.map(p=>({id:p.id,name:p.name,rating:p.rating,age:p.age,potential:p.dev?.potential,origine:nativeBerceaux.origineDe(S,p),stocke:p.origine!==undefined,nation:nativeFacts.origin(p.id)}));`);
// 300 jeunes d'un centre : bassin tiré pour chacun (aucune écriture dans la carrière).
const centre = (jeu, club) => etat(jeu, `const out=[];for(let i=0;i<300;i++){const p=academyPlayer(${club},i%15,S.season,5000+i,false,S.clubs[${club}]);
  const o=nativeBerceaux.origineDe(S,p);out.push(o?o.bassin:'SANS');}return out;`);

function carriere(ancienne) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  // Règle du lot 1 seule : les noms des territoires et le bassin visé (lot 2) ont leur test, enfants-pays.cjs.
  jeu.bridge.vm.run('globalThis.nativeAncienEnfantsPays = true;');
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
    assert.deepEqual(l.filter(b => b === 'SANS'), [], 'jeune sans berceau (' + nom + ')');
  }
  const part = (l, b) => l.filter(x => x === b).length / l.filter(x => x.startsWith('FRA:')).length;
  assert.ok(part(toulouse, 'FRA:toulousain') >= 0.45, 'centre toulousain : jeunes du Toulousain ' + part(toulouse, 'FRA:toulousain'));
  assert.ok(part(paris, 'FRA:toulousain') < 0.15, 'centre parisien : jeunes du Toulousain ' + part(paris, 'FRA:toulousain'));
  assert.ok(part(paris, 'FRA:idf') >= 0.45, 'centre parisien : jeunes d’Île-de-France ' + part(paris, 'FRA:idf'));
  assert.ok(new Set(paris.filter(x => x.startsWith('FRA:'))).size >= 10, 'centre parisien : un peu de tout');
  assert.ok(new Set(paris.map(x => x.slice(0, 3))).size >= 3, 'centre parisien : jeunes d’autres pays, bassin de leur pays');

  // Les vrais jeunes de la carrière (centre du club et centres des autres clubs) : tous ont un berceau, dans leur pays.
  const vrais = jeunes(neuve);
  assert.deepEqual(vrais.filter(j => !j.origine).map(j => j.id), [], 'jeune de la carrière sans berceau');
  assert.ok(new Set(vrais.map(j => j.nation)).size >= 8, 'jeunes de plusieurs nations');
  const amateurs = new Map(tousBassins.map(b => [b.cle, new Set(b.clubs)]));
  for (const j of vrais) {
    assert.ok(j.origine.bassin.startsWith(j.nation + ':'), 'bassin hors du pays du jeune : ' + j.nation + ' ' + j.origine.bassin);
    assert.ok((amateurs.get(j.origine.bassin) ?? new Set(table.repli.clubs)).has(j.origine.club), 'club amateur hors de son bassin : ' + JSON.stringify(j.origine));
    assert.ok(j.origine.premiersPas < j.origine.entree, 'premiers pas avant le centre');
  }
  assert.ok(vrais.some(j => j.id.startsWith('youth-0-') && j.origine), 'jeune du centre du manager avec un berceau');
  // Sauvegarde inchangée : l'origine d'un jeune du centre se recalcule, rien n'est écrit sur le joueur.
  assert.deepEqual(vrais.filter(j => j.stocke).map(j => j.id), [], 'origine écrite dans la sauvegarde');

  // 2. Anciennes carrières à l'abri : mêmes jeunes à l'octet près, sans origine.
  assert.equal(etat(ancienne, 'return S.berceauxVersion??null'), null, 'aucun repère dans une ancienne carrière');
  const anciens = jeunes(ancienne);
  assert.deepEqual(anciens.filter(j => j.origine).map(j => j.id), [], 'origine posée dans une ancienne carrière');
  assert.deepEqual(anciens, vrais.map(j => ({ ...j, origine: null })), 'jeunes différents avec ou sans la règle');
  assert.deepEqual(centre(ancienne, 0).filter(b => b !== 'SANS'), [], 'berceau tiré sans le repère');

  // 3. Hasard intact : même suite de tirages, puis une semaine jouée identique.
  const tirages = jeu => etat(jeu, 'return Array.from({length:8},()=>Math.random())');
  assert.deepEqual(tirages(neuve), tirages(ancienne), 'suite des tirages du moteur');
  const empreinte = jeu => etat(jeu, `return S.clubs.map(c=>c.players.map(p=>[p.id,p.rating,p.condition,p.injury]))`);
  assert.deepEqual(empreinte(neuve), empreinte(ancienne), 'effectifs identiques');

  // 5. Fiche : la projection porte le berceau du jeune, rien pour un joueur de la base.
  const fiche = etat(neuve, `const j=S.development.academy.find(p=>nativeBerceaux.origineDe(S,p)),b=S.clubs[0].players.find(p=>!/^(youth|academy)-/.test(p.id));
    return {j:nativeFacts.project(j.id,undefined,j),b:nativeFacts.project(b.id,undefined,b),o:nativeBerceaux.origineDe(S,j)};`);
  const bassin = tousBassins.find(b => b.cle === fiche.o.bassin);
  assert.equal(fiche.j.berceau, bassin.nom, 'berceau sur la fiche');
  assert.equal(fiche.j.clubFormateur, fiche.o.club, 'club formateur sur la fiche');
  assert.match(fiche.j.clubFormateurArticle, /^(à l'|au |à )$/, 'article du club formateur');
  assert.equal(fiche.j.premiersPas, fiche.o.premiersPas, 'premiers pas sur la fiche');
  for (const k of ['berceau', 'clubFormateur', 'premiersPas']) assert.equal(Object.hasOwn(fiche.b, k), false, 'joueur de la base : ' + k);

  // 6. Toutes les nations du jeu, trois graines de 100 jeunes : un berceau pour chacun, dans son pays ; repli au nom du pays.
  const nations = etat(neuve, `const out={};for(const code of Object.keys(nativeFacts.nations)){let ok=0,repli=0,nom=null;
    for(const g of ['a','b','c'])for(let i=0;i<100;i++){const o=nativeBerceaux.tirage('youth-test-'+g+'-'+code+'-'+i,code,nativeBerceaux.duClub(0),S.season,17);
      const f=o&&nativeBerceaux.projeter({origine:{...o,centre:0,entree:S.season}});if(o&&o.bassin.startsWith(code+':')&&f.berceau)ok++;if(o&&o.bassin.endsWith(':repli')){repli++;nom=f.berceau;}}
    out[code]={ok,repli,nom,nomPays:nativeFacts.nations[code][0]};}return out;`);
  for (const [code, r] of Object.entries(nations)) {
    assert.equal(r.ok, 300, 'nation ' + code + ' : berceau pour chaque jeune');
    assert.equal(r.repli > 0, !Object.hasOwn(table.pays, code), 'nation ' + code + ' : repli seulement sans table');
    if (r.repli) assert.equal(r.nom, r.nomPays, 'repli au nom du pays ' + code);
  }
  console.log('berceaux : pays avec table', Object.keys(table.pays).length, '; repli', Object.keys(nations).filter(c => !Object.hasOwn(table.pays, c)).join(' '));

  // Sauvegarde : la carrière avec des berceaux reste valide.
  const r = neuve.bridge.handle({ id: 9001, command: 'save_game', payload: {} });
  assert.notEqual(String(r.error ?? ''), 'berceau invalide.', 'sauvegarde');
  assert.equal(etat(neuve, 'try{validateCareer(S);return true}catch(e){return String(e.message||e)}'), true, 'carrière valide');
} finally {
  neuve.close?.(); ancienne.close?.();
}
console.log('ok berceaux');
