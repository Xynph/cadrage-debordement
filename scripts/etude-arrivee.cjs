'use strict';
// Étude jetable (arrivée dans un club) : cinq moments joués par le moteur, puis relevé de la Réception et maquettes dans le vrai Godot.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const { preparerFin } = require('../tests/helpers/fin-de-saison-monde.cjs');
const sortie = path.resolve(process.env.CD_ARRIVEE_OUTPUT || 'temp/arrivee');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-arrivee-')), dossier = path.join(profil, 'moments');
fs.mkdirSync(dossier); fs.mkdirSync(path.join(profil, 'jeu'));
const veut = (process.env.CD_ARRIVEE_CAS || 'ete,veille,poste-ete,renvoi').split(',');
const essai = (nom, f) => { if (!veut.includes(nom)) return; const t = Date.now(); try { f(nom); console.log('ARRIVEE cas', nom, Math.round((Date.now() - t) / 1000) + ' s'); } catch (e) { console.log('ARRIVEE-ECHEC', nom, e.stack); } };
const avec = f => { const jeu = M.ouvrir({ testVm: true, renvoiManager: true, jugementSaison: true, presseArrivee: true }); try { f(jeu, c => jeu.bridge.vm.run(c)); } finally { jeu.fermer(); } };
const garder = (jeu, nom) => fs.writeFileSync(path.join(dossier, nom + '.json'), jeu.call('export').meta.exportText);
const jours = (jeu, n) => { for (let j = 0; j < n; j++) { jeu.regler(jeu.call('snapshot')); const d = jeu.call('snapshot').meta.calendarToday; const r = jeu.brut('advance_day', { fromDate: d }); if (!r.ok) { console.log('ARRIVEE arrêt', d, r.error); break; } } };
essai('ete', n => avec(jeu => { jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }); garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7'); }));
essai('veille', n => avec(jeu => { jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }); garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7'); }));
essai('poste-ete', n => avec((jeu, vm) => {
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 18, start: 'veille', detailedLeagues: [] }));
  preparerFin(jeu, { derniereSemaine: true, dernierClub: 18 });
  vm('delete S.national'); jeu.regler(jeu.call('import', { text: jeu.call('export').meta.exportText }));
  vm('S.trust=50;0');
  let m; for (let j = 0; j < 9 && vm('S.phase') !== 'ended'; j++) m = jeu.regler(jeu.call('advance_day', { fromDate: vm('CDWorldCareer.calendarToday(S)') }));
  const cible = m.clubLife.managerCareer.opportunities.find(o => o.accepted);
  m = jeu.call('manager_career_apply', { context: m.clubLife.managerCareer.context, clubId: cible.clubId });
  jeu.call('manager_career_accept', { context: m.clubLife.managerCareer.context, offerId: 'job-1-' + cible.clubId, confirmed: true });
  for (let i = 0; i < 80 && vm('S.season') === 1; i++) { const s = jeu.call('snapshot'); const r = s.meta.canAdvanceSeason ? jeu.brut('next_season', { confirmed: true }) : jeu.brut('advance_day', { fromDate: s.meta.calendarToday }); if (!r.ok) { console.log('ARRIVEE bascule', r.error); break; } }
  garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7');
}));
essai('renvoi', n => avec((jeu, vm) => {
  const D = "nativeSystems.domain('renvoiManager')";
  const reunir = trust => vm(`(()=>{const j=S.worldMode.day,p=nativeRenvoiReglages.delais.protection;S.worldMode.day=0;nativeRenvoiReglages.delais.protection=0;S.trust=${trust};S.renvoi.semaine=null;
    if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});
    ${D}.observe();S.worldMode.day=j;for(const x of S.clubMail.mails)x.date=CDWorldCareer.calendarToday(S);nativeRenvoiReglages.delais.protection=p;return S.renvoi.etape;})()`);
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille', detailedLeagues: [] }));
  jours(jeu, 3); reunir(29); reunir(29); reunir(5);
  vm('nativeRenvoiReglages.postes.chance=100');
  let id; for (let j = 0; j < 9 && !(id = vm("S.clubMail.mails.find(x=>x.type==='renvoi_poste')?.id")); j++) jeu.regler(jeu.call('advance_day', { fromDate: jeu.call('snapshot').meta.calendarToday }));
  jeu.call('club_mail_reply', { id, choice: 'prendre_poste' });
  garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7');
}));
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'etude-arrivee.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_ACCUEIL_GABI: '0',
    CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_ARRIVEE_OUTPUT: sortie, CD_ARRIVEE_MOMENTS: dossier },
  encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^ARRIVEE|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 200).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /ARRIVEE : [1-9]/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
