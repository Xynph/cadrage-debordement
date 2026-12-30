'use strict';
// Du premier avertissement au nouveau poste, dans le vrai jeu (24/12/2026, suite de #2035) : carrière Monde menée par le moteur,
// dix moments exportés (renvoi après la dernière journée et poste trouvé l'été, 29/12/2026 ; mi-saison, zone de relégation, annonce à cinq journées de la fin (30/12/2026), avertissement, ultimatum, sursis de remontée, renvoi, lettre d'un club un lundi), puis ouverts dans Godot l'un après
// l'autre aux trois tailles. Rythme Express : l'avertissement retient « Continuer ».
// CD_RENVOI_CAPTURES=<dossier> : rendu réel et captures.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const captures = process.env.CD_RENVOI_CAPTURES || '';

// Zone de relégation (27/12/2026) : une place de retard suffit. Autre carrière, au 13e du Top 14 avant le premier match.
function momentZone(dossier) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, renvoiManager: true });
  try {
    const vm = code => jeu.bridge.vm.run(code);
    const creer = club => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'veille', detailedLeagues: [] }));
    creer(29);
    creer(vm("CDWorldCareer.rows(S,'elite')[12].clubId"));
    assert.equal(vm(`(()=>{const w0=S.worldMode.week,j=S.worldMode.day,r=JSON.stringify(S.renvoi);
      S.nativeBoardCalendar.objectives.find(x=>x.type==='rank'&&String(x.id).startsWith('pres:')).target=12;
      S.careerManagement.boardHistory=[{season:1,round:9,previous:60,after:60,results:50,finances:50,youth:50,score:60}];S.trust=60;S.worldMode.day=0;
      const lettre=()=>S.clubMail.mails.find(x=>x.type==='renvoi_zone');for(let w=1;w<46&&!lettre();w++){S.worldMode.week=w;nativeSystems.domain('renvoiManager').observe();}
      S.worldMode.week=w0;S.worldMode.day=j;S.careerManagement.boardHistory=[];S.renvoi=JSON.parse(r);if(lettre())lettre().date=CDWorldCareer.calendarToday(S);return !!lettre();})()`), true, 'lettre de la zone de relégation');
    fs.writeFileSync(path.join(dossier, 'zone.json'), jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
}

function moments(dossier) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, renvoiManager: true });
  const D = "nativeSystems.domain('renvoiManager')";
  try {
    const vm = code => jeu.bridge.vm.run(code);
    const garder = nom => fs.writeFileSync(path.join(dossier, nom + '.json'), jeu.call('export').meta.exportText);
    // Conseil réuni après un bilan rendu à cette confiance (début de semaine et protection écartés le temps de la réunion).
    const reunir = trust => vm(`(()=>{const j=S.worldMode.day,p=nativeRenvoiReglages.delais.protection;S.worldMode.day=0;nativeRenvoiReglages.delais.protection=0;S.trust=${trust};S.renvoi.semaine=null;
      if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});
      ${D}.observe();S.worldMode.day=j;for(const x of S.clubMail.mails)x.date=CDWorldCareer.calendarToday(S);nativeRenvoiReglages.delais.protection=p;return S.renvoi.etape;})()`);
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille', detailedLeagues: [] }));
    // Mi-saison (25/12/2026) : confiance intacte, quatre places de retard ; les lundis passent jusqu'à la lettre, puis le temps revient.
    assert.equal(vm(`(()=>{const w0=S.worldMode.week,j=S.worldMode.day,h=S.careerManagement.boardHistory,r=JSON.stringify(S.renvoi);S.careerManagement.boardHistory=[{season:1,round:9,previous:60,after:60,results:50,finances:50,youth:50,score:60}];S.trust=60;S.worldMode.day=0;
      const lettre=()=>S.clubMail.mails.find(x=>x.type==='renvoi_mi_saison');for(let w=1;w<46&&!lettre();w++){S.worldMode.week=w;${D}.observe();}
      S.worldMode.week=w0;S.worldMode.day=j;S.careerManagement.boardHistory=h;S.renvoi=JSON.parse(r);if(lettre())lettre().date=CDWorldCareer.calendarToday(S);return !!lettre();})()`), true, 'lettre de la mi-saison');
    garder('mi-saison');
    assert.equal(reunir(29), 'averti'); garder('avertissement');
    assert.equal(reunir(29), 'ultimatum'); garder('ultimatum');
    // Sursis de remontée (28/12/2026) : à l'échéance, trois places gagnées et la confiance revenue à 39.
    vm('Object.assign(S.renvoi.ultimatum,{confiance:29,rang:S.renvoi.ultimatum.rang+3,echeance:S.worldMode.week})');
    assert.equal(reunir(39), 'ultimatum'); assert.ok(vm("S.clubMail.mails.some(x=>x.type==='renvoi_remontee')"), 'sursis accordé'); garder('sursis');
    reunir(5); assert.ok(vm('S.national.role.club===false'), 'sans club'); garder('renvoi');
    vm('nativeRenvoiReglages.postes.chance=100');
    for (let j = 0; j < 9 && !vm("S.clubMail.mails.some(x=>x.type==='renvoi_poste')"); j++) m = jeu.regler(jeu.call('advance_day', { fromDate: (m = jeu.call('snapshot')).meta.calendarToday }));
    assert.deepEqual(JSON.parse(vm('JSON.stringify([S.worldMode.day,!!S.trained])')), [0, false], 'lettre reçue un lundi, avant la séance');
    garder('poste');
  } finally { jeu.fermer(); }
}

