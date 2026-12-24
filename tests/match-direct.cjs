'use strict';
// Match en temps forts, par le vrai moteur natif : projection `live.direct` minute par
// minute, sans effet sur le match. C'est le mode de base du moteur lancé par le jeu
// (repli : CD_MATCH_TEMPS_FORTS=0) ; `createBridge` ne projette que sur demande.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { spawnSync } = require('node:child_process');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { context } = require('./monde-harness.cjs');
const { advanceToNextMatch } = require('./helpers/monde-matchs.cjs');
const H = require('../native/engine/match-highlights.cjs');

function ouvrir(options) {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'oval-direct-'));
  const bridge = createBridge({ dataDir, seed: 1000, now: 1700000000000, ...options });
  let id = 0;
  const brut = (command, payload = {}) => bridge.handle({ id: ++id, command, payload });
  const call = (command, payload = {}) => { const r = brut(command, payload); assert.equal(r.ok, true, r.error); return r.model; };
  return { brut, call, fermer: () => { try { bridge.close?.(); } catch (error) { /* déjà fermé */ } fs.rmSync(dataDir, { recursive: true, force: true }); } };
}

function demarrer(jeu) {
  advanceToNextMatch(settleClubMeetings(jeu.call('new_career', { mode: 'world-champ', club: 0 }), jeu.call), jeu.call);
  return skipMatchTalk(jeu.call('begin_match'), jeu.call);
}

test('Sans l’option du pont, rien ne change : pas de projection, pas de pas « minute »', () => {
  const jeu = ouvrir({});
  try {
    const model = demarrer(jeu);
    assert.equal(model.live.direct, undefined);
    const refus = jeu.brut('tick', { minute: true, temps_forts: 'dynamique' });
    assert.equal(refus.ok, false);
    assert.match(refus.error, /Temps forts non activés/);
    assert.equal(jeu.call('tick').live.direct, undefined);
  } finally { jeu.fermer(); }
});

