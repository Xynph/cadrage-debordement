'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { context } = require('./monde-harness.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const q = JSON.stringify;
const fixture = 'CDWorldCareer.userFixture(S)';
const joue = id => `f.homeId===${id}||f.awayId===${id}`;
const pro = (clubId, id) => `S.clubs[${clubId}].players.find(p=>p.id===${q(id)})`;
const resultat = id => `S.history.filter(r=>r.fixtureId===${q(id)}).length`;

test('Monde : 2 → 1 → 0, blessure, IA détaillée, reprise, sauvegarde et import', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-suspendu-purge-'));
  const dossier = path.join(dataDir, 'PrototypeGodot');
  fs.mkdirSync(dossier);
  const ancienne = path.join(__dirname, 'fixtures', 'monde-champ-102-main-690a7ced4.json.gz');
  fs.writeFileSync(path.join(dossier, 'donnees.json'), zlib.gunzipSync(fs.readFileSync(ancienne)));
  const ouvrir = () => M.ouvrir({ dataDir, testVm: true, mandatoryPress: false, internationalCareer: false });
  let jeu = ouvrir();
  const run = code => jeu.bridge.vm.run(code);
  const rouvrir = () => { jeu.fermer(); jeu = ouvrir(); return jeu.call('snapshot'); };
  try {
    let m = M.jusquAuMatch(jeu, jeu.call('snapshot'));
    assert.equal(run('CDWorldCareer.edition(S).mode'), 'world-champ');
    assert.equal(m.club.id, 102, 'la carrière de main est lisible');
    m = jeu.call('auto_lineup');
    const titulaire = `player(${q(m.lineup[0])})`;
    const premier = run(`${fixture}.id`);
    const adversaire = run(`${fixture}.homeId===S.club?${fixture}.awayId:${fixture}.homeId`);
    const ia = pro(adversaire, run(`S.clubs[${adversaire}].players.find(p=>!p.injury).id`));
    const blesse = pro(adversaire, run(`S.clubs[${adversaire}].players.filter(p=>!p.injury)[1].id`));
    assert.equal(run(`${titulaire}.injury`), 0);
    run(`${titulaire}.suspension=2; ${blesse}.suspension=1; ${blesse}.injury=2; ${ia}.suspension=1;`);
    jeu.call('save');
    m = rouvrir();
    assert.equal(run(`${titulaire}.suspension`), 2, 'ancienne partie avec reliquat au rechargement');
    assert.ok(!m.selection.slots[0].eligibleIds.includes(run(`${titulaire}.id`)));

    m = M.jouerLeMatch(jeu, m, { delegue: false });
    assert.ok(m.live && !m.live.finished);
    assert.equal(run(resultat(premier)), 0);
    assert.equal(run(`${titulaire}.suspension`), 2, 'coup d’envoi sans purge');
    m = rouvrir();
    assert.ok(!m.live, 'réouverture avant le coup d’envoi d’un match interrompu');
    assert.equal(run(`${titulaire}.suspension`), 2);

    m = M.jouerLeMatch(jeu, m);
    assert.equal(m.meta.calendarCadence.resultConfirmed, true);
    assert.equal(run(`${blesse}.injury>0`), true, 'toujours blessé à la rencontre');
    assert.match(jeu.brut('finish_round').error, /déjà confirmé/u);
    m = rouvrir();
    assert.equal(m.meta.calendarCadence.resultConfirmed, true, 'résultat confirmé retrouvé sur disque');
    run(`${blesse}.injury=0`); // Rétablissement après le match, avant son inscription au calendrier.
    m = M.jusquALaSemaineSuivante(jeu, m);
    assert.equal(run(resultat(premier)), 1, 'premier résultat officiel enregistré une fois');
    assert.equal(run(`${blesse}.suspension`), 1, 'la blessure empêche la purge');
    const reliquat = run(`${titulaire}.suspension`);
    console.log(`Premier résultat officiel : titulaire 2 → ${reliquat}, blessé 1 → ${run(`${blesse}.suspension`)}`);
    assert.equal(reliquat, 1, 'un match purgé');
    assert.equal(run(`${ia}.suspension`), 0, 'adversaire IA en simulation détaillée');

    jeu.call('save');
    const texte = jeu.call('export').meta.exportText;
    m = rouvrir();
    assert.equal(run(`${titulaire}.suspension`), 1, 'reliquat retrouvé sur disque');
    m = jeu.call('import', { text: texte });
    assert.equal(run(`${titulaire}.suspension`), 1, 'reliquat retrouvé à l’import');
    assert.equal(run(resultat(premier)), 1);
    m = M.jusquAuMatch(jeu, m);
    assert.equal(run(`${titulaire}.suspension`), 1, 'aucune purge avant le deuxième match');
    const second = run(`${fixture}.id`);
    m = M.jouerLeMatch(jeu, m, { delegue: false });
    for (let i = 0; i < 20 && m.live && !m.live.finished; i++) {
      if (m.live.paused) m = jeu.call('pause', { paused: false });
      m = skipMatchTalk(jeu.call('tick', { steps: 120 }), jeu.call);
    }
    assert.equal(run('S.live?.finished'), true, 'fin du deuxième match en direct');
    if (!m.meta.calendarCadence.resultConfirmed) m = skipMatchTalk(jeu.call('finish_round'), jeu.call);
    assert.equal(m.meta.calendarCadence.resultConfirmed, true);
    m = M.jusquALaSemaineSuivante(jeu, m);
    assert.equal(run(resultat(second)), 1);
    assert.equal(run(`${titulaire}.suspension`), 0, 'deuxième match purgé en direct');
    const id = run(`${titulaire}.id`);
    assert.ok(m.selection.slots[0].eligibleIds.includes(id), 'le titulaire redevient éligible');
    assert.equal(jeu.call('set_lineup', { slot: 0, playerId: id }).lineup[0], id, 'le manager peut l’aligner');
    console.log('Reprise et import : 1 conservé, deuxième résultat 1 → 0, titulaire sélectionnable');
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});

