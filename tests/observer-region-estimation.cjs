'use strict';
// Observer la région (Centre de formation › Filières, 08/12/2026) : jamais payé sans effet. Le 1er passage donne une estimation du
// staff (fourchette, jamais la vraie valeur) à trois jeunes ; un nouveau passage vise les suivants pas encore estimés, puis affine ;
// plus rien à apprendre : refusé, rien débité, bouton éteint (regionDone). Marque de rejeu `vRegion` : une ligne de journal sans
// marque (ancien moteur) se rejoue comme avant (trois premiers jeunes, aucune estimation), au bit près.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')'));
const etapes = (jeu, ids) => lire(jeu, `(()=>{const m=nativeKnowledge.stages(S);return ${JSON.stringify(ids)}.map(id=>m.get(id)??null)})()`);
const reseau = (jeu, region) => lire(jeu, `(()=>{const n=S.v95to100.network,c=n.feeders.filter(x=>x.region===${JSON.stringify(region)}).map(x=>x.id);return n.players.filter(p=>c.includes(p.clubId)&&p.status==='available').map(p=>({id:p.id,scouted:p.scouted}))})()`);
const etat = jeu => ({ graine: jeu.bridge.vm.seed(), cash: lire(jeu, 'club().cash'), scouts: lire(jeu, 'S.v95to100.scouts'), joueurs: lire(jeu, 'S.v95to100.network.players.map(p=>p.id+":"+p.scouted)'), connaissance: lire(jeu, 'S.playerKnowledge??null') });
const vue = jeu => jeu.call('snapshot').clubLife.academyPathways;
const agir = (jeu, command, payload = {}) => jeu.brut(command, { ...vue(jeu).context, ...payload });
const reussir = (jeu, command, payload) => { const r = agir(jeu, command, payload); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model.clubLife.academyPathways; };
const partie = dataDir => { const jeu = ouvrir({ dataDir, seed: 4242, testVm: true, journal: true, savePolicy: 'mois' }); creer(jeu, 91); return jeu; };
const copier = (de, vers) => { fs.cpSync(de, vers, { recursive: true }); fs.rmSync(path.join(vers, 'PrototypeGodot', 'profil.lock'), { force: true }); };

test('Observer la région : estimation du staff, passages suivants utiles, refus sans débit', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-formation-region-'));
  const jeu = partie(path.join(racine, 'jeu'));
  try {
    reussir(jeu, 'academy_activate', { confirmed: true });
    const region = lire(jeu, 'S.v95to100.region');
    const pool = reseau(jeu, region);
    assert.ok(pool.length >= 4, 'assez de jeunes dans la région : ' + pool.length);
    assert.ok(pool.every(x => x.scouted === 0), 'personne d’observé au départ');
    assert.ok(!(vue(jeu).regionDone || []).includes(region), 'bouton allumé au départ');
    // 1er passage : trois jeunes, chacun avec une estimation (fourchette) du staff, jamais la vraie note.
    let cash = vue(jeu).cash, ap = reussir(jeu, 'academy_discover', { region, confirmed: true });
    assert.ok(ap.cash < cash, '1er passage payé');
    const premiers = reseau(jeu, region).filter(x => x.scouted > 0).map(x => x.id);
    assert.equal(premiers.length, 3, 'trois jeunes observés');
    assert.deepEqual(etapes(jeu, premiers), ['observed', 'observed', 'observed'], 'estimation du staff pour chacun');
    for (const id of premiers) {
      const vu = ap.prospects.find(x => x.id === id);
      assert.ok(vu, 'jeune visible dans les filières');
      assert.equal(vu.rating, null, 'jamais la vraie note');
      assert.ok(vu.ratingRange && vu.ratingRange.max > vu.ratingRange.min, 'fourchette estimée de la note');
    }
    // 2e passage : les jeunes suivants, pas les mêmes.
    cash = ap.cash; ap = reussir(jeu, 'academy_discover', { region, confirmed: true });
    assert.ok(ap.cash < cash, '2e passage payé');
    const seconds = reseau(jeu, region).filter(x => x.scouted > 0 && !premiers.includes(x.id)).map(x => x.id);
    assert.equal(seconds.length, Math.min(3, pool.length - 3), 'de nouveaux jeunes observés');
    assert.ok(etapes(jeu, seconds).every(x => x === 'observed'), 'avec leur estimation');
    // Région réduite aux trois premiers (les autres ont signé ailleurs) : le passage suivant affine leur estimation.
    const autres = pool.map(x => x.id).filter(id => !premiers.includes(id));
    jeu.bridge.vm.run(`for(const p of S.v95to100.network.players)if(${JSON.stringify(autres)}.includes(p.id))p.status='joined-rival';`);
    assert.ok(!(vue(jeu).regionDone || []).includes(region), 'encore des estimations à affiner');
    cash = vue(jeu).cash; ap = reussir(jeu, 'academy_discover', { region, confirmed: true });
    assert.ok(ap.cash < cash, '3e passage payé');
    assert.deepEqual(etapes(jeu, premiers), ['deep', 'deep', 'deep'], 'estimation affinée');
    // Changement visible : chacun passe à deux observations (cran de l'écran, projet débloqué), comme une 2e observation individuelle.
    assert.deepEqual(premiers.map(id => ap.prospects.find(x => x.id === id).scouted), [2, 2, 2], 'affinage visible : deux observations');
    assert.deepEqual([...ap.regionDone].sort(), [...ap.regions].sort(), '3 passages de la saison : tous les boutons éteints');
    // Plus rien à apprendre : refusé, rien débité (limite de 3 passages remise à zéro pour isoler la règle).
    jeu.bridge.vm.run('S.v95to100.scouts=0');
    assert.ok(vue(jeu).regionDone.includes(region), 'plus rien de visible à apprendre : bouton éteint');
    assert.ok(vue(jeu).regionDone.length < vue(jeu).regions.length, 'les autres régions restent ouvertes');
    const avant = etat(jeu), r = agir(jeu, 'academy_discover', { region, confirmed: true });
    assert.equal(r.ok, false, 'commande refusée');
    const apres = etat(jeu);
    assert.equal(apres.cash, avant.cash, 'rien débité');
    assert.equal(apres.scouts, 0, 'aucun passage compté');
    assert.deepEqual(apres.connaissance, avant.connaissance, 'aucune estimation de plus');
  } finally { jeu.fermer(); fs.rmSync(racine, { recursive: true, force: true }); }
});

