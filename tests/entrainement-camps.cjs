'use strict';
// Calendrier d'entraînement à deux lignes AVANTS / TROIS-QUARTS (08/12/2026), carrière world-champ, vraies commandes :
//  1. sans les nouvelles commandes, rien ne change : planning sans semaine posée, programme de la semaine à l'ancien
//     format (calendrier et journal rejoués à l'identique) ; la vue est une lecture pure (graine et carrière intactes) ;
//  2. poser, retirer, déplacer : chaque séance sur sa ligne, une collective sur les deux, refus sans effet ;
//  3. effets, fatigue et qualités d'une séance de camp : ce camp seulement ;
//  4. « suivre l'adjoint » : meilleur membre du staff, semaine posée, charges de la semaine, un clic ;
//  5. « recopier la semaine d'avant » puis reprise par le journal : même carrière.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const planning = require('../native/engine/calendar-planning.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

// Calcul pur : une séance d'avants ne compte que pour les avants.
const seance = (date, kind, label, camp) => ({ date, kind, label, camp });
const base = [seance('2026-09-21', 'tactics', 'Mise en place', 'collectif')];
const sans = planning.weekEffects(base, '2026-09-23').effects;
const avec = planning.weekEffects([...base, seance('2026-09-22', 'team', 'Atelier touche', 'avants')], '2026-09-23').effects;
assert.deepEqual(avec.camps.arrieres, sans.camps.arrieres, 'atelier des avants : rien chez les trois-quarts');
assert.equal(avec.arrieres, sans.arrieres);
assert.ok(avec.camps.avants.fatigue > sans.camps.avants.fatigue && avec.avants > sans.avants);
assert.equal(planning.weekEffects([{ date: '2026-09-22', kind: 'kicking', label: 'Jeu au pied' }], '2026-09-23').effects.camps, undefined, 'semaine non posée : ancien calcul');

// Séances de camp nouvelles : leur ligne, leurs qualités (moitié d'atelier du même nom), jamais proposées d'office.
const cibleQualites = require('../native/engine/entrainement-cible.cjs').factory();
const camps = { 'Mêlée': 'avants', 'Conquête': 'avants', 'Lancements': 'arrieres', 'Jeu de ligne': 'arrieres', 'Circulation': 'arrieres' };
const groupes = { 'Mêlée': 'melee', 'Conquête': 'conquete', 'Lancements': 'lancements', 'Jeu de ligne': 'ligne', 'Circulation': 'circulation' };
assert.deepEqual(planning.NOUVELLES.map(x => x.label), Object.keys(camps));
for (const { kind, label } of planning.NOUVELLES) {
  const avant = camps[label] === 'avants';
  assert.equal(planning.CAMPS_SEANCES[kind + '|' + label], camps[label]);
  assert.equal(cibleQualites.groupe({ kind, label }, avant), groupes[label]);
  const w = planning.weekEffects([...base, seance('2026-09-22', kind, label, camps[label])], '2026-09-23').effects;
  assert.deepEqual(w.camps[avant ? 'arrieres' : 'avants'], sans.camps[avant ? 'arrieres' : 'avants'], label + ' : autre camp intact');
  assert.ok(w[camps[label]] > sans[camps[label]] && w.camps[camps[label]].fatigue > sans.camps[camps[label]].fatigue, label + ' : travail et fatigue');
  assert.ok(!planning.CATALOGUE.some(x => x.label === label), label + ' : absente des choix d’avant');
}

