'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

test('Monde : le bilan mixte du staff se conserve à l’avance et à la réouverture du profil', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-bilan-staff-'));
  const options = { dataDir, testVm: true, mandatoryPress: false };
  let jeu;
  try {
    jeu = M.ouvrir(options);
    const modele = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, start: 'veille' }));
    // Deux décisions déjà prises. La réception construit elle-même les paragraphes du bilan.
    const resume = jeu.bridge.vm.run(`(() => {
      const date = CDWorldCareer.calendarToday(S);
      const [prolonge, partant] = S.staffCareer.people.flat().filter(p => p.clubId === S.club);
      dsStaffBureau().lots.push({
        id: S.season + ':' + date + ':1', date, refus: 0, recrues: [],
        prolonges: [{ name: prolonge.name, role: prolonge.roleLabel, fin: S.season + 1 }],
        departs: [{ name: partant.name, role: partant.roleLabel, raison: 'retraite' }],
      });
      nativeSystems.domain('clubMail').recevoir(S, date);
      return S.clubMail.mails.find(m => m.type === 'ds_staff')?.vars.resume;
    })()`);
    assert.match(resume, /^Prolongés : .+\.\n\nJe laisse partir en fin de saison : .+\.$/u);
    jeu.call('advance_day', { fromDate: modele.meta.calendarToday });
    jeu.fermer();

    // Redémarrage à froid sur le même profil, où le courrier figure déjà sur disque.
    jeu = M.ouvrir(options);
    const reprise = jeu.call('snapshot');
    assert.equal(reprise.meta.recoveryRequired, false, reprise.meta.profileError);
    const lettre = reprise.clubLife.clubMail.mails.find(m => m.type === 'ds_staff');
    assert.ok(lettre?.corps.includes(resume), 'les deux paragraphes sont restitués à l’identique');
    jeu.call('save');

    const boite = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubMail)'));
    const mail = boite.mails.find(m => m.type === 'ds_staff');
    const validate = jeu.bridge.vm.run("nativeSystems.domain('clubMail').validate");
    const verifier = (vars, type = mail.type) => validate({ clubMail: { ...boite, mails: [{ ...mail, type, vars }] } });
    const limite = 'a'.repeat(399) + '\n';
    assert.doesNotThrow(() => verifier({ ...mail.vars, resume: limite }));
    const invalide = /Courrier du club : variable invalide/;
    assert.throws(() => verifier({ ...mail.vars, resume: limite + 'b' }), invalide);
    for (let code = 0; code < 32; code++) {
      if (code !== 10) assert.throws(() => verifier({ ...mail.vars, resume: 'a' + String.fromCharCode(code) + 'b' }), invalide);
    }
    assert.throws(() => verifier({ ...mail.vars, signature: 'Directeur\nsportif' }), invalide);
    assert.throws(() => verifier({ resume }, 'arbitre'), invalide);
  } finally {
    jeu?.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