test('Observer la région : lignes marquées rejouées à l’identique, lignes sans marque vRegion rejouées comme l’ancien moteur', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-formation-region-'));
  const jouer = (jeu, ancien) => {
    if (ancien) jeu.bridge.vm.run('globalThis.nativeReglesRegionJournal=0');
    reussir(jeu, 'academy_activate', { confirmed: true });
    const region = lire(jeu, 'S.v95to100.region');
    reussir(jeu, 'academy_discover', { region, confirmed: true });
    reussir(jeu, 'academy_discover', { region, confirmed: true });
    if (ancien) jeu.bridge.vm.run('delete globalThis.nativeReglesRegionJournal');
    jeu.call('snapshot');
    return { region, etat: etat(jeu), vus: reseau(jeu, region).filter(x => x.scouted > 0).map(x => x.id) };
  };
  try {
    // Ancien moteur (règle de main) : les mêmes trois jeunes à chaque passage, aucune estimation.
    let jeu = partie(path.join(racine, 'main'));
    let main;
    try { main = jouer(jeu, true); } finally { jeu.fermer(); }
    assert.equal(main.vus.length, 3, 'main : toujours les trois premiers');
    // Moteur actuel : six jeunes estimés, lignes marquées.
    jeu = partie(path.join(racine, 'jeu'));
    let neuf;
    const fichier = d => path.join(racine, d, 'PrototypeGodot', 'journal-actions.jsonl');
    try {
      neuf = jouer(jeu, false);
      assert.ok(fs.readFileSync(fichier('jeu'), 'utf8').includes('"vRegion":1'), 'les nouvelles lignes portent la marque vRegion');
      copier(path.join(racine, 'jeu'), path.join(racine, 'neuf'));
      copier(path.join(racine, 'jeu'), path.join(racine, 'ancien'));
    } finally { jeu.fermer(); }
    assert.ok(neuf.vus.length > 3, 'nouveau moteur : jeunes suivants');
    assert.notDeepEqual(neuf.etat.connaissance, main.etat.connaissance, 'nouveau moteur : estimations');
    // Marque présente : rejeu identique.
    jeu = ouvrir({ dataDir: path.join(racine, 'neuf'), seed: 4242, testVm: true, journal: true, savePolicy: 'mois' });
    try { assert.deepEqual(etat(jeu), neuf.etat, 'journal marqué rejoué à l’identique'); } finally { jeu.fermer(); }
    // Marque retirée (lignes écrites par le moteur de main) : état de l'ancien moteur, au bit près.
    fs.writeFileSync(fichier('ancien'), fs.readFileSync(fichier('ancien'), 'utf8').replaceAll('"vRegion":1,', '').replaceAll(',"vRegion":1', ''));
    assert.ok(!fs.readFileSync(fichier('ancien'), 'utf8').includes('vRegion'), 'marque retirée');
    jeu = ouvrir({ dataDir: path.join(racine, 'ancien'), seed: 4242, testVm: true, journal: true, savePolicy: 'mois' });
    try { assert.deepEqual(etat(jeu), main.etat, 'journal sans marque rejoué comme l’ancien moteur'); } finally { jeu.fermer(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