test('Monde : libération internationale à la date du match et purge de l’IA rapide', () => {
  const h = context(7, { club: 102, career: { detailedLeagues: [] } });
  try {
    const { run } = h;
    for (let i = 0; i < 10 && !run('CDWorldCareer.fixtures(S).some(f=>CDLeagueDetail.quickFixture(S,f))'); i++) h.week();
    assert.equal(run('CDWorldCareer.fixtures(S).some(f=>CDLeagueDetail.quickFixture(S,f))'), true);
    const cas = JSON.parse(run(`JSON.stringify((()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>CDLeagueDetail.quickFixture(S,f));
      const c=S.clubs[f.homeId], inscrits=CDWorldJapanQuota.activeClub(S,c.id)?CDWorldJapanQuota.registrationIds(S,c):null;
      const [a,b]=c.players.filter(p=>!p.injury&&(!inscrits||inscrits.has(p.id)));
      a.suspension=b.suspension=1;
      S.national={role:{club:true,nation:'FRA'},career:{callups:[{nation:'FRA',from:f.date,through:f.date,playerIds:[a.id]}]}};
      return {fixture:f.id, date:f.date, club:c.id, libere:a.id, apte:b.id};
    })())`));
    assert.equal(run(`!!CDWorldCareer.clubReleaseOn(S,${q(cas.libere)},${q(cas.date)})`), true);
    assert.equal(run(`CDWorldCareer.clubReleaseOn(S,${q(cas.apte)},${q(cas.date)})`), null);
    run('CDWorldCareer.finishWeek()');
    assert.equal(run(resultat(cas.fixture)), 1);
    const libere = pro(cas.club, cas.libere), apte = pro(cas.club, cas.apte);
    console.log(`IA rapide : libéré 1 → ${run(`${libere}.suspension`)}, apte 1 → ${run(`${apte}.suspension`)}`);
    assert.equal(run(`${libere}.suspension`), 1);
    assert.equal(run(`${apte}.suspension`), 0);
    run('delete S.national');
  } finally { h.close(); }
});

