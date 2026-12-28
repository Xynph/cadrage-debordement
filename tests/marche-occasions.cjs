'use strict';
// Occasions de marché (marque `occasionsMarche`, affaires-transferts.json libre.occasions) : certaines saisons, à une date
// tirée de la carrière, un bon joueur pour notre niveau est libre et nous écoute quelques semaines, même dans un petit club.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-occasions-'));
const options = { seed: 7, testVm: true, hebdomadaire: true, journal: true, deferredCommits: true, savePolicy: 'mois', dataDir };
let jeu = ouvrir({ ...options, occasionsMarche: true });
const lire = s => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${s})`));
try {
  creer(jeu, 104); // le club le plus faible : la règle des vedettes lui ferme tous les bons joueurs
  const graine = lire('S.occasions.graine');
  assert.equal(typeof graine, 'number', 'tirage lié à la carrière');

  // Rareté : environ une saison sur deux, à des dates et des genres qui changent.
  const tirages = lire(`Array.from({length:200},(_,n)=>aiRosterOccasionTirage(${graine},n+1,aiRosterJour(),nativeAffairesReglages.libre.occasions)).filter(Boolean)`);
  assert.ok(tirages.length > 80 && tirages.length < 140, 'une saison sur deux environ : ' + tirages.length);
  assert.ok(new Set(tirages.map(t => t.date.slice(5, 7))).size >= 5, 'des mois différents');
  assert.ok(tirages.some(t => t.rupture) && tirages.some(t => !t.rupture), 'deux genres');

  // Carrière rouverte avant tout essai : même graine.
  jeu.fermer();
  jeu = ouvrir({ ...options, occasionsMarche: true });
  assert.equal(lire('S.occasions.graine'), graine, 'rejouée à l’identique');

  // On se place à la date d'une occasion (sans simuler les semaines) : une graine dont la première saison en a une.
  const g = lire(`Array.from({length:40},(_,n)=>n).find(n=>aiRosterOccasionTirage(n,1,aiRosterJour(),nativeAffairesReglages.libre.occasions))`);
  const tirage = lire(`aiRosterOccasionTirage(${g},1,aiRosterJour(),nativeAffairesReglages.libre.occasions)`);
  jeu.bridge.vm.run(`S.occasions.graine=${g}`);
  jeu.bridge.vm.run(`aiRosterJour=()=>'${tirage.date.slice(0, 4) - (tirage.date.slice(5, 7) >= '07' ? 0 : 1)}-08-01'`);
  assert.equal(lire('aiRosterOccasionObserver()'), null, 'avant la date : rien');
  jeu.bridge.vm.run(`aiRosterJour=()=>'${tirage.date}'`);
  const joueur = lire('aiRosterOccasionObserver()');
  assert.ok(joueur, 'un joueur se libère');
  assert.equal(lire('aiRosterOccasionObserver()'), null, 'une seule par saison');
  const vue = lire(`(()=>{const p=[...S.market,...S.economy.freeAgents].find(x=>x.id==='${joueur.id}');const troisieme=aiRosterOccasionSalaire();
    const occ={libre:!S.clubs.some(c=>c.players.some(q=>q.id===p.id)),refus:vedetteRefus(p),demande:salaryDemandBreakdown(p,'recruit').asked,troisieme,
      vivier:aiRosterValeurVivier().some(q=>q.id===p.id),courrier:S.manager.inbox[0],reception:(m=>[m.messages[0],m.corpsActualites[0]])(nativeModel()),note:p.rating,
      xv:S.clubs[S.club].players.map(q=>q.rating).sort((a,b)=>b-a).slice(0,15).reduce((n,v)=>n+v,0)/15};
    const fin=S.occasions.fin;aiRosterJour=()=>'2999-01-01';occ.apres={refus:vedetteRefus(p),active:aiRosterOccasion(p),vivier:aiRosterValeurVivier().some(q=>q.id===p.id)};
    aiRosterJour=()=>'${tirage.date}';occ.fin=fin;return occ;})()`);
  assert.ok(vue.libre, 'il est libre');
  assert.ok(vue.note > vue.xv, 'meilleur que notre XV : ' + vue.note + ' / ' + vue.xv);
  assert.equal(vue.refus, '', 'la taille du club ne le rebute pas');
  assert.ok(vue.demande <= vue.troisieme, 'demande à notre portée : ' + vue.demande + ' / ' + vue.troisieme);
  assert.equal(vue.vivier, false, 'les clubs gérés le laissent');
  assert.match(vue.courrier.title, new RegExp(joueur.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')), 'courrier');
  assert.deepEqual(vue.reception, [vue.courrier.title, vue.courrier.body], 'visible en Réception');
  assert.deepEqual([vue.apres.active, vue.apres.vivier], [false, true], 'ensuite, les règles ordinaires reviennent');

  // Il signe par les commandes ordinaires, avec la caisse d'un petit club.
  const offre = lire(`(()=>{const p=talkPlayer('${joueur.id}','recruit');return {playerId:p.id,salaire:reservationWage(p,'recruit',2),saisons:2,prime:contractFee(p,'recruit')}})()`);
  const { affaire } = jeu.call('affaire_contrat', offre).meta;
  assert.equal(affaire.etape, 4, 'l’agent accepte');
  jeu.call('affaire_signer', { id: affaire.id });
  assert.ok(lire(`club().players.some(p=>p.id==='${joueur.id}')`), 'il a signé');

  // Sans la marque : jamais d'occasion.
  jeu.fermer();
  fs.rmSync(dataDir, { recursive: true, force: true });
  jeu = ouvrir(options);
  creer(jeu, 104);
  assert.equal(lire('S.occasions??null'), null, 'sans la marque : rien');
  jeu.bridge.vm.run(`aiRosterJour=()=>'${tirage.date}'`);
  assert.equal(lire('aiRosterOccasionObserver()'), null);
} finally {
  jeu.fermer();
  fs.rmSync(dataDir, { recursive: true, force: true });
}
