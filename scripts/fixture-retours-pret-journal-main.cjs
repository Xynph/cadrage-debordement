'use strict';
// Fixture de tests/marche-ia-retours-pret-journal-main.cjs : profil et journal écrits par le VRAI moteur de main, état continu
// relevé dans main. Usage, depuis le dépôt de la PR :
//   git archive 4984663c5 native dist data world-data tests | tar -x -C <dossier>
//   node scripts/fixture-retours-pret-journal-main.cjs <dossier> tests/fixtures/retours-pret-journal-main-4984663c5.json.br
// Carrière Monde du club 102 (graine 4242) menée en fin de saison par des résultats fixés, prêts de jeunes au plafond
// posés entre clubs gérés (prêteurs à 9 € de leur plafond, hôtes sans marge), sauvegarde complète, puis « Saison
// suivante » (sauvegarde complète), puis semaines sans match jouées par la commande publique : lignes vMarche 1.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');

const racine = path.resolve(process.argv[2]), sortie = process.argv[3] && path.resolve(process.argv[3]);
const M = require(path.join(racine, 'tests', 'helpers', 'carriere-monde.cjs'));
const { avancerCalendrier } = require(path.join(racine, 'tests', 'helpers', 'fin-saison-monde.cjs'));
const { FILE } = require(path.join(racine, 'native', 'engine', 'action-journal.cjs'));
const OPTIONS = { journal: true, savePolicy: 'mois', testVm: true, leanModel: true, dailyCalendar: false,
  mandatoryPress: false, internationalCareer: false, seed: 4242, now: 1794315600000 };
const LIRE = `JSON.stringify({ cash: S.clubs.map(c => c.cash), effectifs: S.clubs.map(c => c.players.map(p => p.id + ':' + p.salary + ':' + p.contractEnd)),
  prets: S.clubDirections.loans, libres: S.economy.freeAgents.map(p => p.id), tally: S.clubDirections.tally, saison: S.season })`;

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-retourspret-fixture-'));
const profil = path.join(dataDir, 'PrototypeGodot');
const jeu = M.ouvrir({ dataDir, ...OPTIONS });
try {
  M.creer(jeu, 102);
  avancerCalendrier(jeu.bridge.vm.run, 46);
  // Prêts au plafond : chaque prêteur est à 9 € de son plafond hors prêts, chaque hôte n'a de place que pour un prêt.
  jeu.bridge.vm.run(`{
    const ids = S.worldMode.leagues.elite.members.filter(id => id !== S.club).sort((x, y) => x - y).slice(0, 6);
    const [l1, l2, l3, h1, h2, h3] = ids.map(id => S.clubs[id]);
    S.clubDirections.loans = S.clubDirections.loans.filter(l => !ids.includes(l.from) && !ids.includes(l.to));
    const hors = c => c.players.filter(p => ![0, 1, 2].some(s => naturalSlot(p, s))).sort((x, y) => x.id.localeCompare(y.id));
    const preter = (p, home, host, salaire) => {
      Object.assign(p, { salary: salaire, age: 21, contractEnd: S.season + 2 });
      home.players = home.players.filter(q => q !== p); host.players.push(p);
      S.clubDirections.loans.push({ playerId: p.id, from: home.id, to: host.id, until: S.season });
    };
    preter(hors(l1)[0], l1, h1, 12000); preter(hors(l2)[0], l2, h1, 4000); preter(hors(l2)[1], l2, h2, 16000);
    preter(hors(l3)[0], l3, h3, 9000); preter(hors(l3)[1], l3, h2, 7000);
    const masse = (c, total) => c.players.forEach((p, i, tous) => { p.salary = Math.floor(total / tous.length) + Number(i < total % tous.length); });
    for (const [c, marge] of [[l1, 9], [l2, 5009], [l3, 9]]) { const cap = aiRosterLeagueCap(c); if (!Number.isFinite(cap)) throw Error("plafond absent " + c.id + " " + cap); masse(c, cap - marge); }
    validateCareer(S);
  }`);
  jeu.call('save');
  // « Saison suivante » sauvegarde toujours en entier (SYNC_COMMANDS) : les semaines suivantes, jouées par la commande
  // publique, forment le journal (lignes vMarche 1 de main, marché IA des semaines fixes).
  let model = jeu.regler(jeu.call('next_season', { confirmed: true }));
  for (let n = 0; n < 4 && !model.next; n++) model = jeu.regler(jeu.call('finish_round'));
  const donnees = fs.readFileSync(path.join(profil, 'donnees.json'), 'utf8');
  const journal = fs.readFileSync(path.join(profil, FILE), 'utf8');
  const etat = JSON.parse(jeu.bridge.vm.run(LIRE));
  etat.graine = jeu.bridge.vm.seed();
  const lignes = journal.trim().split('\n').filter(Boolean).length;
  console.log('lignes', lignes, 'saison', etat.saison, 'prêts', etat.prets.length, 'libres', etat.libres.length);
  if (sortie) {
    fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ options: OPTIONS, donnees, journal, continue: etat }))));
    console.log('octets', fs.statSync(sortie).size);
  }
} finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