test('Monde : transfert, semaine sans match, phases finales et intersaison', () => {
  const h = context(7, { club: 102, career: { detailedLeagues: [] } });
  try {
    const { run } = h;
    h.toMatch();
    const acheteur = run(`S.clubs.find(c=>c.id!==S.club&&!CDWorldJapanQuota.activeClub(S,c.id)
      &&!CDWorldCareer.fixtures(S).some(f=>${joue('c.id')})
      &&S.worldMode.fixtures.some(f=>f.week===S.round+1&&(${joue('c.id')}))).id`);
    const vendu = run('club().players.find(p=>!p.injury&&!p.espoirLoan).id');
    const vente = `{clubId:S.club,buyer:${acheteur},playerId:${q(vendu)},fee:50000,joueur:player(${q(vendu)}).name}`;
    run(`player(${q(vendu)}).suspension=1`);
    assert.equal(run(`venteExecuterPaye(${vente})`), true);
    assert.equal(run(`!!player(${q(vendu)})`), false);
    const compteur = `${pro(acheteur, vendu)}.suspension`;
    assert.equal(run(compteur), 1, 'le joueur arrive suspendu');
    h.week();
    assert.equal(run(compteur), 1, 'match de l’ancien club, semaine sans match du nouveau');
    const suivant = run(`CDWorldCareer.fixtures(S).find(f=>${joue(acheteur)}).id`);
    h.week();
    assert.equal(run(resultat(suivant)), 1);
    assert.equal(run(compteur), 0, 'match du nouveau club');
    console.log('Transfert : compteur 1 au départ et pendant l’exemption, 0 après le match du nouveau club');

    const finale = `CDWorldCareer.fixtures(S).find(f=>f.phase==='final'&&f.competitionId==='jlo-d1')`;
    while (run("S.phase!=='ended'") && !run(`!!(${finale})`)) h.week(1, { validate: false });
    const japon = JSON.parse(run(`JSON.stringify((()=>{
      const f=${finale},c=S.clubs[f.homeId],quota=CDWorldJapanQuota;
      const categories=CDWorldCareer.edition(S).registry.japanCategories;
      let inscrits=quota.registrationIds(S,c),nonInscrit=c.players.find(p=>!inscrits.has(p.id)&&!p.injury);
      const categoriesInitiales=[];
      if(!nonInscrit){
        // Quatre joueurs de catégorie C pour trois inscriptions possibles, sur le même effectif.
        const candidats=c.players.filter(p=>!p.injury&&quota.classified(S,p).category==='A-1').slice(-4);
        for(const p of candidats){
          categoriesInitiales.push([p.id,categories[p.id]??null]);
          categories[p.id]={category:'C',basis:'estimated'};
        }
        inscrits=quota.registrationIds(S,c);
        nonInscrit=candidats.find(p=>!inscrits.has(p.id));
      }
      const joueur=c.players.find(p=>inscrits.has(p.id)&&!p.injury);
      joueur.suspension=1;
      nonInscrit.suspension=1;
      return {fixture:f.id,club:c.id,apte:joueur.id,nonInscrit:nonInscrit.id,categoriesInitiales};
    })())`));
    try { h.week(1, { validate: false }); }
    finally {
      run(`{
        const categories=CDWorldCareer.edition(S).registry.japanCategories;
        for(const [id,initial] of ${q(japon.categoriesInitiales)}) {
          if(initial===null)delete categories[id];
          else categories[id]=initial;
        }
      }`);
    }
    assert.equal(run(resultat(japon.fixture)), 1);
    assert.equal(run(`${pro(japon.club, japon.apte)}.suspension`), 0, 'finale du Japon');
    assert.equal(run(`${pro(japon.club, japon.nonInscrit)}.suspension`), 1, 'non inscrit');
    console.log('Finale du Japon : inscrit 1 → 0, non inscrit 1 → 1');

    h.season();
    const reste = run('club().players.find(p=>p.age<26&&p.contractEnd>S.season+1).id');
    run(`player(${q(reste)}).suspension=2`);
    assert.equal(h.command('next_season', { confirmed: true }).meta.season, 2);
    assert.equal(run(`player(${q(reste)}).suspension`), 2, 'l’intersaison conserve le reliquat');
    assert.equal(run('S.history.length'), 0);
    console.log('Intersaison : compteur 2 → 2');
  } finally { h.close(); }
});
