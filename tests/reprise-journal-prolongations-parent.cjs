'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { fixture, installer, options } = require('./helpers/profil-journal-prolongations.cjs');
const { cloreSaison } = require('./helpers/clore-saison-monde.cjs');
const J = require('../native/engine/action-journal.cjs');
const { basculeReglesDeLaBase } = require('./helpers/mouvements-juillet.cjs');

for (const cas of ['cadre', 'joker']) {
  test('Monde : le journal marqué du parent conserve le ' + (cas === 'cadre' ? 'cadre prolongé en mars' : 'choix de l’espoir'), () => {
    const origine = fixture[cas];
    const dataDir = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-reprise-' + cas + '-'));
    const ouvrir = (dossier = dataDir) => M.ouvrir({ ...options, dataDir: dossier, hebdomadaire: cas === 'joker' });
    const joueur = 'club().players.find(p => p.id === ' + JSON.stringify(origine.id) + ')';
    const renfort = 'club().players.find(p => p.id === ' + JSON.stringify(origine.renfort?.id) + ')';
    const titre = JSON.stringify('Prolongation : ' + origine.decision?.name);
    const ecritures = 'S.ledger.filter(l => l.title === ' + titre + ')';
    let jeu;
    try {
      // Le moteur parent a lui-même marqué le journal lors de sa première reprise.
      assert.ok(origine.journal.slice(1).every(ligne => ligne.contrats === -1));
      installer(dataDir, origine);
      jeu = ouvrir();
      const notice = jeu.call('snapshot').meta.autosave.notice;
      assert.equal(notice.alert, false, notice.text);
      assert.equal(notice.replayed, origine.journal.length - 1, notice.text);
      assert.equal(jeu.bridge.vm.seed(), origine.journal.at(-1).e);
      let { run } = jeu.bridge.vm;
      let dossierRentree = dataDir;
      if (cas === 'cadre') {
        const decision = 'S.manager.contractDesk.decisions.find(e => e.id === ' + JSON.stringify(origine.id) + ')';
        assert.equal(run(decision + '.d'), 'prolonge', 'le directeur avait gardé le cadre');
        assert.equal(run(decision + '.etat'), origine.decision.etat);
        assert.equal(run(decision + '.fee'), 200000);
        assert.equal(run(decision + '.salary'), 100000);
        assert.equal(run(joueur + '.salary'), origine.salaireCourant);
        assert.equal(run(joueur + '.contractEnd'), origine.decision.end);
        assert.deepEqual(JSON.parse(run('JSON.stringify(' + ecritures + ')')), origine.ecritures);
        assert.equal(origine.cash, origine.cashAvant - origine.decision.fee);
        const lettre = JSON.parse(run('JSON.stringify(S.clubMail.mails.find(m => m.id === ' + JSON.stringify(origine.mail.id) + '))'));
        assert.deepEqual([lettre.type, lettre.player, lettre.vars.salaire], ['ds_prolongation', origine.id, origine.mail.salaire]);
      } else {
        assert.ok(run('S.economy.freeAgents.some(p => p.id === ' + JSON.stringify(origine.id) + ')'));
        assert.deepEqual(JSON.parse(run('JSON.stringify([' + renfort + '.name,' + renfort + '.salary,' + renfort + '.contractEnd])')),
          [origine.renfort.name, origine.renfort.salary, origine.renfort.end]);
        assert.equal(origine.cash, origine.cashAvant);
      }
      assert.equal(run('club().cash'), origine.cash);
      assert.equal(run('S.manager.delegation.training'), false, 'la décision suivante reste acquise');
      if (cas === 'cadre') {
        const mail = 'S.clubMail.mails.find(m => m.id === ' + JSON.stringify(origine.mail.id) + ')';
        function verifierReponse(lire) {
          assert.equal(lire(mail + '.choice'), 'ok');
          assert.equal(lire('club().cash'), origine.cash);
          assert.deepEqual(JSON.parse(lire('JSON.stringify(' + ecritures + ')')), origine.ecritures);
        }

        // Répondre sur la branche et reprendre les fichiers présents dès la confirmation.
        jeu.call('club_mail_reply', { id: origine.mail.id, choice: 'ok' });
        const copie = path.join(dataDir, 'apres-reponse');
        const cible = path.join(copie, 'PrototypeGodot');
        fs.mkdirSync(cible, { recursive: true });
        for (const nom of ['donnees.json', J.FILE]) fs.copyFileSync(path.join(dataDir, 'PrototypeGodot', nom), path.join(cible, nom));
        jeu.fermer();
        jeu = ouvrir(copie);
        jeu.call('snapshot');
        verifierReponse(jeu.bridge.vm.run);

        // Le moteur df727dc1a a noté la réponse à la suite des anciennes lignes.
        dossierRentree = path.join(dataDir, 'seconde-coupure');
        installer(dossierRentree, fixture.cadreSuite);
        const journal = fs.readFileSync(path.join(dossierRentree, 'PrototypeGodot', J.FILE), 'utf8').trimEnd().split('\n').map(JSON.parse);
        assert.deepEqual(journal[0], origine.journal[0]);
        const anciennes = journal.slice(1, -1);
        assert.ok(anciennes.every(ligne => ligne.contrats === -1), 'règle du parent conservée pour la seconde coupure');
        assert.deepEqual(anciennes, origine.journal.slice(1));
        assert.deepEqual([journal.at(-1).c, journal.at(-1).contrats], ['club_mail_reply', 2]);
        jeu.fermer();
        jeu = ouvrir(dossierRentree);
        const seconde = jeu.call('snapshot').meta.autosave.notice;
        assert.equal(seconde.alert, false, seconde.text);
        assert.equal(seconde.replayed, journal.length - 1);
        run = jeu.bridge.vm.run;
        verifierReponse(run);
      }
      cloreSaison(run);
      // Journal figé du parent : la bascule garde les règles de sa base (piste C2 : un club géré ne signe plus l'ancien espoir
      // de la base, et l'indemnité de formation de 175 000 € disparaîtrait).
      basculeReglesDeLaBase(jeu, () => jeu.call('next_season', { confirmed: true }));

      function verifierRentree(lire) {
        assert.equal(lire('S.season'), 2);
        assert.equal(lire('club().cash'), origine.juillet.cash);
        assert.equal(lire(joueur + '?.salary ?? null'), origine.juillet.salaire);
        assert.equal(lire(joueur + '?.contractEnd ?? null'), origine.juillet.end);
        if (cas === 'joker') assert.equal(lire(renfort + '?.salary ?? null'), origine.juillet.renfort);
        assert.doesNotThrow(() => lire('validateCareer(S)'));
      }
      verifierRentree(run);
      jeu.call('save');
      jeu.fermer();
      jeu = ouvrir(dossierRentree);
      jeu.call('snapshot');
      verifierRentree(jeu.bridge.vm.run);
    } finally {
      if (jeu) jeu.fermer();
      fs.rmSync(dataDir, { recursive: true, force: true });
    }
  });
}