// Annonce du jugement (30/12/2026) : quatre places de retard et 45 de confiance, à cinq journées de la fin.
function momentAnnonce(dossier) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, renvoiManager: true, jugementSaison: true });
  try {
    const vm = code => jeu.bridge.vm.run(code);
    const creer = club => jeu.regler(jeu.call('new_career', { mode: 'world-champ', club, start: 'veille', detailedLeagues: [] }));
    creer(29);
    creer(vm("CDWorldCareer.rows(S,'elite')[12].clubId"));
    assert.equal(vm(`(()=>{const w0=S.worldMode.week,j=S.worldMode.day,r=JSON.stringify(S.renvoi);
      S.nativeBoardCalendar.objectives.find(x=>x.type==='rank'&&String(x.id).startsWith('pres:')).target=9;
      S.careerManagement.boardHistory=[];S.trust=45;S.worldMode.day=0;
      const lettre=()=>S.clubMail.mails.find(x=>x.type==='renvoi_fin_saison');for(let w=1;w<46&&!lettre();w++){S.worldMode.week=w;nativeSystems.domain('renvoiManager').observe();}
      S.worldMode.week=w0;S.worldMode.day=j;S.renvoi=JSON.parse(r);if(lettre())lettre().date=CDWorldCareer.calendarToday(S);return !!lettre();})()`), true, 'lettre avant la fin');
    fs.writeFileSync(path.join(dossier, 'annonce.json'), jeu.call('export').meta.exportText);
  } finally { jeu.fermer(); }
}

// Jugement de fin de saison (29/12/2026) : dernière journée jouée par la vraie commande, objectif très loin, puis un poste trouvé l'été.
function momentsFinSaison(dossier) {
  const jeu = M.ouvrir({ testVm: true, mandatoryPress: false, renvoiManager: true, jugementSaison: true });
  try {
    const vm = code => jeu.bridge.vm.run(code), exporter = () => jeu.call('export').meta.exportText;
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 18, start: 'veille', detailedLeagues: [] }));
    preparerFin(jeu, { derniereSemaine: true, dernierClub: 18 });
    vm('delete S.national'); // les semaines posées n'avancent pas les sélections : le chargement les remet à la date du jour
    jeu.regler(jeu.call('import', { text: exporter() }));
    vm('S.trust=50;0');
    let m;
    for (let j = 0; j < 9 && vm('S.phase') !== 'ended'; j++) m = jeu.regler(jeu.call('advance_day', { fromDate: vm('CDWorldCareer.calendarToday(S)') }));
    assert.equal(vm('S.national.role.club'), false, 'renvoyé après la dernière journée');
    fs.writeFileSync(path.join(dossier, 'fin-saison.json'), exporter());
    const cible = m.clubLife.managerCareer.opportunities.find(o => o.accepted);
    assert.ok(cible, 'un club accepte');
    m = jeu.call('manager_career_apply', { context: m.clubLife.managerCareer.context, clubId: cible.clubId });
    jeu.call('manager_career_accept', { context: m.clubLife.managerCareer.context, offerId: 'job-1-' + cible.clubId, confirmed: true });
    fs.writeFileSync(path.join(dossier, 'poste-ete.json'), exporter());
  } finally { jeu.fermer(); }
}

test('Manager renvoyé : avertissement, ultimatum, renvoi, vie sans club, nouveau poste (vrai jeu, trois tailles)', { skip: !godot && 'SDK Godot requis', timeout: 1500000 }, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-renvoi-parcours-')), dossier = path.join(profil, 'moments');
  try {
    fs.mkdirSync(dossier); fs.mkdirSync(path.join(profil, 'jeu'));
    moments(dossier);
    momentZone(dossier);
    momentAnnonce(dossier);
    momentsFinSaison(dossier);
    if (captures) fs.mkdirSync(captures, { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const r = spawnSync(godot, [...affichage, '--max-fps', '120', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.join(__dirname, 'godot-renvoi-parcours.gd')], {
      windowsHide: true, encoding: 'utf8', timeout: 1100000, maxBuffer: 64 * 1024 * 1024,
      env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(profil, 'jeu'),
        CD_RENVOI_MOMENTS: dossier, CD_RENVOI_CAPTURES: captures ? path.resolve(captures) : '', CD_HARNAIS_COURRIER_LU: '0' },
    });
    const journal = (r.stdout || '') + (r.stderr || '');
    console.log(journal.split('\n').filter(l => /RENVOI_PARCOURS|FAIL|ERROR|DIAG/.test(l)).join('\n'));
    if (r.error) throw r.error;
    assert.equal(r.status, 0, journal.slice(-6000));
    assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/);
    assert.match(journal, /RENVOI_PARCOURS \d+ controles, 0 echec/);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});
