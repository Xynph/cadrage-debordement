'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Un ancien profil avec un courrier de recrutement libre se recharge', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-lettre-libre-'));
  const demarrer = () => ouvrir({ dataDir, testVm: true, leanModel: true });
  let jeu = demarrer();
  try {
    creer(jeu);
    jeu.bridge.vm.run("nativeSystems.domain('clubMail').recevoir(S, CDWorldCareer.calendarToday(S))");
    jeu.call('save');
    jeu.fermer();
    const chemin = path.join(dataDir, 'PrototypeGodot', 'donnees.json');
    const profil = JSON.parse(fs.readFileSync(chemin, 'utf8'));
    const carriere = JSON.parse(profil.store['bdt-v1']), boite = carriere.clubMail;
    const lettre = { id: 'mail-' + ++boite.seq, type: 'affaire_signature_libre', f: 0,
      date: boite.last, vars: { joueur: carriere.clubs[carriere.club].players[0].name, montant: '5 000 €' },
      player: carriere.clubs[carriere.club].players[0].id, club: -1, affaire: 'a1', status: 'info', choice: null };
    boite.mails.push(lettre);
    profil.store['bdt-v1'] = JSON.stringify(carriere);
    fs.writeFileSync(chemin, JSON.stringify(profil));
    const { club, ...attendue } = lettre;
    for (let ouverture = 0; ouverture < 2; ouverture++) {
      jeu = demarrer();
      const meta = jeu.call('snapshot').meta;
      assert.equal(meta.recoveryRequired, false, meta.profileError);
      const courrier = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubMail.mails.find(m => m.id === ' + JSON.stringify(lettre.id) + '))'));
      assert.deepEqual(courrier, attendue);
      jeu.call('save');
      jeu.fermer();
    }
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
