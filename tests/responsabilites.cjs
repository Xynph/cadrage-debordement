'use strict';
// Responsabilités confiées au staff (native/engine/responsabilites.cjs) : tout est à la main au départ et absent de la
// carrière ; chaque tâche confiée agit vraiment ; « Tout reprendre » rend la main ; le journal rejoue à l'identique.
// Carrière Monde journalière, vrai worker.
const assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir, jusquAuMatch, jouerLeMatch, jusquALaSemaineSuivante } = require('./helpers/carriere-monde.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');

const dossiers = [], dossier = prefixe => { const d = fs.mkdtempSync(path.join(os.tmpdir(), prefixe)); dossiers.push(d); return d; };
const dataDir = dossier('cd-responsabilites-');
let jeu = ouvrir({ dataDir, journal: true, testVm: true });
const doc = () => JSON.parse(jeu.call('export').meta.exportText);
const etat = () => jeu.bridge.vm.run('S');
const lire = expression => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
const confier = (key, value = true) => jeu.call('responsabilite', { key, value });
const refuse = (command, payload) => assert.equal(jeu.brut(command, payload).ok, false, command + ' doit être refusé');
const NOUVELLES = ['seances', 'charges', 'individuel', 'doublon', 'ete', 'jeunes', 'consignes', 'courrier', 'offres', 'ventes', 'prets'];