test('Avec la variable, le moteur projette chaque temps fort au moment où il est décidé', () => {
  assert.throws(() => createBridge({ dataDir: path.join(os.tmpdir(), 'oval-direct-refus'), matchHighlights: 'tout' }), /Niveau de temps forts inconnu/);
  // Graine 1002 : avec le calendrier alterné, la courbe de niveau et les notes du barème V2, les graines 1000
  // et 1001 ne marquent aucun essai avant la 36e minute.
  const jeu = ouvrir({ seed: 1002, matchHighlights: 'dynamique' });
  try {
    let model = demarrer(jeu);
    const vus = [];
    const observer = live => {
      const direct = live.direct;
      assert.equal(direct.version, 1);
      assert.equal(direct.niveau, 'dynamique');
      assert.equal(direct.niveaux.length, 6);
      assert.ok(direct.fil.length > 0 && direct.fil.every(l => typeof l.texte === 'string' && l.kind !== 'advantage'), 'fil sans messages d’avantage');
      assert.ok(direct.chiffres.length >= 5 && direct.chiffres.every(c => typeof c.home === 'string' && typeof c.away === 'string'));
      assert.ok(direct.zone.x >= 0 && direct.zone.x <= 100 && [0, 1].includes(direct.possession));
      const attendu = H.en_direct(live.events, { niveau: 'dynamique', camp: direct.camp }).courant;
      assert.equal(direct.tempsFort?.cle ?? null, attendu?.cle ?? null, 'la projection suit la sélection en direct');
      const tf = direct.tempsFort;
      if (!tf || vus.some(v => v.cle === tf.cle)) return;
      vus.push(tf);
      assert.ok(tf.fin < live.events.length, 'aucun plan du futur');
      assert.ok(tf.plans.length > 0 && tf.plans.length === attendu.plans.length);
      const cles = new Set();
      for (const plan of tf.plans) {
        assert.ok(plan.index >= tf.debut && plan.index <= tf.fin && plan.duree > 0 && typeof plan.texte === 'string');
        assert.ok(plan.scene.players.length > 20 && plan.scene.players.length <= 30, 'scène 3D complète');
        assert.ok(!cles.has(plan.scene.key), 'une scène par plan');
        cles.add(plan.scene.key);
        if (plan.kind === 'transformation') {
          const essai = live.events[plan.index].scene;
          assert.equal(plan.scene.kind, essai.conversion ? 'goal' : 'miss');
          assert.equal(plan.scene.players.filter(p => p.featured).length, 1, 'un buteur, face aux poteaux');
          assert.equal(Math.abs(plan.scene.origin.x - plan.scene.ball.x), 22);
          assert.deepEqual(plan.score, essai.score);
          assert.equal(plan.annonce, 'Transformation.');
        } else if (/^drop-/.test(plan.loi || '')) {
          // Drop (gestes des lois) : plan de tir au but déduit du fait, botteur au point du drop.
          assert.equal(plan.scene.kind, plan.loi === 'drop-reussi' ? 'goal' : 'miss');
          assert.equal(plan.scene.drop, true);
        } else assert.equal(plan.scene.kind, live.events[plan.index].scene.kind);
        // La légende ne dit jamais le résultat avant l'image.
        if (plan.kind === 'try') assert.ok(!/transform|–/.test(plan.texte) && plan.texte.includes('Essai'), plan.texte);
        if (plan.kind === 'goal' || plan.kind === 'miss') assert.equal(plan.annonce, 'Tir au but.');
      }
      if (tf.depart) assert.ok(!tf.suite && !tf.plans[0].coupe && tf.depart.players.length > 20);
    };
    observer(model.live);
    assert.equal(model.live.direct.tempsFort?.type, 'coup_d_envoi', 'le coup d’envoi est le premier temps fort');
    // Le match est suivi jusqu'à la 36e minute, puis jusqu'au premier essai projeté : la minute du premier essai dépend
    // du tirage (lois manquantes : graine 1002, premier essai à la 69e, 35 – 7 à la 36e sur l'ancien moteur).
    let enPremiereDemiHeure = null;
    const essaiVu = () => vus.some(v => v.types.includes('essai'));
    for (let ticks = 0; ticks < 140 && (model.live.minute < 36 || !essaiVu()) && !model.live.finished; ticks++) {
      model = skipMatchTalk(model, jeu.call);
      if (model.live.paused) model = jeu.call('pause', { paused: false });
      const avant = model.live.events.length, minuteAvant = model.live.minute;
      model = jeu.call('tick', { minute: true, temps_forts: 'dynamique' });
      // Chrono des arrêts : une minute occupée par un tir au but ou un renvoi peut ne pas écrire de ligne ; le pas avance toujours d'une minute.
      assert.ok(model.live.minute > minuteAvant || model.live.finished, 'un pas simule une minute entière');
      assert.ok(model.live.events.length >= avant);
      observer(model.live);
      if (enPremiereDemiHeure === null && model.live.minute >= 36) enPremiereDemiHeure = vus.length;
    }
    assert.ok(enPremiereDemiHeure >= 5, `au moins cinq temps forts en 35 minutes (${enPremiereDemiHeure})`);
    // Chaque essai aplati du journal (scène 'try') est projeté dans un temps fort « essai » qui le contient.
    const essais = model.live.events.map((e, i) => e.scene?.kind === 'try' ? i : -1).filter(i => i >= 0);
    assert.ok(essais.length > 0, 'le match suivi contient un essai');
    for (const i of essais) assert.ok(vus.some(v => v.types.includes('essai') && v.debut <= i && i <= v.fin), `essai ${i} projeté`);
    assert.ok(essaiVu(), 'un essai a été projeté');
    assert.equal(model.live.finished, false, 'match encore en cours pour le changement de niveau');
    // Le niveau se change en cours de match, et un pas ordinaire reste refusé de travers.
    model = jeu.call('tick', { minute: true, temps_forts: 'aucun' });
    assert.equal(model.live.direct.niveau, 'aucun');
    assert.equal(model.live.direct.tempsFort, null);
    assert.equal(jeu.brut('tick', { minute: true, temps_forts: 'tout' }).ok, false);
    assert.equal(jeu.brut('tick', { minute: true, steps: 3 }).ok, false);
  } finally { jeu.fermer(); }
});

