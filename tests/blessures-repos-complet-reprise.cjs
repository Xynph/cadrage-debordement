'use strict';
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ testVm: true, mandatoryPress: false });
try {
  const vm = jeu.bridge.vm;
  let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
  const id = vm.run("(()=>{const p=S.clubs[S.club].players.find(p=>p.injury===0);Object.assign(p,{injury:3,injuryType:'mollet',injuryDate:CDWorldCareer.calendarToday(S),injuryCause:'entrainement'});return p.id;})()");
  model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
  const bulletin = modele => modele.clubLife.clubMail.mails.find(m => m.type === 'blessure' && m.joueur === id);
  const mail = bulletin(model);
  assert.equal(mail?.status, 'nouveau', 'le médecin a envoyé un bulletin à traiter');

  // Export au format de la carrière antérieure au bilan de saison, avec le bulletin intact.
  const ancien = vm.run('delete S.blessuresSaison;JSON.stringify(createSaveDocument())');
  model = jeu.regler(jeu.call('import', { text: ancien }));
  assert.equal(bulletin(model).id, mail.id);
  assert.ok(bulletin(model).reponses.some(r => r.id === 'repos' && r.disponible));
  const bilan = () => JSON.parse(vm.run('JSON.stringify(S.blessuresSaison)'));
  assert.equal(bilan().nombre, 0);
  assert.equal(bilan().semaines, 0);
  assert.deepEqual(bilan().ouvertes[id], [3, 3]);

  model = jeu.call('club_mail_reply', { id: mail.id, choice: 'repos' });
  assert.match(model.meta.clubMailReply.resultat, /une semaine d’arrêt de plus/);
  const verifier = modele => {
    assert.equal(bulletin(modele).status, 'repondu');
    assert.equal(bulletin(modele).choice, 'repos');
    const etat = bilan();
    assert.equal(etat.nombre, 0);
    assert.equal(etat.semaines, 1);
    assert.deepEqual(etat.joueurs[id], [0, 1]);
    assert.deepEqual(etat.ouvertes[id], [4, 4]);
    assert.equal(vm.run('S.clubs[S.club].players.find(p=>p.id===' + JSON.stringify(id) + ').injury'), 4);
  };
  verifier(model);
  jeu.call('save');
  verifier(jeu.call('import', { text: jeu.call('export').meta.exportText }));
  assert.throws(() => vm.run("nativeSystems.domain('blessuresSaison').validate({...S,blessuresSaison:{...S.blessuresSaison,semaines:2}})"), /totaux incohérents/);
  assert.throws(() => vm.run("nativeSystems.domain('blessuresSaison').validate({...S,blessuresSaison:{...S.blessuresSaison,semaines:0,joueurs:{test:[0,0]}}})"), /joueur invalide/);
  console.log('Monde : repos complet, 0 nouvelle blessure, 1 semaine ajoutée, sauvegarde et export/import OK.');
} finally {
  jeu.fermer();
}