try {
  let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  let r = m.clubLife.responsabilites;
  assert.equal(r.available, true);
  assert.deepEqual(r.valeurs, Object.fromEntries(NOUVELLES.map(k => [k, false])), 'tout à la main au départ');
  assert.ok(r.contrats.joueurs && r.contrats.staff, 'contrats confiés comme avant');
  assert.equal(r.contrats.consigne, 'equilibre');
  assert.ok(r.juge?.name, 'un membre du staff juge les consignes');
  for (const key of [...NOUVELLES, 'contractsStaff']) assert.equal(etat().manager.delegation[key], undefined, key + ' absente tant qu’on n’y touche pas');
  refuse('responsabilite', { key: 'courrier', value: 'oui' });
  refuse('responsabilite', { key: 'inconnu', value: true });
  refuse('responsabilite', { key: 'consigne', value: 'riche' });
  refuse('responsabilite', { key: 'reprendre', value: false });

  // Contrats : joueurs et staff séparés.
  r = confier('contratsJoueurs', false).clubLife.responsabilites;
  assert.deepEqual([r.contrats.joueurs, r.contrats.staff], [false, true], 'le staff ne suit plus la case des joueurs');
  assert.equal(lire('dsContratsActif()'), false);
  assert.equal(lire('dsStaffActif()'), true);
  r = confier('contratsStaff', false).clubLife.responsabilites;
  assert.deepEqual([r.contrats.joueurs, r.contrats.staff], [false, false]);
  r = confier('contratsJoueurs', true).clubLife.responsabilites;
  assert.deepEqual([r.contrats.joueurs, r.contrats.staff], [true, false]);
  r = confier('consigne', 'jeunes').clubLife.responsabilites;
  assert.equal(r.contrats.consigne, 'jeunes');

  // Séances de la semaine : posées par l'adjoint dès qu'on les confie.
  // Première semaine de championnat passée : on travaille ensuite sur des semaines ordinaires.
  const semaineSuivante = () => jusquALaSemaineSuivante(jeu, jouerLeMatch(jeu, jusquAuMatch(jeu, jeu.call('snapshot'))));
  m = semaineSuivante();
  const lundi = date => { const d = new Date(date + 'T00:00:00Z'); d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7); return d.toISOString().slice(0, 10); };
  const jour = () => jeu.call('snapshot').meta.calendarToday;
  const semaine = () => etat().calendarPlanning?.weeks?.[lundi(jour())];
  assert.ok(!semaine(), 'semaine pas encore composée');
  confier('seances');
  const aujourdHui = jour();
  assert.equal(semaine()?.adjoint, true, 'semaine de l’adjoint posée le ' + aujourdHui);

  // Charge et travail individuels : appliqués à la séance.
  const plans = () => lire('S.clubs[29].players.map(p=>[p.id,p.physicalLoad?.plan||"collective"])');
  const plansAvant = plans();
  confier('charges');
  confier('individuel');
  const sansChoix = () => etat().clubs[29].players.filter(p => !p.dev?.specialization).length;
  const avant = sansChoix();
  assert.ok(avant > 0);
  const choisi = etat().clubs[29].players.find(p => !p.dev?.specialization).id;
  jeu.call('set_development_focus', { playerId: choisi, focus: 'stamina' });
  const premiereSemaine = lundi(aujourdHui);
  m = semaineSuivante();
  assert.equal(sansChoix(), 0, 'chaque joueur a un travail individuel');
  assert.equal(lire('S.clubs[29].players.find(p=>p.id===' + JSON.stringify(choisi) + ').dev.specialization.focus'), 'stamina', 'le choix du manager reste');
  assert.notEqual(lundi(jour()), premiereSemaine);
  assert.equal(semaine()?.adjoint, true, 'la semaine suivante aussi');
  // Reprendre les charges rend à chaque joueur le réglage qu'il avait.
  assert.notDeepEqual(plans(), plansAvant, 'le staff a bien réglé des charges');
  confier('charges', false);
  assert.deepEqual(plans(), plansAvant, 'charges remises comme avant');
  assert.equal(etat().manager.delegation.chargesStaff, undefined);
  confier('charges');

  // Courrier courant : Gabi répond aux courriers ordinaires, jamais à ceux qui engagent.
  confier('courrier');
  for (let i = 0; i < 5; i++) m = semaineSuivante();
  const mails = lire('S.clubMail.mails');
  const parGabi = mails.filter(x => x.delegue);
  assert.ok(parGabi.length > 0, 'au moins un courrier traité par Gabi');
  const interdits = ['temps_de_jeu', 'relance_temps_de_jeu', 'promesse_rompue', 'cadre_rdv', 'ds_prolongation', 'ds_depart', 'ds_staff', 'agent', 'prolongation', 'transferts_dernier_jour', 'discipline', 'sponsor', 'investissements'];
  assert.deepEqual(parGabi.filter(x => interdits.includes(x.type)).map(x => x.type), [], 'rien d’engageant');
  assert.deepEqual(parGabi.filter(x => ['article', 'rumeur', 'critique', 'une_derby'].includes(x.type)).map(x => x.type), [], 'jamais la presse');
  const vestiaire = parGabi.filter(x => x.type === 'moral_groupe');
  assert.ok(vestiaire.length > 0, 'un mot du capitaine traité');
  assert.deepEqual(vestiaire.filter(x => x.choice === 'sortie'), [], 'jamais une dépense');

  // La personne : sans choix, rien ne change ; avec un choix, son niveau pèse.
  const A_QUI = ['officiels', 'feuille', 'consignes', 'individuel', 'seances', 'training', 'charges', 'briefing', 'billets'];
  const staff = () => jeu.call('snapshot').clubLife.responsabilites;
  const membre = id => lire('S.staffCareer.people.flat().find(p=>p&&p.id===' + JSON.stringify(id) + ')');
  const choisir = (tache, id) => confier('qui:' + tache, id).clubLife.responsabilites;
  r = staff();
  for (const tache of A_QUI) {
    assert.equal(r.qui[tache], null, tache + ' : personne de choisi au départ');
    assert.ok(r.candidats[tache].length >= 1, tache + ' : au moins un membre capable');
  }
  assert.equal(etat().manager.delegation.qui, undefined);
  refuse('responsabilite', { key: 'qui:feuille', value: 'inconnu' });
  refuse('responsabilite', { key: 'qui:courrier', value: r.candidats.feuille[0] });
  const dernier = tache => r.candidats[tache].at(-1);
  // Feuille : c'est lui qui juge nos joueurs.
  r = choisir('feuille', dernier('feuille'));
  assert.equal(r.qui.feuille, dernier('feuille'));
  assert.equal(lire('staffSheetJudges(S.clubs[S.club]).avants.id'), dernier('feuille'));
  // Préparateur : le même XV, à 78 de forme, mis au repos ou non selon son niveau.
  jeu.call('set_delegation', { key: 'training', enabled: true });
  const decision = () => lire('staffTrainingDecision({...S,clubs:S.clubs.map((c,i)=>i!==S.club?c:{...c,players:c.players.map(p=>({...p,condition:78}))})},"normal")').mode;
  assert.equal(decision(), 'normal', 'sans choix : seuil habituel');
  const preparateurs = r.candidats.training.map(membre);
  r = choisir('training', preparateurs[0].id);
  assert.equal(lire("nativeResponsableNiveau('training')"), preparateurs[0].level);
  assert.equal(decision(), preparateurs[0].level >= 72 ? 'repos' : 'normal', 'niveau ' + preparateurs[0].level);
  // Parti ou en fin de contrat : le choix est ignoré.
  const fin = lire('S.staffCareer.people.flat().find(p=>p&&p.id===' + JSON.stringify(preparateurs[0].id) + ').contractEnd??null');
  const contrat = valeur => jeu.bridge.vm.run('S.staffCareer.people.flat().find(p=>p&&p.id===' + JSON.stringify(preparateurs[0].id) + ').contractEnd=' + JSON.stringify(valeur));
  contrat(etat().season - 1);
  assert.equal(lire("nativeResponsableNiveau('training')"), null);
  contrat(fin);
  // Billets : l'estimation affichée vient de la personne choisie.
  const billetterie = () => jeu.call('snapshot').clubLife.clubStrategy;
  const strategie = billetterie();
  jeu.call('club_ticket_delegate', { delegue: true, context: strategie.context });
  r = staff();
  r = choisir('billets', dernier('billets'));
  assert.equal(billetterie().fans.ticketing.estimatedBy.name, membre(dernier('billets')).name);
  assert.equal(r.candidats.medical, undefined, 'pas de menu pour les soins : le point médical reste au manager');
  // Travail individuel : une autre personne reprend les travaux que le staff avait posés, jamais ceux du manager.
  const travaux = () => lire('Object.fromEntries(S.clubs[29].players.map(p=>[p.id,p.dev?.specialization?.focus??null]))');
  const travauxStaff = travaux();
  r = choisir('individuel', dernier('individuel'));
  const travauxFaible = travaux();
  assert.notDeepEqual(travauxFaible, travauxStaff, 'un moins bon entraîneur change des travaux');
  assert.equal(travauxFaible[choisi], 'stamina', 'le choix du manager reste');
  // Comme à la main : un travail qui change repart de zéro.
  const acquis = lire('Object.fromEntries(S.clubs[29].players.map(p=>[p.id,p.dev?.specialization?.xp??0]))');
  assert.deepEqual(Object.keys(travauxStaff).filter(id => travauxFaible[id] !== travauxStaff[id] && acquis[id] !== 0), [], 'pas d’expérience reportée sur le nouveau travail');
  r = choisir('individuel', '');
  assert.deepEqual(travaux(), travauxStaff, 'retour au staff : les travaux conseillés');
  // Séances : un moins bon adjoint laisse des semaines moins détaillées.
  r = choisir('seances', dernier('seances'));
  const brouillons = () => Array.from({ length: 30 }, (_, i) => lire('nativeResponsableBrouillon("semaine-' + i + '")')).filter(Boolean).length;
  const faibles = brouillons();
  assert.ok(faibles > 0 || membre(dernier('seances')).level >= 85, 'semaines moins détaillées : ' + faibles);
  r = choisir('seances', r.candidats.seances[0]);
  assert.ok(brouillons() <= faibles, 'le meilleur en laisse moins');
  // Consignes, matchs confiés et autres tâches : le choix est gardé.
  for (const tache of ['officiels', 'consignes', 'individuel', 'seances', 'charges', 'briefing']) r = choisir(tache, dernier(tache));
  const officiel = r.qui.officiels;
  // Consignes en direct : l'avis du staff est relu toutes les 5 minutes et « peut ne rien voir » selon sa compétence : on prend ici le meilleur
  // candidat (le moins bon, choisi ci-dessus, peut laisser passer tout un match).
  r = choisir('consignes', r.candidats.consignes[0]);

  // Consignes en direct : pendant un match que le manager dirige, le staff les ajuste.
  confier('consignes');
  confier('doublon');
  confier('ete');
  confier('jeunes'); for (const key of ['offres', 'ventes', 'prets']) confier(key);
  m = jeu.regler(jusquAuMatch(jeu, m));
  if (!m.selection.valid) m = jeu.call('auto_lineup');
  m = jeu.call('begin_match', { delegated: false });
  refuse('responsabilite', { key: 'consignes', value: false });
  const scene = () => m.clubLife.matchTalks?.scene;
  for (let i = 0; i < 80 && m.live && !m.live.finished; i++) {
    if (scene()) m = jeu.call('match_talk_continue', { key: scene().key, phase: scene().phase, skip: true });
    else if (m.live.paused) m = jeu.call('pause', { paused: false });
    // Le staff corrige la discipline après deux pénalités concédées en 5 minutes : on les concède à chaque pas pour que le test ne dépende pas
    // de l'allure du match (elle change avec la carrière jouée avant, ex. la reprise conseillée) ; seul le tirage « il voit ou non » reste.
    jeu.bridge.vm.run('(()=>{const l=S.live;if(l&&!l.finished){const s=l.stats[l.userSide];s.penalties=(s.penalties||0)+2}})()');
    m = jeu.call('tick', { steps: 120 });
    if (jeu.bridge.vm.run("!!S.live&&S.live.pilotage?.journal?.some(x=>x.auteur==='staff')")) break;
  }
  const journalMatch = lire('S.live?.pilotage?.journal||[]');
  assert.ok(journalMatch.some(x => x.auteur === 'staff'), 'consigne ajustée par le staff : ' + JSON.stringify(journalMatch.slice(-3)));
  // Le match confié en cours de route : la personne choisie pour les matchs officiels prend le banc.
  jeu.call('delegate', {});
  assert.equal(lire('S.live?.staffJudges?.[S.live.userSide]?.avants?.id??null'), officiel, 'son jugement pour les changements');

  // Résultat validé, journée pas encore close : chaque réglage de l'onglet répond.
  m = jeu.call('snapshot');
  if (scene()) m = jeu.call('match_talk_continue', { key: scene().key, phase: scene().phase, skip: true });
  assert.equal(etat().live.finished, true);
  if (!etat().worldMode.resultConfirmed) m = jeu.call('finish_round');
  if (scene()) m = jeu.call('match_talk_continue', { key: scene().key, phase: scene().phase, skip: true });
  assert.ok(etat().live && etat().worldMode.resultConfirmed, 'match gardé après validation');
  confier('consignes', false);
  confier('consignes');
  const contexte = () => jeu.call('snapshot').clubLife.clubSupport.context;
  for (const key of ['medical', 'briefing']) for (const enabled of [true, false]) jeu.call('support_delegate', { context: contexte(), key, enabled });
  for (const enabled of [false, true]) jeu.call('set_delegation', { key: 'training', enabled });
  for (const mode of ['staff', 'vides', 'manuel']) jeu.call('set_delegation', { key: 'feuille', mode });
  assert.equal(etat().manager.delegation.feuille, 'manuel');
  for (const demander of [true, false]) jeu.call('finisseurs_plan', { demander });
  for (const delegue of [false, true]) jeu.call('club_ticket_delegate', { delegue, context: jeu.call('snapshot').clubLife.clubStrategy.context });

  // Tout reprendre : plus rien n'est confié.
  jeu.bridge.close();
  jeu = ouvrir({ dataDir, journal: true, testVm: true });
  m = jeu.call('snapshot');
  for (const key of NOUVELLES) assert.equal(m.clubLife.responsabilites.valeurs[key], true, key + ' gardée après réouverture');
  m = jeu.regler(m);
  r = confier('reprendre').clubLife.responsabilites;
  assert.deepEqual(r.valeurs, Object.fromEntries(NOUVELLES.map(k => [k, false])));
  assert.deepEqual([r.contrats.joueurs, r.contrats.staff], [false, false]);
  assert.ok(Object.values(r.qui).every(id => id === null), 'plus personne de désigné');
  const d = etat().manager.delegation;
  assert.equal(d.qui, undefined);
  assert.equal(d.training, false);
  assert.equal(lire('S.finisseurs?.demander'), true, 'finisseurs : « Me demander »');

  // Valeur hostile refusée à l'import.
  const hostile = doc();
  hostile.state.manager.delegation.courrier = 'oui';
  signerExport(hostile, jeu.bridge.vm);
  refuse('import', { text: JSON.stringify(hostile) });
  jeu.bridge.close();

  // Journal (arrêt imprévu) : les décisions du staff se rejouent à l'identique.
  const source = dossier('cd-responsabilites-journal-'), copie = source + '-copie';
  dossiers.push(copie);
  const differe = dossier => ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true });
  jeu = differe(source);
  m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  for (const key of NOUVELLES) confier(key);
  jeu.call('set_delegation', { key: 'training', enabled: true });
  const candidats = jeu.call('snapshot').clubLife.responsabilites.candidats;
  for (const tache of Object.keys(candidats)) confier('qui:' + tache, candidats[tache].at(-1));
  for (let i = 0; i < 3; i++) m = semaineSuivante();
  const empreinte = () => ({ graine: jeu.bridge.vm.seed(), suite: lire('[S.manager.delegation,S.calendarPlanning,S.clubs[29].players.map(p=>[p.id,p.physicalLoad,p.dev?.specialization?.focus]),S.clubMail.mails.map(x=>[x.id,x.status,x.choice||null]),S.economy.listings,S.economy.offers,S.pretsPros?.prets??null]') });
  const attendu = empreinte();
  fs.cpSync(source, copie, { recursive: true, filter: f => !/lock/i.test(path.basename(f)) });
  jeu.bridge.close();
  jeu = differe(copie);
  const notice = jeu.call('snapshot').meta.autosave.notice;
  assert.ok(notice && !notice.alert && notice.replayed > 0 && notice.replayed === notice.total, 'journal rejoué : ' + notice?.text);
  assert.deepEqual(empreinte(), attendu, 'même carrière après rejeu');
  console.log('Responsabilités confiées au staff : PASS (' + notice.replayed + ' actions rejouées)');
} finally {
  jeu.bridge.close();
  for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true });
}