assert.equal(planning.chooseAssistant([
  { id: 'a', clubId: 1, level: 60, role: 'assistant', roleLabel: 'Entraîneur adjoint' },
  { id: 'b', clubId: 1, level: 80, role: 'medical', roleLabel: 'Médecin' },
  { id: 'c', clubId: 1, level: 72, role: 'fitness', roleLabel: 'Responsable de la préparation physique' },
  { id: 'd', clubId: 2, level: 90, role: 'assistant', roleLabel: 'Entraîneur adjoint' }], 1, 1).id, 'c', 'meilleur capable de conduire l’entraînement');

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-camps-'));
const options = { dataDir, hebdomadaire: true, testVm: true, journal: true, deferredCommits: true, savePolicy: 'mois' };
let jeu = ouvrir(options);
try {
  let model = creer(jeu);
  const vm = () => jeu.bridge.vm;
  const S = expr => JSON.parse(vm().run('JSON.stringify(' + expr + ')'));
  const plan = () => S('S.calendarPlanning??null');
  const vue = () => model.calendarPlanning.camps;

  // 1. Sans les nouvelles commandes.
  assert.equal(plan()?.weeks, undefined);
  assert.equal(model.calendarPlanning.week.camps, undefined);
  assert.equal(model.calendarPlanning.week.effects.camps, undefined);
  assert.ok(model.calendarPlanning.week.seances.every(x => x.camp === undefined));
  assert.ok(vue().semaines.length === 8 && vue().adjoint.nom, 'vue et adjoint');
  const avantVue = [vm().seed(), vm().run('JSON.stringify(S)')];
  model = jeu.call('snapshot');
  assert.deepEqual([vm().seed(), vm().run('JSON.stringify(S)')], avantVue, 'vue : lecture pure');
  const catalogue = Object.fromEntries(vue().seances.map(x => [x.label, x.cibles]));
  assert.deepEqual(catalogue['Atelier touche'], ['avants']);
  assert.deepEqual(catalogue['Jeu au pied'], ['arrieres']);
  assert.deepEqual(catalogue['Passes et appuis'], ['arrieres']);
  assert.deepEqual(catalogue['Ateliers par poste'], ['avants', 'arrieres']);
  assert.deepEqual(catalogue.Vidéo, ['avants', 'arrieres']);

  // Avant-saison : semaines vides ; l'adjoint y met la semaine de travail libre.
  model = jeu.call('calendar_follow_assistant', { weekStart: vue().semaines[3].weekStart });
  const libreAdjoint = ligne => vue().semaines[3].jours.flatMap(j => j[ligne].filter(x => x.camp === ligne).map(x => x.label));
  assert.deepEqual(libreAdjoint('avants').sort(), ['Atelier touche', 'Conquête'], 'séances d’avants de l’adjoint');
  assert.ok(libreAdjoint('arrieres').includes('Circulation'), 'séances de trois-quarts de l’adjoint');
  assert.ok(!vue().semaines[3].jours.some(j => j.avants.some(x => x.label === 'Ateliers par poste')));
  // Jusqu'à la semaine qui précède le premier match.
  const premier = model.calendar.map(f => f.date).sort()[0];
  for (let n = 0; n < 20 && Date.parse(premier) - Date.parse(model.calendarPlanning.today) >= 14 * 86400000; n++) {
    model = jeu.regler(jeu.call('advance_champ_preparation', { fromWeek: S('S.round') }));
  }

  // 2. Poser, retirer, déplacer, sur la semaine suivante (entièrement à venir).
  const semaine = () => vue().semaines[1];
  const lundi = semaine().weekStart;
  const libre = semaine().jours.find(j => !j.match && j.avants.length < 2 && ![...j.avants, ...j.arrieres].some(x => x.label === 'Atelier touche')).date;
  const jour = date => semaine().jours.find(j => j.date === date);
  const labels = (date, ligne) => jour(date)[ligne].map(x => x.label);
  const autresSemaines = () => JSON.stringify(model.calendarPlanning.sessions.filter(x => x.date < lundi || x.date > semaine().jours[6].date));
  const intactes = autresSemaines();
  const refus = (command, payload) => {
    const etat = JSON.stringify(plan()), r = jeu.brut(command, payload);
    assert.equal(r.ok, false, command + ' devait être refusée : ' + JSON.stringify(payload));
    assert.equal(JSON.stringify(plan()), etat, 'refus sans effet');
    return r.error;
  };
  refus('calendar_session_add', { date: libre, kind: 'team', label: 'Atelier touche', camp: 'arrieres' });
  refus('calendar_session_add', { date: '2020-01-06', kind: 'video', label: 'Vidéo' });
  const match = vue().semaines.flatMap(w => w.jours).find(j => j.match && !j.passe);
  refus('calendar_session_add', { date: match.date, kind: 'strength', label: 'Force' });

  model = jeu.call('calendar_session_add', { date: libre, kind: 'team', label: 'Atelier touche', camp: 'avants' });
  assert.equal(semaine().personnalisee, true);
  assert.equal(semaine().adjointSuivi, false);
  assert.ok(labels(libre, 'avants').includes('Atelier touche') && !labels(libre, 'arrieres').includes('Atelier touche'));
  assert.equal(autresSemaines(), intactes, 'les autres semaines ne bougent pas');
  const touche = jour(libre).avants.find(x => x.label === 'Atelier touche');
  refus('calendar_session_move', { sessionId: touche.id, date: libre, camp: 'arrieres' });

  const cible = semaine().jours.find(j => j.date !== libre && !j.match && j.avants.length < 2).date;
  model = jeu.call('calendar_session_move', { sessionId: touche.id, date: cible, camp: 'avants' });
  assert.ok(!labels(libre, 'avants').includes('Atelier touche') && labels(cible, 'avants').includes('Atelier touche'));
  const deplacee = jour(cible).avants.find(x => x.label === 'Atelier touche');
  model = jeu.call('calendar_session_remove', { sessionId: deplacee.id });
  assert.ok(!labels(cible, 'avants').includes('Atelier touche'));
  // Collective : les deux lignes, même séance.
  const vide = semaine().jours.find(j => !j.match && !j.avants.length && !j.arrieres.length) || jour(cible);
  model = jeu.call('calendar_session_add', { date: vide.date, kind: 'recovery', label: 'Mobilité', camp: 'arrieres' });
  const paire = ['avants', 'arrieres'].map(ligne => jour(vide.date)[ligne].find(x => x.label === 'Mobilité').id);
  assert.equal(paire[0], paire[1]);
  // L'ancienne commande « remplacer une séance » garde son sens sur une semaine posée.
  model = jeu.call('calendar_session', { sessionId: paire[0], kind: 'video', label: 'Analyse adverse' });
  assert.ok(labels(vide.date, 'avants').includes('Analyse adverse'));
  // La semaine type reprend la main sur la semaine posée.
  const fixtureId = match.match.fixtureId;
  const duMatch = vue().semaines.findIndex(w => w.jours.some(j => j.match?.fixtureId === fixtureId));
  if (duMatch === 1) {
    model = jeu.call('calendar_template', { fixtureId, template: 'standard' });
    assert.equal(semaine().personnalisee, false);
    model = jeu.call('calendar_session_add', { date: vide.date, kind: 'recovery', label: 'Mobilité' });
  }

  // Séance nouvelle, posée ou mise à la place d'une autre (la semaine est alors posée).
  const place = vue().semaines[2].jours.find(j => !j.match && j.arrieres.length < 2).date;
  model = jeu.call('calendar_session_add', { date: place, kind: 'skills', label: 'Lancements', camp: 'arrieres' });
  assert.ok(vue().semaines[2].jours.find(j => j.date === place).arrieres.some(x => x.label === 'Lancements'));
  const nonPosee = vue().semaines.slice(4).find(w => !w.personnalisee && w.jours.some(j => !j.match && j.avants.length));
  if (nonPosee) {
    const remplacee = nonPosee.jours.find(j => !j.match && j.avants.length).avants[0];
    model = jeu.call('calendar_session', { sessionId: remplacee.id, kind: 'team', label: 'Mêlée' });
    const apres = vue().semaines.find(w => w.weekStart === nonPosee.weekStart);
    assert.equal(apres.personnalisee, true);
    assert.ok(apres.jours.some(j => j.avants.some(x => x.label === 'Mêlée')) && apres.jours.every(j => !j.arrieres.some(x => x.label === 'Mêlée')));
  }
  assert.ok(nonPosee, 'une semaine non posée a été remplacée');

  // 3. Semaine en cours posée : programme et simulation par camp.
  const courante = () => vue().semaines[0];
  const aujourdhui = courante().jours.find(j => j.aujourdhui);
  model = jeu.call('calendar_session_add', { date: aujourdhui.date, kind: 'team', label: 'Atelier touche' });
  const week = model.calendarPlanning.week;
  assert.equal(week.camps, true);
  assert.ok(week.effects.camps.avants && week.effects.camps.arrieres);
  const etat = vm().run('JSON.stringify(S)'), graine = vm().seed();
  const essai = programme => {
    vm().run('S=JSON.parse(' + JSON.stringify(etat) + ');S.trained=false;for(const p of S.clubs[S.club].players){ensurePhysicalLoad(p).fatigue=40;p.condition=60}');
    vm().setSeed(777);
    vm().run('globalThis.nativeProgrammeEffets={...' + JSON.stringify(programme) + ',season:S.season,round:S.round};trainWeek()');
    return S('S.clubs[S.club].players.filter(p=>!p.injury).map(p=>({id:p.id,avant:p.fam<=3,fatigue:p.physicalLoad.fatigue,condition:p.condition}))');
  };
  const sansAtelier = week.seances.filter(x => x.label !== 'Atelier touche');
  const programme = seances => ({ camps: true, seances, effects: planning.weekEffects(seances.map(x => ({ ...x, date: aujourdhui.date })), aujourdhui.date, true).effects });
  const a = essai(programme(sansAtelier)), b = essai(programme(week.seances));
  const parId = Object.fromEntries(a.map(p => [p.id, p]));
  const communs = b.filter(p => parId[p.id]);
  for (const p of communs.filter(p => !p.avant)) assert.deepEqual(p, parId[p.id], 'trois-quarts inchangés par l’atelier des avants');
  assert.ok(communs.some(p => p.avant && p.fatigue > parId[p.id].fatigue), 'les avants se fatiguent plus');
  const poids = S(`(()=>{const D=nativeSystems.domain('entrainementCible'),c=S.clubs[S.club].players,p=[c.find(p=>p.fam<=3&&!p.injury),c.find(p=>p.fam>=7&&!p.injury)];
    const pose=seances=>{globalThis.nativeProgrammeEffets={season:S.season,round:S.round,effects:{},camps:true,seances};return p.map(x=>D.poids(x).slice());};
    const base=[{kind:'video',label:'Vidéo',camp:'collectif'}];
    return [pose(base),pose([...base,{kind:'team',label:'Atelier touche',forwards:'Touche',backs:'Jeu de ligne',camp:'avants'}])];})()`);
  assert.deepEqual(poids[1][1], poids[0][1], 'qualités des trois-quarts inchangées');
  assert.notDeepEqual(poids[1][0], poids[0][0], 'qualités des avants travaillées');
  vm().run('S=JSON.parse(' + JSON.stringify(etat) + ')');
  vm().setSeed(graine);

  // 4. Suivre l'adjoint.
  assert.equal(courante().adjointSuivi, false);
  vm().run("for(const p of S.clubs[S.club].players)if(p.fam>3)ensurePhysicalLoad(p).fatigue=80");
  model = jeu.call('calendar_follow_assistant', { weekStart: courante().weekStart });
  assert.equal(courante().adjointSuivi, true);
  assert.ok(courante().jours.filter(j => !j.passe).every(j => !j.arrieres.some(x => x.label === 'Jeu au pied' || x.label === 'Force')), 'camp fatigué ménagé');
  assert.ok(S("S.clubs[S.club].players.some(p=>p.fam>3&&!p.injury&&physicalModeFor(p,S.club)==='repos')"), 'charges réglées');
  model = jeu.call('calendar_follow_assistant', { weekStart: vue().semaines[2].weekStart });
  assert.equal(vue().semaines[2].adjointSuivi, true);
  refus('calendar_follow_assistant', { weekStart: '2020-01-06' });
  // Une retouche du manager : la semaine n'est plus celle de l'adjoint.
  const retouche = vue().semaines[2].jours.flatMap(j => j.avants).find(x => x.modifiable);
  model = jeu.call('calendar_session_remove', { sessionId: retouche.id });
  assert.equal(vue().semaines[2].adjointSuivi, false);

  // Recopier la semaine d'avant : mêmes séances sept jours plus tard, ligne comprise ; les matchs gardent les leurs.
  const copiable = vue().semaines.findIndex((w, i) => i > 1 && w.recopiable);
  assert.ok(copiable > 1, 'une semaine à recopier');
  const rangees = (w, match) => w.jours.map((j, i) => match[i] ? null : ['avants', 'arrieres'].map(l => j[l].map(x => x.label).sort()));
  const matchs = vue().semaines[copiable].jours.map(j => !!j.match);
  const modele = rangees(vue().semaines[copiable - 1], matchs);
  const duMatchAvant = JSON.stringify(vue().semaines[copiable].jours.filter(j => j.match).map(j => [j.avants.map(x => x.label), j.arrieres.map(x => x.label)]));
  const autres = () => JSON.stringify(vue().semaines.filter((w, i) => i !== copiable).map(w => w.jours));
  const horsCible = autres();
  model = jeu.call('calendar_week_copy', { weekStart: vue().semaines[copiable].weekStart });
  assert.deepEqual(rangees(vue().semaines[copiable], matchs), modele, 'semaine recopiée');
  assert.equal(JSON.stringify(vue().semaines[copiable].jours.filter(j => j.match).map(j => [j.avants.map(x => x.label), j.arrieres.map(x => x.label)])), duMatchAvant, 'jour de match inchangé');
  assert.equal(autres(), horsCible, 'les autres semaines ne bougent pas');
  assert.equal(vue().semaines[copiable].adjointSuivi, false);
  refus('calendar_week_copy', { weekStart: '2020-01-06' });
  // Semaine en cours : les jours passés restent, la semaine d'avant est celle jouée.
  if (courante().recopiable) {
    const passes = () => JSON.stringify(courante().jours.filter(j => j.passe));
    const avantCopie = passes();
    model = jeu.call('calendar_week_copy', { weekStart: courante().weekStart });
    assert.equal(passes(), avantCopie, 'jours passés inchangés');
  }

  // 5. Reprise : fin de séance, sauvegarde, réouverture.
  model = jeu.call('train');
  refus('calendar_session_add', { date: aujourdhui.date, kind: 'video', label: 'Vidéo' });
  const attendu = JSON.stringify([plan(), S('S.clubs[S.club].players'), S('S.training')]);
  jeu.bridge.close();
  jeu = ouvrir(options);
  assert.equal(JSON.stringify([plan(), S('S.clubs[S.club].players'), S('S.training')]), attendu, 'carrière reprise à l’identique');
  console.log('OK entrainement-camps');
} finally {
  try { jeu.bridge.close(); } catch {}
  fs.rmSync(dataDir, { recursive: true, force: true });
}
