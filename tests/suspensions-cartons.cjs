'use strict';
// Suspensions après carton (native/engine/suspensions.cjs), carrière Monde : barème, cumul, deux jaunes, rouge en direct
// délégué, adversaires, sélections, courrier, purge, carrières sans la marque inchangées.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const q = JSON.stringify;
const ouvrir = options => M.ouvrir({ testVm: true, hebdomadaire: true, ...options });
const lire = (run, expression) => JSON.parse(run(`JSON.stringify(${expression})`));
const monde = jeu => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, detailedLeagues: [] }));
const empreinte = run => lire(run, `S.history.map(r=>[r.fixtureId,r.score,r.tries])`);

test('Carrière sans la marque : aucun état ; avec la marque : mêmes résultats la première semaine', () => {
  const sans = ouvrir(), avec = ouvrir({ suspensionsCartons: true });
  try {
    const parties = [sans, avec].map(jeu => {
      let m = monde(jeu);
      m = M.jouer(jeu, m, 1);
      return jeu.bridge.vm.run;
    });
    assert.equal(parties[0]('S.suspensionsCartons'), undefined);
    assert.equal(parties[0]('S.clubs.reduce((n,c)=>n+c.players.filter(p=>p.suspension>0).length,0)'), 0);
    assert.equal(parties[1]('S.suspensionsCartons.version'), 1);
    assert.deepEqual(empreinte(parties[1]), empreinte(parties[0]), 'les tirages disciplinaires ne décalent rien');
    const suspendus = parties[1]('S.clubs.filter(c=>c.id!==S.club).reduce((n,c)=>n+c.players.filter(p=>p.suspension>0).length,0)');
    assert.ok(suspendus > 0, 'des adversaires sont suspendus après la journée');
    // Championnat du manager joué au moteur complet : ses cartons entrent aussi dans le cumul des adversaires.
    const avertis = parties[1](`S.worldMode.leagues.elite.members.filter(i=>i!==S.club&&S.clubs[i].players.some(p=>S.suspensionsCartons.jaunes[p.id])).length`);
    assert.ok(avertis > 0, 'adversaires avertis au moteur complet');
  } finally { sans.fermer(); avec.fermer(); }
});

test('Match délégué : rouge en commission, deux jaunes, courrier, indisponibilité et purge', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    let m = M.jusquAuMatch(jeu, monde(jeu));
    m = M.jouerLeMatch(jeu, m, { delegue: false });
    const side = run('S.live.userSide');
    // Deux joueurs du manager sur le terrain : l'un expulsé, l'autre averti deux fois.
    const [rouge, double] = lire(run, `S.live.sheets[${side}].on.slice(10,12)`);
    run(`giveMatchCard(S.live,${side},${q(rouge)},'red')`);
    run(`giveMatchCard(S.live,${side},${q(double)},'yellow');S.live.minute+=11;giveMatchCard(S.live,${side},${q(double)},'yellow')`);
    run(`S.live.minute-=11`);
    assert.equal(run(`player(${q(rouge)}).suspension??0`), 0, 'rien avant la commission');
    m = jeu.call('delegate');
    m = jeu.regler(jeu.call('finish_round'));
    const semaines = run(`player(${q(rouge)}).suspension`);
    assert.ok(semaines >= 1 && semaines <= 10, 'rouge : ' + semaines);
    assert.equal(run(`player(${q(double)}).suspension`), 1, 'deux jaunes : un match, non purgé par ce match');
    const courriers = lire(run, `S.manager.inbox.filter(x=>/suspen/.test(x.title)).map(x=>x.title+' | '+x.body)`);
    assert.ok(courriers.some(t => t.includes(run(`player(${q(rouge)}).name`)) && /Commission de discipline/.test(t)), courriers.join('\n'));
    assert.ok(courriers.some(t => t.includes(run(`player(${q(double)}).name`)) && /Deux cartons jaunes/.test(t)), courriers.join('\n'));
    const ligne = m.squad.find(p => p.id === rouge);
    assert.equal(ligne.suspension, semaines, 'Effectif : matchs restants visibles');
    assert.equal(run(`[...S.lineup,...S.reserves].includes(${q(rouge)})`), false, 'retiré de la feuille');
    M.jouer(jeu, m, 1);
    assert.equal(run(`player(${q(double)}).suspension`), 0, 'purgé au match officiel suivant');
  } finally { jeu.fermer(); }
});

