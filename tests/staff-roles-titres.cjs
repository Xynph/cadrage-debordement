'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const completion = require('../native/engine/staff-completion.cjs');
const { inflate } = require('../native/engine/save-compression.cjs');
const { signerExport } = require('./helpers/signature-export.cjs');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const COLOMIERS = 17;
const TITRE = 'Responsable du recrutement';
const options = { hebdomadaire: true, testVm: true, leanModel: true, seed: 4242 };
const normalise = title => completion.norm(title).replace(/&/g, ' et ').replace(/[“”‘’"]/g, '').replace(/\s+/g, ' ').trim();
// Relevé V2, indépendamment de la règle de classement de la carrière.
const audites = {
  scout: [TITRE, 'Talent Identification Manager'],
  assistant: ['Assistente allenatore'],
  analyst: ['Chargé des datas'],
  coach: [
    'Allenatore Attacco', 'Allenatore Difesa', 'Allenatore Mischia',
    'Allenatore degli avanti e della mischia', "Allenatore dell'attacco e dei trequarti",
    'Allenatore della difesa e dei punti di incontro', 'Allenatore della rimessa laterale',
    'Animation offensive et lignes arrière', 'Attack and skills (published remit)', 'Attaque', 'Avants',
    'Capo allenatore', 'Consultant attitude aux contacts', 'Entraîneur - ÉQUIPE PRO', 'Intervenant Skills',
    'Intervenant spécifique, attitudes au contact', 'Jeu offensif et lignes arrières', 'Kicking Consultant',
    "Responsable de l'attaque", 'Skills individuels', 'Mindset Coach', 'Skills and Contact Coach', 'Entraîneurs / Consultants',
  ],
  support: ['Assistant Kitman', 'Communications Manager', 'Medical Secretary'],
  medical: ['Dentiste', 'Ortopedico', 'Podologue', 'Podologo', 'Junior Academy Therapist', 'Lead Academy Therapist'],
  fitness: ['Applied Performance Sports Scientist', 'Performance Scientist', 'Sports Science Technician',
    'Sports Science Coordinator', 'Sports Scientist', 'Responsabile preparazione fisico-atletica'],
  formation: ['Head of Junior Rugby'],
};
const attendus = new Map(Object.entries(audites).flatMap(([role, titres]) => titres.map(titre => [normalise(titre), role])));
const ambigus = new Set([
  'Talent Identification & Development Manager', 'Directeur sportif adjoint', 'Academy Nutritionist', 'Pathway Nutritionist',
  'Massage Therapist', 'Masseur', 'Responsabile return-to-play', 'General Manager of Performance',
  'General Manager, High Performance', 'Personal Development Manager',
  'Professional Development Manager', 'Exercise specialist', 'Senior Therapist', 'Team Assistant', 'Assistant Manager',
  'Manager Assistant', 'Pôle Performance', 'Head of Rugby', 'Head of Talent Management', 'Head of Athlete Health and Development',
  'Head of Culture and Technical Director', 'Development Director', 'Skills and Performance Coach',
  'Clinical & Performance Psychologist Coach', 'Manager - Directeur sportif', 'General Manager', 'General Manager Professional Rugby',
  'Rugby General Manager', 'Rugby Manager', 'Athlete Development Coach', 'Development and Transition Coach', 'Analyste / recrutement',
].map(normalise));

function ancienneVersion(staff, emploi, membres, id) {
  const cibles = staff.targets[COLOMIERS].roles;
  for (const role of Object.keys(cibles)) cibles[role] = 0;
  for (const source of membres) {
    if (source.historical === true) continue;
    const role = completion.role(source.role);
    cibles[role]++;
    const p = staff.people.flat().find(q => q.sourceStaffId === source.id);
    if (p) p.role = role;
  }
  const contrat = emploi.contracts.find(c => c.staffId === id);
  // Contrat signé à l'ancien barème : forme historique complète, sans le barème normal du staff.
  delete contrat.wageBasis;
  Object.assign(contrat, { role: 'coach', salary: 500 });
}

test('Monde : le staff exerce les fonctions annoncées, même après reprise', async t => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-staff-titres-'));
  let jeu = ouvrir({ ...options, dataDir });
  try {
    const lire = expr => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${expr})`));
    creer(jeu, COLOMIERS);
    assert.equal(jeu.bridge.vm.run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const vue = lire('CDStaffCareer.project()');
    const colomiers = vue.teams.find(t => t.id === COLOMIERS);
    assert.match(colomiers.name, /Colomiers/);
    const faure = colomiers.members.find(p => p.roleLabel === TITRE);
    assert.ok(faure, TITRE);

    await t.test('La recherche de Colomiers part et coûte 5 000 €', () => {
      const cash = jeu.bridge.vm.run('club().cash');
      const r = jeu.brut('scout_mission', { family: 7, position: 12, role: 'centre-perceur', priority: 'standard',
        minNote: 0, minPotential: 0, minAge: 18, maxAge: 30, budget: 10000000, maxWage: 100000,
        confirmed: true, scouts: [faure.id] });
      const debit = cash - jeu.bridge.vm.run('club().cash');
      console.log(`Colomiers : ${faure.role}, mission ${r.ok ? 'acceptée' : r.error}, débit ${debit} €`);
      assert.equal(r.ok, true, r.error);
      assert.equal(debit, 5000);
      // Recherche « comme FM » (marque rechercheFM) : rangée dans S.rechercheFM, confiée au recruteur choisi.
      assert.equal(jeu.bridge.vm.run('S.rechercheFM.recherches.length'), 1);
      assert.deepEqual(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.rechercheFM.recherches[0].cible.scouts)')), [faure.id]);
    });

    await t.test('L’intitulé mixte de Paris garde son rôle', () => {
      const paris = vue.teams.find(t => /Paris Deux-Rives/.test(t.name));
      const p = paris.members.find(p => p.roleLabel === 'Analyste / recrutement');
      assert.equal(p?.role, 'analyst');
    });

    await t.test('L’entraîneur principal de la direction reste l’entraîneur principal', () => {
      const tete = id => lire(`(()=>{const c=S.clubDirections?.clubs?.[${id}]?.coach;const p=S.staffCareer.people.flat().find(q=>q.id===c?.id);return p?.roleLabel??null;})()`);
      assert.equal(tete(COLOMIERS), 'Entraîneur principal et en charge des arrières');
      assert.match(tete(50) ?? '', /^capo allenatore$/i);
      assert.match(tete(51) ?? '', /^capo allenatore$/i);
    });

    await t.test('Les titres non ambigus concordent dans les 116 clubs et chez les candidats', () => {
      assert.equal(vue.teams.length, 116);
      assert.ok(vue.candidates.length > 0);
      const personnes = vue.teams.flatMap(t => t.members).concat(vue.candidates);
      const ecarts = personnes.filter(p => {
        const titre = normalise(p.roleLabel);
        return !ambigus.has(titre) && p.role !== (attendus.get(titre) ?? completion.role(p.roleLabel));
      });
      console.log(`Monde : ${ecarts.length} titre(s) sans ambiguïté en écart`);
      assert.equal(ecarts.length, 0, ecarts.slice(0, 3).map(p => `${p.roleLabel} (${p.role})`).join(', '));
    });

    const emploi = lire("nativeSystems.domain('staffEmployment').project()");
    jeu.call('staff_employment_enable', { confirmed: true, context: emploi.context });
    const devis = lire("nativeSystems.domain('staffEmployment').project().own").find(p => p.id === faure.id);
    jeu.call('staff_employment_adopt', { confirmed: true, context: emploi.context, staffId: faure.id, salary: devis.salary });
    jeu.call('save');

    const fichier = path.join(dataDir, 'PrototypeGodot', 'donnees.json');
    const profil = JSON.parse(fs.readFileSync(fichier, 'utf8'));
    const etat = JSON.parse(profil.store['bdt-v1']);
    const membres = lire('nativeStaffCareerSources[S.commonDatabase.id][S.club].members');
    const ancien = s => ancienneVersion(s.staffCareer, s.staffEmployment, membres, faure.id);
    ancien(etat);
    profil.store['bdt-v1'] = JSON.stringify(etat);

    let document = JSON.parse(jeu.call('export').meta.exportText);
    if (document.exportVersion === 4) document = JSON.parse(inflate(document.data, 64 * 1024 * 1024));
    ancien(document.state);
    const texte = signerExport(document, jeu.bridge.vm);
    const controle = () => {
      const p = lire(`CDStaffCareer.project().teams[${COLOMIERS}].members`).find(p => p.id === faure.id);
      assert.equal(p?.role, 'scout');
      for (const champ of ['roleLabel', 'level', 'salary', 'contractEnd']) assert.equal(p[champ], faure[champ], champ);
      const contrat = lire('S.staffEmployment.contracts').find(c => c.staffId === faure.id);
      assert.equal(contrat.salary, 500);
      assert.equal(contrat.endSeason, faure.contractEnd);
    };
    jeu.fermer();
    fs.writeFileSync(fichier, JSON.stringify(profil));
    jeu = ouvrir({ ...options, dataDir });

    await t.test('Une sauvegarde locale de l’ancienne version se recharge alignée', () => {
      jeu.call('snapshot');
      controle();
      jeu.call('save');
      jeu.fermer();
      jeu = ouvrir({ ...options, dataDir });
      jeu.call('snapshot');
      controle();
    });

    await t.test('Un export signé ancien s’importe et reste aligné à la réimportation', () => {
      jeu.call('import', { text: texte });
      controle();
      jeu.call('import', { text: jeu.call('export').meta.exportText });
      controle();
    });
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