test('Le pas « minute » et la sélection ne changent ni le match ni le tirage', () => {
  const jouer = minute => {
    const h = context(undefined, { club: 3 }), { run } = h;
    h.toMatch();
    run('beginMatch(); continueMatch();');
    let selections = 0;
    for (let i = 0; i < 900 && !run('S.live.finished'); i++) {
      if (!minute) { run('if (S.live.paused) continueMatch(); presentationTick(S.live);'); continue; }
      run('if (S.live.paused) continueMatch(); syncMatchPresentation(S.live); tick(); if (S.live) syncMatchPresentation(S.live);');
      selections += H.en_direct(JSON.parse(run('JSON.stringify(S.live.events)')), { niveau: 'dynamique' }).tempsForts.length;
    }
    assert.equal(run('S.live.finished'), true);
    const resultat = { carriere: run('JSON.stringify(S)'), tirage: run('Math.random()'), selections };
    h.close();
    return resultat;
  };
  const ordinaire = jouer(false), direct = jouer(true);
  assert.ok(direct.selections > 0);
  assert.equal(direct.carriere, ordinaire.carriere, 'même carrière, journal et score compris');
  assert.equal(direct.tirage, ordinaire.tirage, 'même tirage suivant');
});

// Le moteur tel que le jeu le lance : un processus, des requêtes ligne par ligne.
function processus(env, requetes) {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'oval-direct-processus-'));
  const propre = { ...process.env, ...env };
  for (const nom of ['CD_MATCH_TEMPS_FORTS', 'CD_MATCH_TEMPS_FORTS_NIVEAU']) if (!(nom in env)) delete propre[nom];
  try {
    const sortie = spawnSync(process.execPath, [path.resolve(__dirname, '../native/engine/worker.cjs'), '--data-dir', dataDir],
      { input: requetes.map((r, i) => JSON.stringify({ id: i + 1, ...r })).join('\n') + '\n', encoding: 'utf8', env: propre, timeout: 120000, maxBuffer: 256 * 1024 * 1024 });
    assert.equal(sortie.status, 0, sortie.stderr);
    return sortie.stdout.trim().split('\n').map(ligne => JSON.parse(ligne));
  } finally { fs.rmSync(dataDir, { recursive: true, force: true }); }
}

test('Sans aucune variable, le moteur du jeu projette les temps forts ; CD_MATCH_TEMPS_FORTS=0 rend le direct d’origine', () => {
  const source = context().toMatch();
  source.run('beginMatch()');
  const texte = source.run('JSON.stringify(createSaveDocument())');
  source.close();
  const requetes = [{ command: 'import', payload: { text: texte } }, { command: 'pause', payload: { paused: false } },
    { command: 'tick', payload: { minute: true, temps_forts: 'dynamique' } }, { command: 'shutdown', payload: {} }];
  const defaut = processus({}, requetes);
  assert.equal(defaut[0].ok, true, defaut[0].error);
  assert.equal(defaut[0].model.live.directError, undefined, 'projection sans erreur');
  assert.equal(defaut[0].model.live.direct.niveau, 'dynamique', 'niveau par défaut');
  assert.equal(defaut[0].model.live.direct.tempsFort.type, 'coup_d_envoi');
  assert.equal(defaut[2].ok, true, defaut[2].error);
  assert.ok(defaut[2].model.live.minute >= 1 && defaut[2].model.live.direct, 'une minute simulée par requête');
  const complet = processus({ CD_MATCH_TEMPS_FORTS_NIVEAU: 'integral' }, requetes.slice(0, 1).concat(requetes.slice(-1)));
  assert.equal(complet[0].model.live.direct.niveau, 'integral', 'niveau imposé au lancement');
  const repli = processus({ CD_MATCH_TEMPS_FORTS: '0' }, requetes);
  assert.equal(repli[0].ok, true, repli[0].error);
  assert.equal(repli[0].model.live.direct, undefined, 'repli : aucune projection');
  assert.equal(repli[2].ok, false);
  assert.match(repli[2].error, /Temps forts non activés/);
  // Le pas d'origine reste servi dans les deux modes.
  for (const mode of [{}, { CD_MATCH_TEMPS_FORTS: '0' }]) {
    const pas = processus(mode, [requetes[0], requetes[1], { command: 'tick', payload: { steps: 4 } }, requetes[3]]);
    assert.equal(pas[2].ok, true, pas[2].error);
    assert.ok(pas[2].model.live.events.length > pas[0].model.live.events.length, 'le pas d’origine avance');
  }
});

