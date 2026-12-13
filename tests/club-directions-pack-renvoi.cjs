'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { archivePack } = require('./helpers/archive-pack.cjs');

const jeu = ouvrir({ testVm: true, deferredCommits: true });
const mode = 'world-champ', club = 103;
const entraineur = 'Eloïs Brumefoin', equipe = 'Les Ajoncs bleus';
try {
  const monde = jeu.call('new_career', { mode, club: 102 });
  const archive = archivePack(path.join(jeu.dataDir, 'renvoi.zip'), {
    schema: 'cd-identity-pack-v2', id: 'renvoi', name: 'Les Ajoncs', version: '1',
    databaseId: monde.meta.database.id, rightsStatus: 'test-local', players: [], staff: [], assets: [],
    clubs: [{ id: club, name: equipe }], boards: [{ id: 'coach-' + club, name: entraineur }],
  });
  const preview = jeu.call('pack_inspect', { path: archive, mode }).packs.preview;
  jeu.call('pack_install', { path: archive, mode, digest: preview.digest });
  const vm = jeu.bridge.vm;
  // Dernier de sa poule, six défaites. Seul le tableau lu par la revue hebdomadaire est préparé.
  const evenement = JSON.parse(vm.run(`(()=>{
    const club=103, d=S.clubDirections.clubs[club], ancien=d.coach.name, equipe=S.clubs[club].name;
    const ligue=CDWorldCareer.leagueId(S,club), membres=S.worldMode.leagues[ligue].members;
    const lignes=membres.filter(id=>id!==club).concat(club).map(id=>({clubId:id,played:6,form:Array(6).fill(id===club?'L':'W')}));
    const avant=nativeClubTransfers.memoOf, week=S.worldMode.week;
    try {
      d.objective=1;
      for(let semaine=6;semaine<=30&&d.coach.since==='1:0';semaine++){
        S.worldMode.week=semaine;
        // Revue après un résultat de championnat la semaine passée : tableau avec la forme de l'entraîneur en poste.
        const resultat={season:S.season,phase:'league',week:semaine-1,competitionId:ligue};S.history.push(resultat);
        try {
          nativeClubTransfers.memoOf=()=>({tables:new Map([[ligue+'|'+S.season+'|'+semaine+'|'+S.history.length+'|true',lignes]])});
          nativeClubDirections.weekly();
        } finally { S.history.splice(S.history.indexOf(resultat),1); }
      }
    } finally { nativeClubTransfers.memoOf=avant; S.worldMode.week=week; }
    const titre=S.manager.inbox.find(m=>m.title.startsWith(equipe+' se sépare de son entraîneur '+ancien+' '))?.title;
    S.news.push('Avis du staff · '+ancien);
    return JSON.stringify({ancien,equipe,titre,successeur:d.coach.name});
  })()`));
  assert.ok(evenement.titre, 'le jeu a publié le renvoi du premier titulaire');
  const attendu = evenement.titre.replace(evenement.equipe, equipe).replace(evenement.ancien, entraineur);
  const verifier = model => {
    assert.ok(model.messages.includes(attendu), 'la nouvelle affichée dans la Réception cite le titulaire désigné et son successeur');
    assert.ok(model.messages.includes('Avis du staff · ' + evenement.ancien), 'le membre du staff conserve son nom propre');
    assert.equal(jeu.call('club_sheet', { club }).clubSheet.coach, evenement.successeur);
  };
  verifier(jeu.call('pack_select', { mode, scope: 'career', id: preview.id }));
  // Frontière de sérialisation identique à la reprise : plus aucun objet d'état de la session précédente.
  vm.run('S=JSON.parse(JSON.stringify(S))');
  verifier(jeu.call('snapshot'));
  console.log('PASS renvoi initial, nouvelle et courrier, indépendance du staff et du successeur, reprise.');
} finally {
  jeu.fermer();
}
