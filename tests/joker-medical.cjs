'use strict';
// Joker médical du club du manager (native/engine/joker-medical.cjs), carrière Monde et vraies commandes. Les mises en
// situation (blessures, échéance, salaire hors de proportion) sont posées dans la carrière, puis une commande les prend en
// compte : aucun match n'est joué, la suite reste courte. Fin de saison : tests/joker-medical-saison.cjs.
const assert = require('node:assert/strict');
const { monter } = require('./helpers/joker-medical.cjs');

const j = monter();
// La vraie discussion de contrat : affaire marquée `joker`, montants libres, signature par les règles du joker.
const envoyer = (nom, payload) => { const r = j.jeu.brut(nom, payload); assert.equal(r.ok, true, nom + ' : ' + r.error); return r.model.meta; };
function discussion(pilier, pl) {
  const base = { playerId: pilier.playerId, joker: pl.id };
  const avant = j.run('JSON.stringify(S.affairesTransferts||null)');
  const d = envoyer('affaire_devis_contrat', { ...base, salaire: pilier.salaire }).devis;
  assert.equal(j.run('JSON.stringify(S.affairesTransferts||null)'), avant, 'devis : lecture seule');
  assert.deepEqual([d.saisons, d.prime, d.joker.blesseId, d.agent.demande.salaire], [[1], 0, pl.id, pilier.salaire]);
  assert.ok(/^\d{4}-\d{2}-\d{2}$/.test(d.joker.fin) && d.joker.horsPlafond);
  assert.equal(j.jeu.brut('affaire_contrat', { ...base, salaire: pilier.salaire, saisons: 2 }).ok, false, 'durée imposée');
  const cash = j.lire('S.clubs[S.club].cash');
  const a = envoyer('affaire_contrat', { ...base, salaire: pilier.salaire, saisons: 1 }).affaire;
  assert.deepEqual([a.etape, a.statut, a.joker.fin], [4, 'a_traiter', d.joker.fin]);
  const fin = envoyer('affaire_signer', { id: a.id }).affaire;
  assert.equal(fin.statut, 'conclu');
  assert.ok(j.joueur(pilier.playerId), 'arrivé tout de suite');
  assert.equal(j.lire('S.clubs[S.club].cash'), cash, 'aucune prime');
  j.commande();
  assert.equal(j.vue().contrats.find(x => x.playerId === pilier.playerId).fin, d.joker.fin);
}
const { jeu, run, lire, vue, absent, commande, poser, joueur, signer, refus, etape } = j;