test('Entracte 2D : déroulé des faits, domination, chiffres du rugby et notes, lus dans le journal', () => {
  const D = require('../native/engine/match-direct.cjs');
  const jeu = ouvrir({ matchHighlights: 'dynamique' });
  try {
    let model = demarrer(jeu);
    let deroules = 0;
    const bornes = [], vus = new Set();
    let verifies = 0, sigles = 0, echantillons = 0;
    for (let k = 0; k < 60 && !model.live.finished && !model.live.atBreak && !(k > 0 && model.live.paused); k++) {
      model = jeu.call('tick', { minute: true, temps_forts: 'dynamique' });
      const live = model.live, direct = live.direct, events = live.events;
      // Rien d'un temps fort à venir avant qu'il soit joué : tout ce que l'entracte a montré
      // (borne des minutes précédentes) précède le début de chaque nouveau temps fort.
      const tf = direct.tempsFort;
      if (tf && !vus.has(tf.cle)) {
        vus.add(tf.cle);
        for (const b of bornes) assert.ok(b <= tf.debut, `borne ${b} au-delà du début ${tf.debut} du temps fort ${tf.type} (${tf.horlogeDebut})`);
        verifies++;
      }
      bornes.push(direct.borne);
      assert.ok(direct.borne <= events.length && direct.fil.every(l => l.i < direct.borne) && direct.deroule.every(d => d.i < direct.borne) && direct.reperes.every(r => r.i < direct.borne), 'fil, déroulé et repères bornés');
      // Sigles : le fil nomme les clubs comme l'écran (identité affichée), pas par le sigle interne.
      for (const equipe of live.teams) {
        const affiche = equipe.presentation?.abbr;
        if (affiche && affiche !== equipe.abbr) {
          const interne = new RegExp(`\\b${equipe.abbr}\\b`);
          assert.ok([...direct.fil, ...direct.deroule].every(l => !interne.test(l.texte)), `sigle interne ${equipe.abbr} absent du fil (affiché : ${affiche})`);
        }
        // Monde : sans paquet d'identité, le sigle affiché est le sigle interne (rien à renommer) ; le fil ne doit alors
        // jamais montrer un autre sigle que celui de l'écran pour cette équipe.
        if (affiche) sigles++;
      }
      const vues = H.normaliser(events).slice(0, direct.borne);
      assert.deepEqual(direct.score, vues.length ? vues.at(-1).scoreApres : [0, 0], 'score de ce qui a été montré');
      // Déroulé : derniers faits jouables, dans l'ordre, jamais au-delà du journal.
      assert.ok(direct.deroule.length <= D.DEROULE_MAX);
      let avant = -1;
      for (const item of direct.deroule) {
        assert.ok(item.i > avant && item.i < events.length, 'ordre et journal');
        avant = item.i;
        const s = events[item.i].scene;
        assert.ok(s, 'chaque fait a sa scène dans le journal');
        assert.equal(item.kind, s.kind);
        assert.equal(item.scene.possession, s.possession, 'possession du moteur');
        assert.ok(item.scene.joueurs.length >= 26 && item.scene.joueurs.length <= 30, 'trente joueurs au plus');
        for (const [cote, poste, x, y] of item.scene.joueurs) assert.ok([0, 1].includes(cote) && poste >= 0 && poste <= 14 && x >= 0 && x <= 100 && y >= -1 && y <= 71);
        if (s.kind === 'carry') assert.ok(Math.abs(item.scene.ballon[0] - s.to.x) < 0.11 && Math.abs(item.scene.origine[0] - s.from.x) < 0.11, 'ballon au point du moteur');
        assert.deepEqual(item.score, H.normaliser(events)[item.i].scoreApres);
      }
      deroules += direct.deroule.length;
      // Domination : une valeur par minute jouée, bornée.
      const d = direct.domination;
      assert.ok(Array.isArray(d.minutes) && d.minutes.every(v => Number.isInteger(v) && v >= -100 && v <= 100));
      assert.deepEqual(d, D.domination(vues));
      // Chiffres : possession sur 100 ; plaquages, mètres… de la feuille de statistiques
      // (match-stats.cjs) bornée à ce qui a été montré : chaque course adverse racontée et stoppée
      // compte au moins un plaquage, les faits du journal (en-avant, franchissements) sont repris tels quels.
      const t = Object.fromEntries(direct.tableau.map(r => [r.cle, r]));
      assert.equal(t.possession.valeurs[0] + t.possession.valeurs[1], 100);
      // Échantillon (lot 5) : avant dix minutes de jeu montré, ni possession ni occupation, et
      // tous les chiffres sont marqués « court » (atténués à l'écran, jamais commentés par l'adjoint).
      const minuteVue = vues.filter(l => !l.bandeau && l.kind !== 'break' && l.kind !== 'end').at(-1)?.minute ?? 0;
      const court = minuteVue < D.ECHANTILLON_MINUTES;
      assert.deepEqual(direct.echantillon, { minutes: minuteVue, suffisant: !court, seuil: D.ECHANTILLON_MINUTES });
      assert.ok(direct.tableau.every(r => r.court === court), 'chaque chiffre porte la longueur de l’échantillon');
      if (court) assert.ok(t.possession.vide && t.occupation.vide, `parts masquées à la ${minuteVue}e minute`);
      else echantillons++;
      const lignes = vues;
      for (const cote of [0, 1]) {
        const courses = lignes.filter(l => l.kind === 'carry' && l.equipe === 1 - cote && Math.abs(l.x - l.depuis) < 22).length;
        assert.equal(t.plaquages.valeurs[cote], direct.feuille.equipes[cote].plaquages, 'plaquages réussis = feuille de l\'équipe');
        assert.ok(t.plaquages.valeurs[cote] >= courses, 'au moins un plaquage par course adverse stoppée');
        assert.equal(t.en_avant.valeurs[cote], lignes.filter(l => l.kind === 'hand-fault' && l.equipe === cote).length);
        assert.equal(t.franchissements.valeurs[cote], direct.feuille.equipes[cote].franchissements);
        assert.ok(t.franchissements.valeurs[cote] >= lignes.filter(l => l.kind === 'carry' && l.equipe === cote && Math.abs(l.x - l.depuis) >= 22).length, 'au moins les franchissements racontés');
      }
      // Notes (match-notes.cjs) : toute la feuille du manager, échelle 1–10 ; seuls les joueurs
      // déjà entrés ont des faits.
      const camp = direct.camp, nous = new Set(events.flatMap(e => e.scene?.on?.[camp] || []).filter(Boolean).map(String));
      for (const [id, n] of Object.entries(direct.notes)) assert.ok(n.cote === camp && n.note >= 1 && n.note <= 10 && (n.faits === 0 || nous.has(id)), id);
      // Plaquages par joueur (colonne « Plaq. » de Mon XV, lue dans la feuille) : la somme refait le chiffre d'équipe.
      const plaquesJoueurs = Object.values(direct.feuille.joueurs).filter(j => j.camp === camp).reduce((n, f) => n + f.plaquages, 0);
      assert.equal(plaquesJoueurs, t.plaquages.valeurs[camp], 'plaquages des joueurs = plaquages réussis de l\'équipe');
      // XV adverse : la feuille actuelle (remplacements visibles tout de suite), notes bornées ;
      // ses plaquages ne dépassent pas le chiffre d'équipe (un remplacé emporte les siens).
      const eux = 1 - camp;
      if (vues.length) {
        assert.equal(direct.adversaire.length, 15, 'XV adverse complet');
        assert.ok(direct.adversaire.every(j => !j || (j.nom && j.note >= 1 && j.note <= 10)), 'noms et notes adverses');
        assert.ok(direct.adversaire.reduce((n, j) => n + (j ? j.plaquages : 0), 0) <= t.plaquages.valeurs[eux], 'plaquages adverses bornés par le chiffre d\'équipe');
      }
    }
    assert.ok(deroules > 20, 'des faits à rejouer pendant les entractes : ' + deroules);
    assert.ok(verifies >= 4, 'temps forts vérifiés : ' + verifies);
    assert.ok(sigles > 0, 'identités affichées vérifiées');
    assert.ok(echantillons > 0, 'parts affichées une fois l’échantillon suffisant');
  } finally { jeu.fermer(); }
});

