'use strict';
// Négociation des contrats du staff (maquette B) : réponses, contre-offres, rupture, signature, budget, clauses, rejeu.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const Monde = require('./helpers/carriere-monde.cjs');
const nego = require('../native/engine/staff-negociation.cjs');

const demande = { salaire: 1000, saisons: 2, prime: 2000, clauses: ['maintien'] };
const caractere = temperament => ({ temperament, priorite: 'salaire', renew: false });
const offre = (salaire, saisons = 2, prime = 2000, clauses = ['maintien']) => ({ salaire, saisons, prime, clauses });

test('Réponses : accord à sa demande, contre-offre entre les deux, rupture si trop bas ou à la quatrième offre', () => {
  const m = nego.factory();
  for (const t of ['exigeant', 'pose', 'ambitieux', 'loyal']) {
    assert.equal(m.repondre('a', caractere(t), demande, demande, offre(1000), 1, 3).issue, 'accord', t);
    const r = m.repondre('a', caractere(t), demande, demande, offre(880, 2, 1000), 1, 3);
    assert.equal(r.issue, 'contre', t + ' : contre-offre');
    assert.ok(r.contre.salaire < demande.salaire && r.contre.salaire > 880, t + ' : il descend sans rejoindre ton offre (' + r.contre.salaire + ')');
    assert.ok(r.contre.prime <= demande.prime && r.contre.prime >= 1000);
    // Reprendre sa contre-offre à l'identique est toujours accepté, même à la dernière offre.
    assert.equal(m.repondre('a', caractere(t), demande, r.contre, r.contre, 4, 1).issue, 'accord');
    assert.equal(m.repondre('a', caractere(t), demande, demande, offre(880, 2, 1000), 4, 3).issue, 'rupture', 'quatrième offre refusée');
    assert.equal(m.repondre('a', caractere(t), demande, demande, offre(500, 1, 0, []), 1, 2).issue, 'rupture', 'offre indécente');
    // Il ne descend jamais sous sa limite, même après des contre-offres répétées.
    let a = demande, humeur = 3;
    for (let n = 1; n < 4; n++) { const k = m.repondre('b', caractere(t), demande, a, offre(900, 2, 1500), n, humeur); if (k.issue !== 'contre') break; a = k.contre; humeur = k.humeur; }
    assert.ok(a.salaire >= 850, t + ' : plancher tenu (' + a.salaire + ')');
  }
  assert.deepEqual(m.repondre('a', caractere('pose'), demande, demande, offre(880), 1, 3), m.repondre('a', caractere('pose'), demande, demande, offre(880), 1, 3), 'déterministe');
});

const charge = (jeu, expression) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expression + ')'));
const lecture = model => model.clubLife.staffNegociation;
const commande = (model, staffId, extra = {}) => ({ confirmed: true, context: lecture(model).context, staffId, ...extra });
const termes = o => ({ salaire: o.salaire, saisons: o.saisons, prime: o.prime, clauses: o.clauses });

function candidats(model) {
  const v = lecture(model), libres = model.clubLife.staffCareer.candidates;
  return libres.filter(p => v.membres[p.id]?.demande && !v.dossiers[p.id]);
}

