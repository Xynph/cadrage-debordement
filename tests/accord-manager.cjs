'use strict';
// Accord des textes qui parlent du manager ou s'adressent à lui (identite-manager.cjs, accords-manager.cjs) : formes
// féminines pour une manager ; carrière sans identité ou tenue par un homme : mêmes textes qu'avant, au caractère près.
// Une manager joue la même carrière : seuls des textes changent.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, jouer: jouerMatchs } = require('./helpers/carriere-monde.cjs');
const accords = require('../native/engine/accords-manager.cjs');
const selections = require('../native/engine/international-selections.cjs');

const lire = f => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');

// 1. Chaque phrase accordée reprend mot pour mot une phrase de sa source ; sinon l'accord ne s'appliquerait jamais.
{
  const source = ['dist/press-question-bank.js', 'native/engine/scene-dialogues-bank.json', 'dist/native-scene-dialogues.js',
    'native/engine/conversations-repliques.json', 'native/engine/conversations-staff-repliques.json'].map(lire).join('\n');
  for (const [masculin, feminin] of Object.entries(accords.PHRASES)) {
    assert.ok(source.includes('"' + masculin + '"'), 'phrase absente des sources : ' + masculin);
    assert.notEqual(feminin, masculin, 'forme féminine identique : ' + masculin);
    assert.doesNotMatch(masculin + feminin, /[[\]|]/, 'écriture « [m|f] » mal fermée : ' + masculin);
  }
  const courrier = lire('native/engine/club-mail.json');
  for (const [masculin] of accords.COURRIER) assert.ok(courrier.includes(masculin), 'fragment absent du courrier : ' + masculin);
}

// 2. Offre de sélection.
assert.equal(selections.offerTitle('JPN', 'Japon'), 'Le Japon te veut comme sélectionneur');
assert.equal(selections.offerTitle('JPN', 'Japon', true), 'Le Japon te veut comme sélectionneuse');

// 3. Répliques de Gabi accordées côté Godot : mêmes phrases dans ses bulles.
{
  const bulles = lire('native/godot/guide/dialogues.json'), regles = lire('native/godot/guide/guide_content.gd');
  const paires = [...regles.matchAll(/\t\["([^"]+)", "([^"]+)", (true|false)\],/g)];
  assert.equal(paires.length, 3);
  for (const [, masculin] of paires) assert.ok(bulles.includes(masculin), 'bulle de Gabi absente : ' + masculin);
}

const manager = {
  genre: 'f', prenom: 'Camille', nom: 'Arrabet', naissance: '1981-03-14', nation: 'FRA',
  visage: { type: 'banque', id: 'manager-f15' }, passe: 'pro', poste: 9, diplome: 'avance', rugby: 'large',
  caractere: 'methodique', clubCoeur: null,
};

// Carrière Monde à la semaine : rendez-vous réglés (conférences comprises), préparation puis `matchs` matchs délégués.
// `rapide` : écritures différées, modèle réduit (ni frontière de connaissance ni copie d'annulation) ; même carrière au
// bit près et mêmes textes de la vie du club relevés qu'avec `simulation` (comparé le 07/12/2026 : textes, unités et
// état identiques), deux fois plus vite (109 s → 55 s pour une carrière d'un match).
function jouer(identite, matchs) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
  try {
    const textes = { raisons: [], questions: [], reponses: [], causeries: [], entretiens: [] };
    const relever = model => {
      const vie = model.clubLife || {};
      for (const i of vie.sceneInvitations?.invitations || []) textes.raisons.push(i.reason);
      for (const o of vie.sceneInvitations?.active?.options || []) textes.entretiens.push(o.text);
      for (const o of vie.matchTalks?.scene?.options || []) textes.causeries.push(o.text);
      for (const q of vie.press?.conference?.questions || []) { textes.questions.push(q.question); textes.reponses.push(...q.answers.map(a => a.text)); }
      return model;
    };
    // Chaque modèle rendu par le moteur est relevé, y compris ceux que les helpers traversent.
    const handle = jeu.bridge.handle.bind(jeu.bridge);
    jeu.bridge.handle = requete => { const r = handle(requete); if (r.ok && r.model) relever(r.model); return r; };
    // Câblage : les textes passés par accordTexte sont notés, sans changer ce qu'il rend.
    jeu.bridge.vm.run('var nativeAccordVus=new Set();accordTexte=(base=>texte=>{const rendu=base(texte);nativeAccordVus.add(rendu);return rendu;})(accordTexte);');
    const model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, ...(identite ? { manager: identite } : {}) }));
    jouerMatchs(jeu, model, matchs);
    const vm = code => jeu.bridge.vm.run(code);
    const etat = JSON.parse(vm('JSON.stringify(S)'));
    const vus = new Set(JSON.parse(vm('JSON.stringify([...nativeAccordVus])')));
    for (const cle of ['questions', 'reponses', 'causeries']) for (const t of textes[cle]) {
      if (/^(La semaine dernière|Il y a \d+ semaines), vous/.test(t)) continue; // relance : question accordée, précédée de la citation
      // Une question peut être précédée d'une phrase sur le joueur dont elle parle (press.cjs, LEADS).
      const sansJoueur = cle === 'questions' ? t.slice(t.indexOf('. ') + 2) : t;
      assert.ok(vus.has(t) || vus.has(sansJoueur), cle + ' hors de l’accord : ' + t);
    }
    // Unités dans la VM de la carrière : banques accordées, courrier, conversations.
    const unites = JSON.parse(vm('JSON.stringify({phrases:' + JSON.stringify(Object.keys(accords.PHRASES)) + '.map(accordTexte),'
      + 'courrier:[accordCourrier("Monsieur le manager,"),accordCourrier("il veut sentir que le coach compte sur lui")],'
      + 'repliques:nativeSystems.domain("conversations").choisir([{t:"Comme tu veux, boss. Mais je t’aurai prévenu."}],"x","Franc","neutre",{},[],"k").t})'));
    return { textes, etat, unites };
  } finally { jeu.fermer(); }
}