test('Barème, cumul par compétition, sélections et absence de hasard consommé', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    // Semaine d'un match de championnat du club : la suspension de cumul peut commencer.
    M.jusquAuMatch(jeu, monde(jeu));
    assert.equal(run('CDWorldCareer.userFixture(S).phase'), 'league');
    const graine = run('nativeRandomPeek()');
    const commissions = lire(run, `Array.from({length:2000},(_,i)=>CDDiscipline.commission('c'+i,0))`);
    for (const c of commissions) {
      assert.ok(c.semaines >= Math.ceil(c.entree / 2) && c.semaines <= c.entree, 'réduction au plus de moitié');
      assert.ok(!c.tete || c.degre !== 'inferieur', 'contact à la tête : au moins moyen');
    }
    assert.deepEqual([...new Set(commissions.map(c => c.entree))].sort((a, b) => a - b), [2, 6, 10]);
    assert.ok(lire(run, `CDDiscipline.commission('c1',2)`).majoration === 2, 'récidive majorée');

    const id = run('club().players.find(p=>!p.suspension).id');
    const joueur = `player(${q(id)})`;
    const jaune = compteur => run(`CDDiscipline.appliquer(S,[{id:${q(id)},type:'jaune'}],{cle:'t',compteur:${q(compteur)}})`);
    jaune('coupe'); jaune('championnat'); jaune('championnat'); jaune(null);
    assert.equal(run(`${joueur}.suspension??0`), 0, 'compétitions séparées, phases finales hors cumul');
    jaune('championnat');
    assert.equal(run(`S.suspensionsCartons.attente[${q(id)}]`), 1, 'cumul de championnat en attente d’un match de saison régulière');
    run(`CDDiscipline.ouvrirSemaine(S)`);
    assert.equal(run(`${joueur}.suspension`), 1);
    assert.equal(run(`S.suspensionsCartons.attente[${q(id)}]??0`), 0);
    jaune('coupe'); jaune('coupe');
    assert.equal(run(`${joueur}.suspension`), 2, 'trois jaunes en coupe');
    run(`${joueur}.suspension=0`);

    // Sélection : mêmes sanctions pour les joueurs de club alignés.
    run(`for(let i=0;i<200;i++)CDDiscipline.selections(S,[{cle:'selection|1|six-2027-'+i+'|FRA',fixtureId:'six-2027-'+i,nation:'FRA',joueurs:[[${q(id)},80]]}])`);
    assert.ok(run(`${joueur}.suspension`) > 0, 'carton en sélection');
    assert.equal(run('nativeRandomPeek()'), graine, 'aucun tirage pris à la carrière');
    run('validateCareer(S)');
  } finally { jeu.fermer(); }
});

test('Feuille « Je fais moi-même » : le suspendu la quitte, une fois remplacé le coup d’envoi part', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    let m = M.jusquAuMatch(jeu, monde(jeu));
    jeu.call('auto_lineup');
    m = jeu.call('set_delegation', { key: 'feuille', mode: 'manuel' });
    const id = m.lineup[11];
    run(`for(let i=0;i<3;i++)CDDiscipline.appliquer(S,[{id:${q(id)},type:'double'}],{cle:'t'+i,compteur:null})`);
    // La séance retire le suspendu : coup d'envoi refusé tant que la place est vide.
    m = jeu.regler(jeu.call('train'));
    assert.equal(m.lineup[11], null, 'place libérée');
    assert.equal(jeu.brut('begin_match').ok, false);
    // Le manager complète les places vides, sans toucher au reste.
    for (let slot = 0; slot < 23; slot++) {
      m = jeu.call('snapshot');
      const feuille = [...m.lineup, ...m.reserves];
      if (feuille[slot]) continue;
      const choix = m.selection.slots[slot].eligibleIds.find(x => !feuille.includes(x));
      assert.notEqual(choix, id);
      jeu.call('set_lineup', { slot, playerId: choix });
    }
    const depart = jeu.brut('begin_match');
    assert.equal(depart.ok, true, 'coup d’envoi : ' + depart.error);
    assert.equal(run(`S.live.sheets.some(s=>[...s.on,...s.bench].includes(${q(id)}))`), false);
  } finally { jeu.fermer(); }
});

test('Feuille confiée au staff : le coup d’envoi part sans le suspendu', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    M.jusquAuMatch(jeu, monde(jeu));
    const m = jeu.call('set_delegation', { key: 'feuille', mode: 'staff' });
    const id = m.lineup[11];
    run(`CDDiscipline.appliquer(S,[{id:${q(id)},type:'double'}],{cle:'t',compteur:null})`);
    const depart = jeu.brut('begin_match');
    assert.equal(depart.ok, true, 'coup d’envoi : ' + depart.error);
    assert.equal(run(`S.live.sheets.some(s=>[...s.on,...s.bench].includes(${q(id)}))`), false);
  } finally { jeu.fermer(); }
});

test('Club sans championnat : suspension et cumul ne restent pas bloqués', () => {
  const jeu = ouvrir({ suspensionsCartons: true });
  const { run } = jeu.bridge.vm;
  try {
    monde(jeu);
    const ci = run(`S.clubs.findIndex((c,i)=>!Object.values(S.worldMode.leagues).some(l=>l.members.includes(i)))`);
    assert.ok(ci >= 0);
    const id = run(`S.clubs[${ci}].players.find(p=>!p.injury&&!p.suspension&&!CDWorldCareer.clubReleaseOn(S,p.id)).id`);
    const joueur = `S.clubs[${ci}].players.find(p=>p.id===${q(id)})`;
    run(`S.suspensionsCartons.attente[${q(id)}]=1`);
    run('CDDiscipline.ouvrirSemaine(S)');
    assert.equal(run(`${joueur}.suspension`), 1, 'cumul posé');
    // Semaine suivante sans rencontre du club : purgée.
    run(`S.round=1+Array.from({length:39},(_,w)=>w).find(w=>!S.worldMode.fixtures.some(f=>f.week===w&&(f.homeId===${ci}||f.awayId===${ci})))`);
    run('CDDiscipline.ouvrirSemaine(S)');
    assert.equal(run(`${joueur}.suspension`), 0);
  } finally { jeu.fermer(); }
});
