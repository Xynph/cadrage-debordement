'use strict';
// Noms inventés selon la nationalité de la personne (défaut relevé par Léo le 07/12/2026 : avec un club irlandais,
// les jeunes du centre et les joueurs libres portaient des prénoms et noms français).
// Carrière Monde créée avec le club irlandais 40 : chaque espoir, joueur libre ou de complément porte un prénom et un
// nom de la nation que le jeu lui affiche ; staff généré, président et directeur sportif : ceux du pays du club.
const assert = require('node:assert/strict');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const CLUB = 40;
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  jeu.call('new_career', { mode: 'world-champ', club: CLUB });
  const etat = JSON.parse(jeu.bridge.vm.run(`(()=>{
    const origine = id => nativeFacts.origin(id), joueurs = [];
    for (const p of S.development.academy) joueurs.push(['centre du club', p.id, p.name, origine(p.id)]);
    for (const a of S.aiRoster.academies) for (const p of a.players) joueurs.push(['centre ' + a.clubId, p.id, p.name, origine(p.id)]);
    for (const p of S.economy.freeAgents) if (/^small-/.test(p.id)) joueurs.push(['joueur libre', p.id, p.name, origine(p.id)]);
    for (const c of S.clubs) for (const p of c.players) if (/^depth-/.test(p.id)) joueurs.push(['complément ' + c.id, p.id, p.name, origine(p.id)]);
    const staff = S.staffCareer.people.flat(3).filter(p => p?.generation?.nation).map(p => [p.clubId, p.name, p.generation.nation]);
    const direction = S.clubDirections.clubs[${CLUB}];
    return JSON.stringify({ joueurs, staff, direction: [direction.president.name, direction.director.name],
      version: S.nomsNationaliteVersion, francais: [FIRST, LAST] });
  })()`));

  // Le défaut : un jeune affiché irlandais (ou d'une autre nation que la France) avec un prénom et un nom français.
  const [prenomsFr, nomsFr] = etat.francais.map(l => new Set(l));
  const francais = etat.joueurs.filter(([, , nom, nation]) => {
    const [prenom, ...reste] = nom.split(' ');
    return nation !== 'FRA' && prenomsFr.has(prenom) && nomsFr.has(reste.join(' '));
  });
  assert.deepEqual(francais.slice(0, 5), [], 'joueurs étrangers aux prénom et nom français');
  assert.ok(etat.joueurs.filter(j => j[0] === 'centre du club' && j[3] === 'IRE').length >= 5, 'espoirs irlandais au centre du club 40');

  const noms = require(path.join(__dirname, '../native/engine/noms-nationalite.cjs'))();
  assert.equal(etat.version, noms.VERSION, 'repère de la carrière');
  // Prénom (éventuellement composé) et nom d'un même groupe de la liste de la nation.
  const deLaListe = (nom, liste) => (liste ?? []).some(([, prenoms, familles]) => {
    const mots = nom.split(' ');
    for (let i = 1; i < mots.length; i++) {
      const prenom = mots.slice(0, i).join(' '), famille = mots.slice(i).join(' ');
      if (familles.includes(famille) && (prenoms.includes(prenom) || prenom.split('-').every(p => prenoms.includes(p)))) return true;
    }
    return false;
  });
  const deLaNation = (nom, nation) => deLaListe(nom, noms.groupes(nation));
  // Un jeune d'outre-mer ou du Pacifique porte un nom de son territoire (berceaux.json, 22/12/2026), jamais de la liste commune.
  const territoires = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(Object.fromEntries(${JSON.stringify(etat.joueurs.map(j => j[1]))}.flatMap(id=>{const t=nativeBerceaux.territoireDe(S,{id});return t?[[id,nativeBerceaux.nomsTerritoire(t)]]:[];})))`));
  assert.ok(Object.keys(territoires).length > 0, 'jeunes d’outre-mer et du Pacifique');
  const hors = etat.joueurs.filter(([, id, nom, nation]) => noms.groupes(nation) && !deLaListe(nom, territoires[id] ?? noms.groupes(nation)));
  assert.deepEqual(hors.slice(0, 5), [], 'joueurs inventés hors de la liste de leur nation');
  assert.ok(etat.joueurs.length > 500, 'échantillon de joueurs inventés');
  const nations = new Set(etat.joueurs.map(j => j[3]));
  for (const n of ['IRE', 'FRA', 'ENG', 'RSA', 'NZL', 'FIJ', 'JPN', 'GEO']) assert.ok(nations.has(n), 'nation présente : ' + n);

  const staffClub = etat.staff.filter(([club]) => club === CLUB);
  assert.ok(staffClub.length > 0 && staffClub.every(([, , nation]) => nation === 'IRE'), 'staff généré du club irlandais');
  assert.deepEqual(etat.staff.filter(([, nom, nation]) => !deLaNation(nom, nation)).slice(0, 5), [], 'staff hors de la liste de son pays');
  for (const nom of etat.direction) assert.ok(deLaNation(nom, 'IRE'), 'dirigeant irlandais : ' + nom);

  // Doublons : aucun nom porté deux fois dans un même centre de formation.
  const parCentre = new Map();
  for (const [lieu, , nom] of etat.joueurs) {
    if (!lieu.startsWith('centre')) continue;
    const vus = parCentre.get(lieu) ?? new Set();
    assert.ok(!vus.has(nom), 'nom en double au ' + lieu + ' : ' + nom);
    vus.add(nom); parCentre.set(lieu, vus);
  }
  console.log('Noms par nationalité :', etat.joueurs.length, 'joueurs inventés,', etat.staff.length, 'membres du staff, club irlandais cohérent.');
} finally {
  jeu.fermer();
}

// Joueurs de la base (décision du directeur, 07/12/2026) : seul le nom qui détonne vraiment avec la nationalité affichée
// change (ex. un nom anglophone affiché japonais) ; nationalité, id et tout le reste identiques à la carrière sans repère.
// La carrière enregistrée puis rouverte garde ces noms.
{
  const fs = require('node:fs'), os = require('node:os');
  const base = sansRepere => {
    if (sansRepere) process.env.CD_NOMS_NATIONALITE = '0'; else delete process.env.CD_NOMS_NATIONALITE;
    const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-noms-base-'));
    try {
      let partie = ouvrir({ dataDir: dossier, testVm: true, hebdomadaire: true });
      const lire = j => JSON.parse(j.bridge.vm.run(`JSON.stringify(S.clubs.flatMap(c => c.players.filter(p => /^(lnr|world):/.test(p.id))
        .map(p => ({ ...p, nation: nativeFacts.origin(p.id), detonne: nativeNomsNationalite.detonne(p.name, nativeFacts.origin(p.id)) }))))`));
      let joueurs;
      try { partie.call('new_career', { mode: 'world-champ', club: CLUB }); joueurs = lire(partie); partie.call('save'); } finally { partie.fermer(); }
      partie = ouvrir({ dataDir: dossier, testVm: true, hebdomadaire: true });
      try { assert.deepEqual(lire(partie).map(p => p.name), joueurs.map(p => p.name), 'noms gardés à la réouverture'); } finally { partie.fermer(); }
      return joueurs;
    } finally {
      delete process.env.CD_NOMS_NATIONALITE;
      fs.rmSync(dossier, { recursive: true, force: true });
    }
  };
  const avant = base(true), apres = base(false);
  assert.equal(apres.length, avant.length);
  assert.ok(avant.filter(p => p.detonne).length >= 20, 'noms qui détonnent dans la base (ex. anglophones affichés japonais)');
  assert.deepEqual(apres.filter(p => p.detonne).map(p => p.name + ' ' + p.nation), [], 'plus aucun nom qui détonne');
  const renommes = apres.filter((p, i) => p.name !== avant[i].name);
  assert.deepEqual(renommes.map(p => p.id), avant.filter(p => p.detonne).map(p => p.id), 'seuls les noms qui détonnaient changent');
  apres.forEach((p, i) => { const { name: a, ...resteApres } = p, { name: b, detonne: d1, ...resteAvant } = avant[i]; delete resteApres.detonne; assert.deepEqual(resteApres, resteAvant, 'joueur ' + p.id + ' identique hors du nom'); });
  assert.equal(new Set(apres.map(p => p.name)).size, apres.length, 'aucun nom en double');
  console.log('Joueurs de la base :', renommes.length, 'noms qui détonnaient remplacés, le reste identique.');
}
