'use strict';
// Promesses publiques déjà annoncées, carrière Monde (world-champ). Depuis le 29/11/2026 la conférence de presse n'existe
// plus : aucune promesse ne s'annonce, mais celles d'anciennes sauvegardes restent suivies et soldées. Chaque cas part
// donc d'une promesse « déjà annoncée » posée dans l'état de la carrière (même forme que l'ancienne annonce) et garde les
// contrôles sur ce qui existe encore : verdict (tenue / non tenue) avec effets sur supporters, direction et crédibilité
// (réputation du manager), articulation avec l'objectif de classement du conseil (verdict pour moitié), sauvegarde et
// validateur. La saison complète (rappels, verdicts aux vraies échéances) : tests/presse-promesses-saison.cjs.
const assert = require('node:assert/strict');
const { test, after } = require('node:test');
const H = require('./monde-harness.cjs');

// Une carrière neuve par cas (new_career du worker) : le worker garde la main sur l'état entre les commandes.
const h = H.context(827381, { club: null, console: false });
after(() => h.close());
const nouvelle = (club = 0) => h.start(club);
// Projection lue dans la VM : l'avance rapide du harnais ne passe pas par le worker (dont l'instantané est mis en cache).
const modele = () => ({ clubLife: JSON.parse(h.run('JSON.stringify(nativeSystems.project())')) });
const etat = () => h.state();
const promesses = () => etat().pressPromises;
const messages = () => etat().manager.inbox.map(m => m.title);

// Promesses déjà annoncées (ancienne sauvegarde) : forme de l'ancienne annonce, sans conférence.
const ANNONCE = { modeste: { fanTrust: -2, mediaTrust: 0, boardPressure: -1, trust: -2 }, realiste: { fanTrust: 2, mediaTrust: 1, boardPressure: 0, trust: 1 },
  ambitieux: { fanTrust: 4, mediaTrust: 1, boardPressure: 3, trust: 0 }, irrealiste: { fanTrust: 3, mediaTrust: -3, boardPressure: 6, trust: -3 } };
function annoncees(specs, board = null) {
  return h.run(`(()=>{
   const leagueId=CDWorldCareer.leagueId(S),size=CDWorldCareer.ranked(S,leagueId).length,ANNONCE=${JSON.stringify(ANNONCE)};
   const base=r=>({season:S.season,week:S.round,club:S.club,leagueId,expected:5,size,board:${JSON.stringify(board)},status:'pending',announce:ANNONCE[r],verdict:null,result:null,reminders:[],youthIds:[]});
   S.pressPromises={version:1,credibility:50,refusals:[],promises:${JSON.stringify(specs)}.map(p=>({id:'promesse:'+S.season+':'+S.club+':'+p.kind,kind:p.kind,target:p.target,label:p.label,realism:p.realism,...base(p.realism)}))};
   S.pressRelations=S.pressRelations||CDPressRelations.create('club-'+S.club);
   validateCareer(S);return true;})()`);
}

test('promesse tenue : supporters, direction et crédibilité (réputation du manager) progressent', () => {
  nouvelle();
  const reputation = h.run('managerMobilityProfile()');
  annoncees([{ kind: 'youth', target: 3, label: 'Lancer 3 jeunes du centre en équipe première', realism: 'realiste' }]);
  const actives = modele().clubLife.pressPromises.active;
  assert.equal(actives.length, 1);
  assert.equal(actives[0].label, 'Lancer 3 jeunes du centre en équipe première');
  // Trois jeunes du centre signent pro : le suivi les relève à la journée suivante.
  for (const id of JSON.parse(h.run('JSON.stringify(S.development.academy.filter(p=>p.age>=18).slice(0,3).map(p=>p.id))'))) assert.equal(h.run('promoteYouth(' + JSON.stringify(id) + ')'), true);
  h.week(1);
  assert.equal(promesses().promises[0].youthIds.length, 3, 'jeunes lancés relevés pendant la saison');
  assert.match(modele().clubLife.pressPromises.active[0].progress.label, /3 \/ 3 jeunes lancés/);
  const jauges = { fan: etat().pressRelations.fanTrust, trust: etat().trust };
  assert.equal(h.run('nativeSystems.domain("pressPromises").settleSeason(S)'), 1);
  const p = promesses().promises[0];
  assert.equal(p.status, 'kept');
  assert.deepEqual(p.result.value, 3);
  assert.equal(p.verdict.credibility, 5);
  assert.equal(etat().pressRelations.fanTrust - jauges.fan, p.verdict.fanTrust);
  assert.ok(p.verdict.fanTrust > 0 && p.verdict.trust > 0 && p.verdict.boardPressure < 0);
  assert.equal(etat().trust - jauges.trust, p.verdict.trust);
  assert.equal(promesses().credibility, 55);
  assert.equal(h.run('managerMobilityProfile()'), Math.min(100, reputation + 1), 'crédibilité +5 : réputation +1');
  assert.ok(messages().includes('Promesse tenue : Lancer 3 jeunes du centre en équipe première'));
  h.run('validateCareer(S)');
});

