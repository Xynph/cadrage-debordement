'use strict';
// Menu des carrières, profil refusé (trop volumineux ou illisible) : la liste répond sans erreur et toujours la même
// (pas de boucle à l'Accueil), « Ouvrir » et « Nouvelle carrière » disent la cause en clair, et rien ne bouge sur le
// disque : profil, carrière rangée, secours et journal gardent leurs octets.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { createBridge } = require('../native/engine/worker.cjs');
const { LIMITS } = require('../native/engine/profile-safety.cjs');
const slots = require('../native/engine/career-slots.cjs');

const TEXTES = {
  volumineux: 'Sauvegarde trop volumineuse : la dernière sauvegarde est conservée.',
  illisible: 'Sauvegarde illisible : la dernière sauvegarde est conservée.',
};
const PROFILS = {
  // Profil sans carrière ouverte, porté au-delà du plafond par des espaces JSON valides.
  volumineux: file => {
    fs.writeFileSync(file, JSON.stringify({ protocol: 1, seed: 7, clock: 1794315600000, store: { 'reglage-joueur': 'garde' } }));
    fs.appendFileSync(file, ' '.repeat(LIMITS.profile + 1 - fs.statSync(file).size));
  },
  // Profil coupé au milieu de l'écriture.
  illisible: file => fs.writeFileSync(file, '{"protocol":1,"seed":7,"clock":1794315600000,"store":{"bdt-v1":"{\\"clubs'),
};
// Octets de chaque fichier du dossier du profil (sous-dossiers compris).
function disque(dir) {
  const octets = {};
  for (const nom of fs.readdirSync(dir, { recursive: true })) {
    const fichier = path.join(dir, nom);
    if (fs.statSync(fichier).isFile()) octets[nom] = fs.readFileSync(fichier).toString('base64');
  }
  return octets;
}

for (const cause of ['volumineux', 'illisible']) {
  test('profil ' + cause + ' : liste stable, cause en clair, disque intact', () => {
    const temp = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-menu-refuse-liste-'));
    const dir = path.join(temp, 'PrototypeGodot');
    const file = path.join(dir, 'donnees.json');
    let jeu = null;
    try {
      // Une carrière rangée, puis le profil refusé, avec le secours et le journal d'actions de la dernière sauvegarde.
      fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(file, JSON.stringify({ protocol: 1, seed: 7, clock: 1794315600000, store: { 'bdt-v1': JSON.stringify({ clubs: [{ name: 'Rangé' }], club: 0, season: 2, round: 5 }) } }));
      const id = slots.stash(dir);
      assert.ok(id, 'carrière rangée');
      PROFILS[cause](file);
      fs.writeFileSync(path.join(dir, 'donnees-precedentes.json'), '{"protocol":1,"secours":true}');
      const journal = '{"journal":1,"base":"' + 'a'.repeat(64) + '"}\n{"c":"set_tactics","p":{},"k":1,"s":1,"e":2}\n';
      fs.writeFileSync(path.join(dir, 'journal-actions.jsonl'), journal);

      jeu = ouvrir({ dataDir: temp, journal: true, testVm: true, leanModel: true });
      assert.equal(jeu.call('snapshot').meta.recoveryRequired, true, 'profil refusé par le moteur');
      // Le moteur garde le journal d'un profil à récupérer sous un autre nom, octets inchangés.
      assert.ok(fs.readdirSync(dir).some(nom => /^journal-.*\.jsonl$/.test(nom) && fs.readFileSync(path.join(dir, nom), 'utf8') === journal), 'journal conservé');
      const avant = disque(dir);
      const host = { bridge: jeu.bridge, options: { dataDir: dir }, create: createBridge };
      let requete = 300;
      const commander = (action, charge = {}) => slots.command({ id: ++requete, payload: { action, ...charge } }, host);

      // « Mes carrières » : la liste répond sans erreur, trois fois de suite la même.
      for (let fois = 0; fois < 3; fois++) {
        const liste = commander('list');
        assert.equal(liste.ok, true, liste.error);
        assert.equal(liste.error, undefined);
        assert.deepEqual(liste.careerSlots, { active: null, saved: slots.list(dir) });
        assert.deepEqual(liste.careerSlots.saved.map(slot => slot.id), [id], 'carrière rangée listée');
      }

      // « Ouvrir » et « Nouvelle carrière » : refus avec la cause en clair, la liste reste affichable.
      for (const [action, charge] of [['open', { id }], ['new', {}]]) {
        const reponse = commander(action, charge);
        assert.equal(reponse.ok, false);
        assert.equal(reponse.error, TEXTES[cause], action);
        assert.deepEqual(reponse.careerSlots.saved.map(slot => slot.id), [id], action + ' : carrière rangée listée');
      }
      assert.equal(commander('list').ok, true, 'liste toujours disponible après les refus');

      assert.deepEqual(disque(dir), avant, 'profil, carrière rangée, secours et journal inchangés');
    } finally {
      jeu?.fermer();
      fs.rmSync(temp, { recursive: true, force: true });
    }
  });
}