// Les trois carrières sont indépendantes : chacune dans son processus, en parallèle (durée en CI, 07/12/2026).
const CARRIERES = {
  sans: [null, 1],
  femme: [manager, 1],
  homme: [{ ...manager, genre: 'h', prenom: 'Camil', visage: { type: 'banque', id: 'manager-h15' } }, 0],
};
if (process.argv[2] === '--carriere') {
  fs.writeFileSync(process.argv[4], JSON.stringify(jouer(...CARRIERES[process.argv[3]])));
  process.exit(0);
}
const { spawn } = require('node:child_process');
const os = require('node:os');
const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-accord-manager-'));
const carriere = nom => new Promise((ok, ko) => {
  const sortie = path.join(dossier, nom + '.json');
  const fils = spawn(process.execPath, [__filename, '--carriere', nom, sortie], { stdio: ['ignore', 'ignore', 'inherit'], windowsHide: true });
  fils.on('error', ko);
  fils.on('exit', code => code === 0 ? ok(JSON.parse(fs.readFileSync(sortie, 'utf8'))) : ko(new Error('carrière ' + nom + ' : code ' + code)));
});
Promise.all(Object.keys(CARRIERES).map(carriere)).then(([sans, femme, homme]) => {
  try { verifier(sans, femme, homme); } finally { fs.rmSync(dossier, { recursive: true, force: true }); }
}).catch(e => { fs.rmSync(dossier, { recursive: true, force: true }); console.error(e); process.exitCode = 1; });

function verifier(sans, femme, homme) {

// Sans identité ou manager homme : les textes des sources, inchangés.
assert.deepEqual(sans.unites.phrases, Object.keys(accords.PHRASES));
assert.deepEqual(sans.unites.courrier, ['Monsieur le manager,', 'il veut sentir que le coach compte sur lui']);
assert.equal(sans.unites.repliques, 'Comme tu veux, boss. Mais je t’aurai prévenu.');
assert.deepEqual(homme.unites, sans.unites);
assert.ok(homme.textes.raisons.length > 0 && homme.textes.raisons.every(r => sans.textes.raisons.includes(r)), 'manager homme : invitations inchangées');
assert.ok(sans.textes.raisons.some(r => r.startsWith('Le nouveau manager prend ses fonctions')), 'invitations d’arrivée au masculin');
// Manager femme : formes féminines.
assert.deepEqual(femme.unites.phrases, Object.values(accords.PHRASES));
assert.deepEqual(femme.unites.courrier, ['Madame la manager,', 'il veut sentir que la coach compte sur lui']);
assert.equal(femme.unites.repliques, 'Comme tu veux, boss. Mais je t’aurai prévenue.');
assert.ok(femme.textes.raisons.some(r => r.startsWith('La nouvelle manager prend ses fonctions')), 'invitations d’arrivée au féminin');
assert.ok(!femme.textes.raisons.some(r => r.includes('Le nouveau manager')));
assert.ok(sans.textes.questions.length > 0 && femme.textes.questions.length === sans.textes.questions.length, 'conférences relevées');
assert.ok(sans.textes.causeries.length > 0, 'causeries relevées');
// Tout texte relevé : celui d'un homme, ou sa forme accordée.
for (const cle of ['questions', 'reponses', 'causeries', 'entretiens'])
  assert.deepEqual(femme.textes[cle], sans.textes[cle].map(t => accords.PHRASES[t] ?? t), cle);
console.log('textes accordés relevés en jeu :', ['questions', 'reponses', 'causeries', 'entretiens']
  .reduce((n, cle) => n + femme.textes[cle].filter((t, i) => t !== sans.textes[cle][i]).length, 0));

// Même carrière : hors identité, l'état de la manager ne diffère que par des textes accordés.
{
  const retour = [['La nouvelle manager', 'Le nouveau manager'], ['Choix de la manager', 'Choix du manager'],
    ...Object.entries(accords.PHRASES).map(([m, f]) => [f, m]), ...accords.COURRIER.map(([m, f]) => [f, m])];
  const etat = femme.etat;
  delete etat.identiteManager;
  let texte = JSON.stringify(etat);
  for (const [feminin, masculin] of retour) texte = texte.split(feminin).join(masculin);
  assert.deepEqual(JSON.parse(texte), sans.etat, 'une manager joue la même carrière');
}
console.log('accord-manager : ok');
}