try {
  assert.equal(vue().available, true);
  assert.deepEqual(vue().absents, []);
  const [a, b, c, pl] = j.choisis;
  // Absence courte : aucun droit.
  poser(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(a.id)}).injury=6`);
  assert.equal(vue().absents.some(x => x.playerId === a.id), false);
  j.blesserLongtemps();
  for (const p of j.choisis) assert.ok(absent(p.id)?.ouvert, 'droit ouvert pour ' + p.pos);
  assert.equal(absent(pl.id).premiereLigne, true);
  assert.equal(vue().compteur.restants, 2);
  assert.match(vue().dates.limiteContrat, /-04-06$/);
  assert.ok(absent(a.id).retourMinimum >= vue().dates.retourAuPlusTot);

  // Lecture pure.
  const avant = run('JSON.stringify(S)'), une = run("JSON.stringify(nativeSystems.domain('jokerMedical').project())");
  assert.equal(run("JSON.stringify(nativeSystems.domain('jokerMedical').project())"), une);
  assert.equal(run('JSON.stringify(S)'), avant);
  const cands = absent(a.id).candidats;
  const libres = cands.filter(x => x.origine === 'libre'), ailleurs = cands.filter(x => x.origine === 'club');
  assert.ok(libres.length >= 2 && ailleurs.length >= 1, 'candidats libres et sous contrat');
  assert.ok(cands.every(x => lire(`(()=>{const p=[...S.economy.freeAgents,...S.clubs.flatMap(c=>c.players)].find(p=>p.id===${JSON.stringify(x.playerId)});return naturalSlot(p,POS.indexOf(${JSON.stringify(a.pos)}))})()`)), 'candidats au poste du blessé');
  for (const x of cands) {
    assert.equal(typeof x.formeFrance, 'boolean');
    assert.ok(x.salaire > 0 && x.masseApres > 0, 'salaire et masse');
    // Aucune note dans la liste : l'estimation du recruteur s'y ajoute comme ailleurs.
    assert.ok(!['note', 'roleNote', 'overall'].some(k => k in x) && !(x.rating > 0), 'jamais la note exacte');
  }
  etape('candidats');

  // Candidat retenu en sélection : la liste le dit avant de signer.
  const retenu = libres[0].playerId;
  const national = run('JSON.stringify(S.national??null)');
  run(`(()=>{const n=S.national??={},k=n.career??={};(k.appearances??=[]);(k.callups??=[]);const d=CDWorldCareer.calendarToday(S);k.callups.push({nation:'ita',competitionId:'essai',from:d,through:d,playerIds:[${JSON.stringify(retenu)}]});})()`);
  const liste = JSON.parse(run(`JSON.stringify(nativeSystems.domain('jokerMedical').project().absents.find(x=>x.playerId===${JSON.stringify(a.id)}).candidats.map(x=>[x.playerId,x.enSelection||null]))`));
  assert.match(liste.find(x => x[0] === retenu)[1], /^\d{4}-\d{2}-\d{2}$/);
  assert.ok(liste.filter(x => x[0] !== retenu).every(x => x[1] === null));
  run(national === 'null' ? 'delete S.national' : `S.national=JSON.parse(${JSON.stringify(national)})`);

  // Saison finie pour le club : plus de proposition de joker (les lignes de journal d'avant la marque la gardent).
  const boite = run('JSON.stringify(S.clubMail||null)');
  const proposes = ancien => run(`(()=>{globalThis.nativeAncienPetitesGenes=${ancien};S.clubMail=JSON.parse(${JSON.stringify(boite)})??undefined;for(const d of ['2027-07-05','2027-07-06','2027-07-07','2027-07-08','2027-07-09'])nativeSystems.domain('clubMail').recevoir(S,d);delete globalThis.nativeAncienPetitesGenes;return (S.clubMail?.mails||[]).filter(m=>m.type==='joker_medical'&&m.date>='2027-07-01').length;})()`);
  assert.ok(proposes(true) > 0, 'ligne d’avant la marque : comme avant');
  run(boite === 'null' ? 'delete S.clubMail' : `S.clubMail=JSON.parse(${JSON.stringify(boite)})`);

  // Courrier du médecin, qui mène à l'onglet Joker (boîte relevée comme un jour de calendrier).
  run("(()=>{const m=nativeSystems.domain('clubMail');for(const d of ['2026-08-14','2026-08-15','2026-08-16','2026-08-17'])m.recevoir(S,d);})()");
  commande();
  const lettre = j.modele().clubLife.clubMail.mails.find(m => m.type === 'joker_medical');
  assert.ok(lettre, 'courrier du médecin');
  assert.equal(lettre.ecran, 'joker');
  assert.ok(j.choisis.some(p => p.id === lettre.joueur));
  etape('courrier');

  // Plafond : verrouillé et refusé.
  const star = j.reserve, salaire = joueur(star.id).salary;
  const payer = n => poser(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(star.id)}).salary=${n}`);
  payer(Math.min(100000, salaire + 90000));
  assert.ok(absent(a.id).candidats.every(x => x.verrou === 'plafond'));
  refus('joker_signer', { playerId: libres[0].playerId, blesseId: a.id, salary: libres[0].salaire }, /Plafond/);
  payer(salaire);

  // Le joueur refuse un salaire trop bas ; accepte le salaire demandé ; arrive tout de suite.
  const premier = absent(a.id).candidats.find(x => x.origine === 'libre' && !x.verrou);
  if (premier.salaire > lire('budgetPlancherHebdo()')) assert.equal(signer(premier, a.id, premier.salaire - 1), false);
  assert.equal(signer(premier, a.id), true);
  assert.equal(vue().compteur.utilises, 1);
  assert.equal(absent(a.id).joker.playerId, premier.playerId);
  assert.equal(lire(`S.economy.freeAgents.some(p=>p.id===${JSON.stringify(premier.playerId)})`), false);
  refus('joker_signer', { playerId: libres[1].playerId, blesseId: a.id, salary: libres[1].salaire }, /déjà été engagé/);
  refus('sale_list', { playerId: premier.playerId, listed: true, confirmed: true }, /./);
  refus('extend_contract', { playerId: premier.playerId, salary: premier.salaire, years: 2, confirmed: true }, /joker médical/);
  // Le blessé ne revient pas avant le retour minimum.
  poser(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(a.id)}).injury=1`);
  assert.ok(joueur(a.id).injury > 5);
  etape('joueur libre');

  // Joueur sous contrat ailleurs : son club peut refuser ; sinon il arrive immédiatement.
  const { garde, preteur } = j.sousContrat(b);
  assert.equal(lire(`S.jokerMedical.refus[${JSON.stringify(garde.playerId)}]===S.season`), true);
  assert.equal(lire(`S.clubs[${garde.club}].players.some(p=>p.id===${JSON.stringify(garde.playerId)})`), true);
  assert.equal(lire(`S.clubs[${preteur.club}].players.some(p=>p.id===${JSON.stringify(preteur.playerId)})`), false);
  etape('joueur sous contrat');

  // Deux jokers par saison ; la première ligne reste ouverte.
  assert.equal(vue().compteur.restants, 0);
  refus('joker_signer', { playerId: libres[1].playerId, blesseId: c.id, salary: 12000 }, /deux jokers/);
  refus('joker_dossier', { blesseId: c.id }, /deux jokers/);
  assert.equal(absent(c.id).ouvert, false);
  // Blessé en sélection : le joker reste hors plafond.
  poser(`S.jokerMedical.absences[${JSON.stringify(pl.id)}].selection=true`);
  const pilier = absent(pl.id).candidats.find(x => x.origine === 'libre' && !x.verrou);
  assert.ok(pilier && pilier.horsPlafond, 'hors plafond proposé');
  discussion(pilier, pl);
  assert.equal(vue().compteur.premiereLigne, 1);
  assert.equal(run('jokerMedicalHorsPlafondHebdo(S.club)'), pilier.salaire);
  assert.equal(vue().masse, lire('S.clubs[S.club].players.reduce((n,p)=>n+p.salary,0)') * 52 - pilier.salaire * 52);
  // La jauge de la barre ne compte pas non plus le joker hors plafond.
  const jauges = j.modele().clubLife.jauges;
  if (jauges?.seasons[0].wageBill !== undefined) assert.equal(jauges.seasons[0].wageBill, vue().masse);
  etape('première ligne');

  // Échéance : le joker libre redevient libre.
  poser(`S.jokerMedical.contrats.find(x=>x.playerId===${JSON.stringify(premier.playerId)}).fin=S.jokerMedical.contrats[0].signe`);
  assert.equal(joueur(premier.playerId), null);
  assert.equal(lire(`S.economy.freeAgents.some(p=>p.id===${JSON.stringify(premier.playerId)}&&p.contractEnd===null)`), true);
  assert.equal(vue().contrats.find(x => x.playerId === premier.playerId).motif, 'echeance');
  etape('échéance');

  // Ancienne carrière (sans le marqueur) : rien dans la sauvegarde ni dans le modèle, commande refusée.
  const ancien = monter({ jokerMedical: false });
  try {
    assert.equal(ancien.run('S.jokerMedical===undefined'), true);
    assert.equal('jokerMedical' in ancien.modele().clubLife, false);
    assert.equal(ancien.jeu.brut('joker_signer', { playerId: 'x', blesseId: 'y', salary: 2000 }).ok, false);
  } finally { ancien.jeu.fermer(); }
  etape('ancienne carrière');
  console.log('PASS joker médical');
} finally { jeu.fermer(); }