test('Club pauvre : chaque membre en poste se reconduit à ce qu’il coûte déjà, sans passer en contrats payés', { timeout: 900000 }, () => {
  // Trésorerie posée hors commande : la mémoire des projections ne le verrait pas.
  const jeu = Monde.ouvrir({ testVm: true, memoDomains: false });
  try {
    Monde.creer(jeu, 103);
    jeu.bridge.vm.run('S.clubs[S.club].cash=40000');
    let model = jeu.call('snapshot');
    const equipe = () => model.clubLife.staffCareer.teams.find(t => t.id === model.club.id).members.filter(p => lecture(model).membres[p.id]?.renew && !lecture(model).dossiers[p.id]);
    const total = equipe().length;
    assert.ok(total >= 10, 'une équipe à prolonger');
    const paie = () => charge(jeu, '[budgetStaff(club()),S.clubs[S.club].cash,S.staffEmployment===undefined]');
    const avant = paie();
    assert.equal(equipe().filter(p => lecture(model).membres[p.id].reconduction).length, total, 'aucune demande à sa portée');
    for (const p of equipe()) {
      const m = lecture(model).membres[p.id];
      model = jeu.call('staff_nego_offre', commande(model, p.id, { salaire: m.actuel, saisons: m.saisonsMin, prime: 0, clauses: [] }));
      assert.equal(lecture(model).dossiers[p.id].statut, 'accord', p.id);
      assert.equal(charge(jeu, 'S.staffCareer.people.flat().find(q=>q.id===' + JSON.stringify(p.id) + ').contractEnd'), model.meta.season + m.saisonsMin - 1);
    }
    const apres = paie();
    assert.deepEqual(apres.slice(1), [40000, true], 'ni débit ni contrat payé');
    assert.equal(apres[0].annuel, avant[0].annuel, 'même masse de staff');
    // Au-dessus du coût actuel : toujours refusé faute de réserve.
    const autre = candidats(model)[0];
    assert.match(jeu.brut('staff_nego_offre', commande(model, autre.id, termes(lecture(model).membres[autre.id].demande))).error, /réserve/);
    // Club déjà passé en contrats payés : la reconduction écrit le contrat au montant déjà payé.
    jeu.bridge.vm.run('S.clubs[S.club].cash=5000000');
    model = jeu.call('snapshot');
    const libre = candidats(model).sort((a, b) => a.level - b.level)[0];
    model = jeu.call('staff_nego_offre', commande(model, libre.id, termes(lecture(model).membres[libre.id].demande)));
    jeu.bridge.vm.run('delete S.staffNegociation;S.staffCareer.people.flat().filter(p=>p.clubId===S.club&&p.id!==' + JSON.stringify(libre.id) + ').forEach(p=>p.contractEnd=S.season);S.clubs[S.club].cash=40000');
    model = jeu.call('snapshot');
    const membre = equipe().find(p => p.id !== libre.id), m = lecture(model).membres[membre.id];
    model = jeu.call('staff_nego_offre', commande(model, membre.id, { salaire: m.actuel, saisons: m.saisonsMin, prime: 0, clauses: [] }));
    assert.equal(lecture(model).dossiers[membre.id].statut, 'accord');
    const contrat = charge(jeu, '[S.staffEmployment.contracts.find(c=>c.staffId===' + JSON.stringify(membre.id) + ').salary,nativeSystems.domain("staffEmployment").bareme(S,S.staffCareer.people.flat().find(p=>p.id===' + JSON.stringify(membre.id) + ')).actuel]');
    assert.equal(contrat[0], contrat[1], 'payé comme avant');
    assert.equal(charge(jeu, 'S.clubs[S.club].cash'), 40000);
  } finally { jeu.fermer(); }
});

