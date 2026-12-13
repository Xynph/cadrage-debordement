'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { FILE } = require('../native/engine/action-journal.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { avancerCalendrier } = require('./helpers/fin-saison-monde.cjs');

const profil = dir => path.join(dir, 'PrototypeGodot');
const journal = dir => path.join(profil(dir), FILE);
const ouvrirMois = dataDir => ouvrir({ dataDir, dailyCalendar: true, mandatoryPress: false,
  internationalCareer: false, journal: true, savePolicy: 'mois', testVm: true, leanModel: true });

function jouerDans(dir, action) {
  const jeu = ouvrirMois(dir);
  try { return action(jeu); } finally { jeu.fermer(); }
}

function copieApresCoupure(source, cible, ancien = false) {
  fs.mkdirSync(profil(cible), { recursive: true });
  fs.copyFileSync(path.join(profil(source), 'donnees.json'), path.join(profil(cible), 'donnees.json'));
  fs.copyFileSync(journal(source), journal(cible));
  if (ancien) {
    const lignes = fs.readFileSync(journal(cible), 'utf8').trimEnd().split('\n');
    fs.writeFileSync(journal(cible), lignes.map(ligne => {
      const { vDettes, ...ancienne } = JSON.parse(ligne);
      return JSON.stringify(ancienne) + '\n';
    }).join(''));
  }
}

function verifierReprise(model, nombre) {
  const notice = model.meta.autosave.notice;
  assert.ok(notice, 'la reprise du journal est signalée');
  assert.deepEqual([notice.replayed, notice.total, notice.alert], [nombre, nombre, false], notice.text);
}

test('Monde : le journal mensuel reprend la réponse A2R de l’ancien moteur et les décisions qui la suivent', () => {
  const racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-journal-dettes-a2r-'));
  const ancien = path.join(racine, 'ancien'), coupure = path.join(racine, 'coupure'), seconde = path.join(racine, 'seconde');
  try {
    const { id, date, nombre } = jouerDans(ancien, jeu => {
      creer(jeu, 88);
      const { ctx, run } = jeu.bridge.vm;
      if (Object.hasOwn(ctx, 'nativeReglesDettesJournal')) ctx.nativeReglesDettesJournal = 0;
      avancerCalendrier(run, 42);
      // Calendrier avancé hors commandes : mémoire des confrontations rattrapée comme au chargement, sinon la
      // reprise adapte la sauvegarde (sauvegarde complète à la commande suivante, journal vidé).
      run(`nativeSystems.domain('clubWorld').recoverHistory(S)`);
      run(`{
        S.worldMode.day = 6;
        const c = club(), k = S.clubBudget.clubs[c.id];
        Object.assign(k, {type:'association', enveloppe:0, reserve:3000000,
          depart:1300000, recettes:3000000, charges:3000000, rembourse:300000, remboursement:0});
        worldClub(c.id).debt = 0;
        c.cash = 1000000;
        // Après la semaine de l'audition, il ne reste aucun résultat hors principal.
        const compte = {...k};
        const ecritures = budgetSemaine(budgetForces(), budgetRepere(), c, null, label());
        const mouvement = ecritures.reduce((somme, e) => somme + e.amount, 0);
        S.clubBudget.clubs[c.id] = {...compte, depart: c.cash + mouvement + compte.rembourse};
        delete S.clubBudget.previsionVersion;
        nativeSystems.domain('clubMail').recevoir(S,'2027-06-13');
      }`);
      const base = jeu.call('save');
      assert.equal(base.meta.calendarToday, '2027-06-13');

      // L’ancien moteur traitait ce principal comme une perte à l’audition. Rejouer cette seule différence pour
      // fabriquer les lignes que l’ancien moteur écrivait, au moyen des vraies commandes et du vrai journal.
      const a2r = ctx.nativeA2R;
      ctx.nativeA2R = { ...a2r, situation: args => a2r.situation({ ...args, compte: { ...args.compte, rembourse: 0 } }) };
      let suite = jeu.regler(jeu.call('advance_day', { fromDate: base.meta.calendarToday }));
      const id = run(`S.clubMail.mails.find(m => m.type === 'a2r_apport')?.id`);
      assert.ok(id, 'ancien moteur : le courrier d’apport est reçu après l’audition');
      jeu.call('club_mail_reply', { id, choice: 'apport' });
      suite = jeu.call('advance_day', { fromDate: suite.meta.calendarToday });
      copieApresCoupure(ancien, coupure, true);
      const actions = fs.readFileSync(journal(coupure), 'utf8').trimEnd().split('\n').slice(1).map(ligne => JSON.parse(ligne));
      assert.equal(actions[0].c, 'advance_day');
      assert.deepEqual(actions.at(-2).p, { id, choice: 'apport' });
      assert.equal(actions.at(-1).c, 'advance_day');
      assert.equal(suite.meta.autosave.pending, actions.length);
      return { id, date: suite.meta.calendarToday, nombre: actions.length };
    });

    const dateSuivante = jouerDans(coupure, relu => {
      const model = relu.call('snapshot');
      verifierReprise(model, nombre);
      assert.equal(relu.bridge.vm.run(`S.clubMail.mails.find(m => m.id === '${id}').choice`), 'apport');
      assert.equal(model.meta.calendarToday, date);
      const dernier = relu.call('advance_day', { fromDate: date });
      copieApresCoupure(coupure, seconde);
      return dernier.meta.calendarToday;
    });
    jouerDans(seconde, relu => {
      const apresMiseAJour = relu.call('snapshot');
      verifierReprise(apresMiseAJour, nombre + 1);
      assert.equal(apresMiseAJour.meta.calendarToday, dateSuivante);
    });
  } finally {
    assert.equal(path.dirname(racine), path.resolve(process.env.TEMP || os.tmpdir()));
    fs.rmSync(racine, { recursive: true, force: true });
  }
});
