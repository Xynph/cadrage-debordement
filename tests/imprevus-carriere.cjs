'use strict';
// Imprévus branchés dans la carrière Monde (native/engine/imprevus-carriere.cjs) : actifs seulement avec le marqueur posé
// à la création ; l'avance s'arrête, la réponse du manager produit ses effets (argent, moral, public, presse, condition).
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { preparer, FORCER } = require('./helpers/imprevu-en-attente.cjs');

const etat = vm => JSON.parse(vm('JSON.stringify({cash:S.clubs[S.club].cash,moral:S.morale,fans:S.pressRelations?.fanTrust,presse:S.pressRelations?.mediaTrust})'));
const dossier = vm => JSON.parse(vm('JSON.stringify(S.imprevus.dossiers[0])'));
function jusqu(jeu, vm, m, fini, limite = 40) {
  for (let n = 0; n < limite && !fini(); n++) {
    if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
    m = jeu.regler(m);
    m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday }));
  }
  return m;
}

test('Carrière sans marqueur (parties déjà commencées) : aucun imprévu, aucun bloc ajouté', () => {
  const jeu = M.ouvrir({ testVm: true, simulation: true, mandatoryPress: false });
  try {
    let m = M.creer(jeu);
    const vm = code => jeu.bridge.vm.run(code);
    vm(FORCER.car + ';' + FORCER.gel);
    for (let i = 0; i < 12; i++) {
      if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
      m = jeu.regler(jeu.call('advance_until_event', { fromDate: m.meta.calendarToday }));
    }
    assert.equal(vm('S.imprevusVersion'), undefined);
    assert.equal(vm('S.imprevus'), undefined);
    assert.equal(vm('S.imprevusFait'), undefined);
    assert.equal(m.clubLife.imprevus, null);
  } finally { jeu.fermer(); }
});

for (const type of ['car', 'gel', 'polemique']) {
  test(`Imprévu « ${type} » : l’avance s’arrête, la décision s’applique, le dossier se clôt`, () => {
    const { jeu, modele, vm } = preparer(type);
    try {
      let m = modele;
      const a = m.clubLife.imprevus.attente;
      assert.equal(a.type, type);
      assert.ok(a.choix.length >= 2);
      assert.ok(a.choix.every(c => c.avis && c.jauges.length === a.colonnes.length));
      assert.equal(a.choix.filter(c => c.conseille).length, 1);
      assert.doesNotMatch(JSON.stringify(a), /report|forfait/i, 'aucun choix que le moteur ne sait pas faire');
      // Les arrêts d'information du même jour passent d'abord (sans avancer), puis l'avance est refusée.
      let refus;
      for (let n = 0; n < 6; n++) {
        refus = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday });
        if (!refus.ok) break;
        assert.equal(refus.model.meta.calendarToday, m.meta.calendarToday, 'la date ne bouge pas tant que le choix attend');
      }
      assert.equal(refus.ok, false);
      assert.match(refus.error, /imprévu/i);
      assert.equal(jeu.brut('imprevu_decider', { id: a.id, choix: 'forfait' }).ok, false);
      const avant = etat(vm);
      const choix = a.choix[type === 'gel' ? 1 : 2];
      m = jeu.call('imprevu_decider', { id: a.id, choix: choix.id });
      assert.equal(m.clubLife.imprevus.attente, null);
      assert.equal(dossier(vm).choisi.id, choix.id);
      if (type === 'car') {
        // Séance faite avant le coup d'envoi : la fraîcheur des 23 doit quand même être entamée au match.
        m = jeu.regler(m);
        if (!vm('S.trained')) m = jeu.regler(jeu.call('train'));
        if (!m.selection.valid) m = jeu.call('auto_lineup');
        const total = () => vm('S.clubs[S.club].players.filter(p=>[...S.lineup,...S.reserves].includes(p.id)).reduce((n,p)=>n+p.condition,0)');
        const frais = total();
        const depart = jeu.brut('begin_match');
        assert.equal(depart.ok, true, depart.error);
        m = depart.model;
        assert.ok(total() <= frais - 23, `fraîcheur des 23 entamée au coup d’envoi (${frais} puis ${total()})`);
      }
      m = jusqu(jeu, vm, m, () => dossier(vm).etat === 'clos');
      // Le résultat et la facture arrivent en Réception (courrier affiché par le jeu), pas dans une boîte cachée.
      m = jeu.regler(m);
      const recus = JSON.parse(vm("JSON.stringify(S.clubMail.mails.filter(x=>x.type.startsWith('imprevu_')).map(x=>x.type))"));
      assert.ok(recus.includes('imprevu_verdict'), 'courrier du résultat');
      if (type !== 'polemique') assert.ok(recus.includes('imprevu_facture'), 'courrier de la facture');
      const lus = m.clubLife.clubMail.mails.filter(x => /imprevu_/.test(x.type));
      if (type === 'car') {
        const h = m.meta.horloge.courriers;
        for (const x of lus) assert.ok(h[x.id] > a.heure, `courrier « ${x.sujet} » daté ${h[x.id]}, après l’arrêt de ${a.heure}`);
      }
      assert.ok(lus.length >= 1 && lus.every(x => x.sujet && x.corps && x.expediteur && !/[{}]/.test(x.sujet + x.corps + x.expediteur)), JSON.stringify(lus));
      assert.equal(dossier(vm).etat, 'clos');
      const apres = etat(vm);
      if (type === 'polemique') assert.notDeepEqual([apres.moral, apres.fans, apres.presse], [avant.moral, avant.fans, avant.presse]);
      else assert.ok(vm('S.ledger.filter(l=>/Imprévu/.test(l.title)).length') > 0, 'la facture est au livre des comptes');
    } finally { jeu.fermer(); }
  });
}