test('Carrière Monde : embauche à plusieurs tours, budget, clauses, prolongation, rupture et rejeu identique', { timeout: 900000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-nego-'));
  const options = { testVm: true, journal: true, savePolicy: 'mois' };
  // Carrière créée puis fermée (sauvegarde complète) : les décisions suivantes vont au journal.
  const creation = Monde.ouvrir({ dataDir: dir, ...options });
  try { Monde.creer(creation, 0); } finally { creation.bridge.close(); }
  const jeu = Monde.ouvrir({ dataDir: dir, ...options });
  let fermee = false;
  try {
    let model = jeu.call('snapshot');
    assert.equal(lecture(model).available, true);
    assert.equal(charge(jeu, 'S.staffNegociation===undefined'), true, 'rien n’est écrit sans négociation');
    // La limite cachée n'est jamais servie à l'écran.
    assert.doesNotMatch(JSON.stringify(lecture(model)), /seuil|plancher|limite/);

    // 1. Embauche : offre basse, contre-offre, puis accord sur sa dernière demande.
    const cible = candidats(model).sort((a, b) => a.level - b.level)[0];
    assert.ok(cible, 'un candidat libre');
    let fiche = lecture(model).membres[cible.id];
    assert.equal(fiche.priorite, '', 'sa priorité se découvre après sa première réponse');
    const basse = { salaire: Math.round(fiche.demande.salaire * .86 / 10) * 10, saisons: fiche.demande.saisons, prime: 0, clauses: [] };
    model = jeu.call('staff_nego_offre', commande(model, cible.id, basse));
    let dossier = lecture(model).dossiers[cible.id];
    assert.equal(dossier.statut, 'ouvert');
    assert.deepEqual(dossier.fil.map(e => e.type), ['demande', 'offre', 'contre']);
    assert.notEqual(lecture(model).membres[cible.id].priorite, '');
    assert.ok(['proche', 'moyen', 'loin'].includes(dossier.accord));
    const contre = dossier.fil.at(-1);
    const avant = charge(jeu, '{cash:S.clubs[S.club].cash,niveau:S.staffCareer.people.flat().find(p=>p.id===' + JSON.stringify(cible.id) + ').level}');
    const signee = { ...termes(contre), clauses: ['formation', 'maintien', 'relegation'] };
    model = jeu.call('staff_nego_offre', commande(model, cible.id, signee));
    assert.equal(lecture(model).dossiers[cible.id].statut, 'accord');
    const apres = charge(jeu, '{cash:S.clubs[S.club].cash,membre:S.staffCareer.people.flat().find(p=>p.id===' + JSON.stringify(cible.id) + '),contrat:S.staffEmployment.contracts.find(c=>c.staffId===' + JSON.stringify(cible.id) + '),paies:wageForecastWeeks(S),paie:nativeSystems.domain("staffEmployment").payrollForecast(S,S.club)}');
    assert.equal(apres.membre.clubId, model.club.id);
    assert.equal(avant.cash - apres.cash, signee.prime + 4 * signee.salaire, 'prime et formation débitées');
    assert.equal(apres.membre.level, Math.min(85, avant.niveau + 2), 'la formation compte dans le niveau');
    assert.equal(apres.contrat.salary, Math.round(signee.salaire * 52 / apres.paies), 'montant libre payé tel quel');
    assert.deepEqual(apres.contrat.nego, { prime: signee.prime, clauses: signee.clauses, hebdo: signee.salaire });
    assert.ok(apres.paie.hebdo >= apres.contrat.salary, 'la paie du club compte le contrat');
    const employe = model.clubLife.staffEmployment.own.find(p => p.id === cible.id);
    assert.equal(employe.displayPaidSalary, signee.salaire, 'salaire affiché = salaire négocié');
    assert.equal(jeu.brut('staff_nego_offre', commande(model, cible.id, signee)).ok, false, 'dossier clos');

    // 2. Prolongation d'un membre en poste, acceptée à sa demande.
    const membre = candidats(model).length && model.clubLife.staffCareer.teams.find(t => t.id === model.club.id).members.find(p => lecture(model).membres[p.id]?.renew && !lecture(model).dossiers[p.id]);
    assert.ok(membre, 'un membre prolongeable');
    fiche = lecture(model).membres[membre.id];
    model = jeu.call('staff_nego_offre', commande(model, membre.id, termes(fiche.demande)));
    assert.equal(lecture(model).dossiers[membre.id].statut, 'accord');
    assert.equal(charge(jeu, 'S.staffCareer.people.flat().find(p=>p.id===' + JSON.stringify(membre.id) + ').contractEnd'), model.meta.season + fiche.demande.saisons - 1);

    // 3. Rupture : avec d'autres clubs intéressés il signe ailleurs, sinon il reste libre.
    const convoite = candidats(model).find(p => lecture(model).membres[p.id].rivaux > 0);
    const seul = candidats(model).find(p => lecture(model).membres[p.id].rivaux === 0);
    assert.ok(convoite && seul, 'les deux cas existent sur le marché');
    for (const p of [convoite, seul]) model = jeu.call('staff_nego_rompre', commande(model, p.id));
    const clubs = charge(jeu, '[' + [convoite, seul].map(p => 'S.staffCareer.people.flat().find(q=>q.id===' + JSON.stringify(p.id) + ').clubId').join(',') + ']');
    assert.ok(clubs[0] !== null && clubs[0] !== model.club.id, 'parti chez un rival');
    assert.equal(clubs[1], null, 'resté libre');
    assert.equal(lecture(model).dossiers[convoite.id].rival, clubs[0]);
    assert.equal(jeu.brut('staff_nego_offre', commande(model, seul.id, termes(lecture(model).membres[seul.id].demande))).ok, false, 'plus de discussion cette saison');

    // 4. Trésorerie : une prime impayable est refusée sans rien écrire.
    const riche = candidats(model)[0], f = lecture(model).membres[riche.id];
    jeu.bridge.vm.run('globalThis.__cash=S.clubs[S.club].cash;S.clubs[S.club].cash=50000;');
    const refus = jeu.brut('staff_nego_offre', commande(model, riche.id, termes(f.demande)));
    assert.equal(refus.ok, false);
    assert.match(refus.error, /réserve/);
    jeu.bridge.vm.run('S.clubs[S.club].cash=globalThis.__cash;');
    assert.equal(charge(jeu, 'S.staffNegociation.dossiers.some(d=>d.staffId===' + JSON.stringify(riche.id) + ')'), false);

    // 5. Rejeu : le journal rejoue les négociations à l'identique.
    const photo = 'JSON.stringify([S.staffNegociation,S.staffEmployment,S.staffCareer.people,S.clubs[S.club].cash])';
    const attendu = jeu.bridge.vm.run(photo);
    const lignes = fs.readFileSync(path.join(dir, 'PrototypeGodot', 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(JSON.parse);
    const decisions = lignes.filter(l => String(l.c).startsWith('staff_nego_'));
    assert.ok(decisions.length >= 5, 'les décisions sont au journal');
    const copie = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-nego-rejeu-'));
    fs.cpSync(dir, copie, { recursive: true });
    fs.rmSync(path.join(copie, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu.bridge.close(); fermee = true;
    const rejeu = Monde.ouvrir({ dataDir: copie, ...options });
    try {
      rejeu.call('snapshot');
      assert.equal(rejeu.bridge.vm.run(photo), attendu, 'carrière rejouée à l’identique');
      // 6. Fin de saison : prime de maintien payée, ou départ libre à la relégation.
      const id = JSON.stringify(cible.id), solde = () => charge(rejeu, 'S.clubs[S.club].cash');
      // La fin de saison passe bien par la clôture des clauses (sans jouer la saison : appel refusé en cours de championnat).
      const lu = rejeu.bridge.vm.run('(()=>{const o=nativeStaffWageBudget;let n=0;nativeStaffWageBudget={...o,echelleStaff:d=>(n++,o.echelleStaff(d))};try{advanceSeason();}catch(e){}nativeStaffWageBudget=o;return n;})()');
      assert.ok(lu >= 1, 'fin de saison branchée');
      const depart = solde();
      rejeu.bridge.vm.run('nativeSystems.domain("staffNegociation").cloture(S,{club:S.club,completed:S.season,relegue:false})');
      const primes = charge(rejeu, 'S.staffEmployment.contracts.filter(c=>c.nego&&c.nego.clauses.includes("maintien")).map(c=>c.nego.hebdo)');
      assert.ok(primes.includes(signee.salaire));
      assert.equal(depart - solde(), 6 * primes.reduce((a, b) => a + b, 0), 'prime de maintien');
      rejeu.bridge.vm.run('S.staffEmployment.contracts.find(c=>c.staffId===' + id + ').endSeason=S.season+1;S.staffCareer.people.flat().find(p=>p.id===' + id + ').contractEnd=S.season+1;');
      rejeu.bridge.vm.run('nativeSystems.domain("staffNegociation").cloture(S,{club:S.club,completed:S.season,relegue:true})');
      assert.equal(charge(rejeu, 'S.staffCareer.people.flat().find(p=>p.id===' + id + ').clubId'), null, 'libre après la relégation');
      assert.equal(charge(rejeu, 'S.staffEmployment.contracts.some(c=>c.staffId===' + id + ')'), false);
    } finally { rejeu.bridge.close(); fs.rmSync(copie, { recursive: true, force: true }); }
  } finally { if (!fermee) jeu.bridge.close(); fs.rmSync(dir, { recursive: true, force: true }); }
});