test('promesse irréaliste : la promesse ratée coûte cher', () => {
  h.start(110);
  annoncees([{ kind: 'rank', target: 1, label: 'Finir à la 1re place', realism: 'irrealiste' }, { kind: 'home_wins', target: 22, label: 'Gagner 22 matchs à domicile en championnat', realism: 'irrealiste' }]);
  assert.equal(modele().clubLife.pressPromises.active.length, 2);
  // Une journée jouée : 22 victoires à domicile sont hors de portée.
  h.toMatch().week(1);
  const credibilite = promesses().credibility, jauges = { fan: etat().pressRelations.fanTrust, trust: etat().trust };
  h.run('nativeSystems.domain("pressPromises").settleSeason(S)');
  const p = promesses().promises.find(x => x.kind === 'home_wins');
  assert.equal(p.status, 'broken', 'objectif hors de portée après une journée');
  const autre = promesses().promises.find(x => x.kind !== 'home_wins');
  const effet = k => p.verdict[k] + (autre.verdict ? autre.verdict[k] : 0);
  assert.ok(p.verdict.fanTrust < 0 && p.verdict.trust < 0 && p.verdict.boardPressure > 0 && p.verdict.credibility < 0);
  assert.equal(promesses().credibility, credibilite + effet('credibility'));
  assert.equal(etat().pressRelations.fanTrust - jauges.fan, effet('fanTrust'));
  assert.equal(etat().trust - jauges.trust, effet('trust'));
  assert.ok(messages().some(t => t.startsWith('Promesse non tenue')));
  assert.ok(messages().includes('Gabi : après la promesse manquée'), 'Gabi commente');
  assert.ok(modele().clubLife.pressPromises.settled.some(x => x.kind === 'home_wins' && x.progress.label === 'Non tenue'));
  h.run('validateCareer(S)');
});

test('objectif du conseil : le verdict ne compte que pour moitié, sans créer d’objectif en double', () => {
  nouvelle();
  // Le président fixe déjà un objectif de classement au départ (tout club joué) : on s'appuie dessus.
  const cible = etat().nativeBoardCalendar.objectives.find(o => o.type === 'rank').target;
  assert.equal(cible, 1, 'objectif de départ du président : le titre pour ce club');
  const objectifs = etat().nativeBoardCalendar.objectives.length;
  annoncees([{ kind: 'rank', target: 4, label: 'Finir dans le top 4', realism: 'realiste' }], cible);
  assert.equal(etat().nativeBoardCalendar.objectives.length, objectifs, 'aucun objectif du conseil créé');
  assert.equal(promesses().promises[0].board, cible, 'objectif du conseil mémorisé');
  // Le verdict ne compte que pour moitié auprès du conseil, qui juge déjà son propre objectif.
  h.toMatch().week(1); // une journée jouée : le classement existe
  const trust = etat().trust;
  h.run('nativeSystems.domain("pressPromises").settleSeason(S)');
  const p = promesses().promises[0];
  const plein = (p.status === 'kept' ? { modeste: 1, realiste: 3, ambitieux: 5, irrealiste: 6 } : { modeste: -6, realiste: -4, ambitieux: -3, irrealiste: -5 })[p.realism];
  assert.ok(['kept', 'broken'].includes(p.status));
  assert.equal(p.verdict.trust, Math.max(-trust, Math.min(100 - trust, Math.round(plein * 0.5))));
  assert.equal(etat().nativeBoardCalendar.objectives.length, objectifs, 'le verdict ne crée aucun objectif du conseil');
});

test('sauvegarde, rechargement et validateur', () => {
  nouvelle();
  annoncees([{ kind: 'home_wins', target: 11, label: 'Gagner 11 matchs à domicile en championnat', realism: 'ambitieux' }]);
  h.run('pendingSave=parseSaveDocument(JSON.stringify(createSaveDocument()));if(!confirmSaveImport())throw Error("import");validateCareer(S)');
  const p = promesses();
  assert.equal(p.promises.length, 1);
  assert.equal(p.promises[0].id, 'promesse:1:0:home_wins');
  assert.equal(p.promises[0].target, 11);
  assert.equal(modele().clubLife.pressPromises.active[0].kind, 'home_wins', 'promesse suivie après rechargement');
  const rejette = (mutation, motif) => {
    const cp = h.checkpoint();
    try { assert.throws(() => h.run(mutation + ';validateCareer(S)'), motif); } finally { h.restore(cp); }
  };
  rejette('S.pressPromises.promises[0].kind="titre"', /promesse invalide/);
  rejette('S.pressPromises.promises[0].target=0', /objectif chiffré invalide/);
  rejette('S.pressPromises.promises[0].verdict={fanTrust:1,mediaTrust:1,boardPressure:1,trust:1,credibility:1}', /verdict de promesse invalide/);
  rejette('S.pressPromises.promises.push(JSON.parse(JSON.stringify(S.pressPromises.promises[0])))', /identifiant de promesse invalide ou répété/);
  rejette('S.pressPromises.credibility=101', /schéma invalide/);
  rejette('S.pressPromises.promises[0].espion=1', /schéma inconnu/);
  rejette('S.pressPromises.refusals.push({season:1,week:0,club:0},{season:1,week:1,club:0})', /refus répété/);
  rejette('S.pressPromises.promises[0].reminders=["demain"]', /rappels invalides/);
});