test('Note de départ : 6,5 au coup d’entrée (titulaire comme remplaçant), puis ce que le journal attribue', () => {
  const D = require('../native/engine/match-direct.cjs');
  assert.equal(D.NOTE_DEPART, 6.5);
  const on = [['a', 'b', ...Array(13).fill(null)], ['x', ...Array(14).fill(null)]];
  // Barème partagé avec la note enregistrée (match-notes.cjs) : sans minute jouée connue, seuls les
  // faits comptent (barème de match-notes.cjs, autour de 6,5).
  const events = [{ scene: { kind: 'turnover', team: 0, actor: 'a', on, from: { x: 50 }, to: { x: 50 } } }, { scene: { kind: 'miss', team: 0, actor: 'b', on, from: { x: 50 }, to: { x: 50 } } }];
  const notes = D.notesDuMatch([{ i: 0, kind: 'turnover', equipe: 0, scoreApres: [0, 0] }, { i: 1, kind: 'miss', equipe: 0, scoreApres: [0, 0] }], events, 0);
  assert.ok(notes.a.note > 6.5 && notes.a.note <= 7.4, 'un ballon récupéré : au-dessus de 6,5 (' + notes.a.note + ')');
  assert.equal(notes.a.plaquages, 1, 'le ballon récupéré compte comme plaquage');
  assert.ok(notes.b.note < 6.5 && notes.b.note >= 6, 'un tir manqué : sous 6,5 (' + notes.b.note + ')');
  assert.equal(notes.x, undefined, 'l’autre équipe n’est pas notée ici');
});

test('Plaquages de l’entracte : le plaqueur nommé par le moteur (fait `tackler`), repli sur la place défensive', () => {
  const D = require('../native/engine/match-direct.cjs');
  const on = [['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm', 'n', 'o'], ['x', ...Array(14).fill(null)]];
  const course = tackler => ({ scene: { kind: 'carry', actor: 'x', team: 1, on, from: { x: 50, y: 35 }, to: { x: 46, y: 35 }, ...(tackler ? { tackler } : {}) } });
  const ligne = { i: 0, kind: 'carry', equipe: 1, x: 46, depuis: 50, scoreApres: [0, 0] };
  const nomme = D.notesDuMatch([ligne], [course('m')], 0);
  assert.equal(nomme.m.plaquages, 1, 'le joueur que le moteur nomme');
  const deduit = D.notesDuMatch([ligne], [course(null)], 0), attendu = D.plaqueur(on[0], 4, 35, 0);
  assert.equal(deduit[attendu].plaquages, 1, 'sans le fait : déduction par la place défensive');
  assert.equal(D.notesDuMatch([ligne], [course('zz')], 0)[attendu].plaquages, 1, 'fait inconnu de la feuille : repli');
});

test('Match en 2D (« commentaire seul ») : la minute montrée est celle du moteur à chaque minute', () => {
  // Retour testeur du 16/12/2026 (« les secondes bloquent à 59 ») : une minute sans fait à montrer laissait
  // l’horloge du match 2D sur la précédente.
  const jeu = ouvrir({ seed: 1002, matchHighlights: 'aucun' });
  try {
    let model = demarrer(jeu);
    const retards = [];
    for (let i = 0; i < 38 && !model.live.atBreak; i++) {
      model = jeu.call('tick', { minute: true, temps_forts: 'aucun' });
      if (model.live.paused && !model.live.atBreak) model = jeu.call('pause', { paused: false });
      const d = model.live.direct;
      if (d.horlogeMontree !== d.horloge) retards.push(d.horloge + ' montrée ' + d.horlogeMontree);
    }
    assert.deepEqual(retards, []);
  } finally { jeu.fermer(); }
});
