'use strict';
// Sauvegarde réelle d'une carrière longue, saison par saison : à partir des points de reprise d'une graine
// (tests/helpers/carriere-reprise.cjs, dossier CD_REPRISES), ouvre un pont NON simulé (vraies écritures), reprend l'état du début
// de chaque saison, mesure « Sauvegarder » (durée, octets de donnees.json et de la copie de secours), la lecture au
// rechargement (nouveau pont sur le même dossier), un export complet (durée, octets) et un import de cet export.
// --etats <dossier> [--club 29] : états de début de saison gardés par mesure-equilibre-saisons.cjs, cadence et règles de la vraie partie.
// Usage : CD_REPRISES=dossier node scripts/mesure-sauvegarde-longue.cjs --graine 7 [--saisons 2-12] [--sortie s.json]
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createHash } = require('node:crypto');
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const { empreinteCode, dossierReprises } = require('../tests/helpers/carriere-reprise.cjs');
const args = process.argv.slice(2), opt = (n, d) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : d; };
const GRAINE = Number(opt('--graine', 7)), CLUB = Number(opt('--club', 29)), ETATS = opt('--etats', null), SORTIE = opt('--sortie', null);
const [DE, A] = String(opt('--saisons', '2-12')).split('-').map(Number);
const mo = n => Math.round(n / 1048576 * 100) / 100;
const dossier = dossierReprises();
const charge = { mode: 'world-champ', club: CLUB };
const opts = { testVm: true, hebdomadaire: true, rapide: true, ...(args.includes('--phases') ? { timing: true } : {}), ...(args.includes('--minimal') ? { projectionMinimale: true } : {}), seed: GRAINE };
const cle = n => createHash('sha256').update(JSON.stringify([empreinteCode(), GRAINE, charge, opts, n])).digest('hex').slice(0, 20);
const ouvrirPont = dataDir => ouvrir(ETATS ? { testVm: true, partieJoueur: true, seed: GRAINE, dataDir } : { testVm: true, hebdomadaire: true, seed: GRAINE, dataDir });
const lireEtat = f => JSON.parse(f.endsWith('.br') ? require('node:zlib').brotliDecompressSync(fs.readFileSync(f)) : fs.readFileSync(f, 'utf8'));
const fichiersDe = (d, pre = '') => fs.readdirSync(d).flatMap(f => { const p = path.join(d, f), i = fs.statSync(p); return i.isDirectory() ? fichiersDe(p, pre + f + '/') : [[pre + f, i.size]]; });
const rapport = { graine: GRAINE, saisons: [] };
for (let n = DE; n <= A; n++) {
  const f = ETATS ? path.join(ETATS, `g${GRAINE}-c${CLUB}-s${n}.br`) : path.join(dossier, 'saison' + n + '-g' + GRAINE + '-' + cle(n) + '.json');
  if (!fs.existsSync(f)) { console.log('saison ' + n + ' : pas de point de reprise'); continue; }
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-sauve-'));
  const ligne = { saison: n, reprisoMo: mo(fs.statSync(f).size) };
  try {
    const jeu = ouvrirPont(dataDir);
    jeu.call('new_career', charge);
    jeu.bridge.vm.reprendre(lireEtat(f));
    let t = Date.now();
    const s = jeu.brut('save', {});
    ligne.msSauver = Date.now() - t; ligne.sauverOk = s.ok; if (!s.ok) ligne.erreur = s.error;
    t = Date.now(); jeu.brut('save', {}); ligne.msSauver2 = Date.now() - t;
    const fichiers = fichiersDe(dataDir);
    ligne.fichiersMo = Object.fromEntries(fichiers.filter(([, z]) => z > 100000).map(([x, z]) => [x, mo(z)]));
    ligne.dossierMo = mo(fichiers.reduce((t, [, z]) => t + z, 0));
    t = Date.now();
    const e = jeu.brut('export', { proof: true });
    ligne.msExport = Date.now() - t; ligne.exportOk = e.ok;
    const texte = e.ok ? e.model.meta.exportText : '';
    ligne.exportMo = mo(Buffer.byteLength(texte)); ligne.exportVersion = Number((/"exportVersion":(\d+)/.exec(texte.slice(0, 300)) || [])[1]) || null;
    jeu.bridge.close();
    t = Date.now();
    const jeu2 = ouvrirPont(dataDir);
    const m = jeu2.brut('snapshot', {});
    ligne.msRechargement = Date.now() - t; ligne.rechargementOk = m.ok; if (!m.ok) ligne.erreurRecharge = m.error;
    // Latence d'une lecture du modèle de l'interface (projection complète rendue après chaque commande), à chaud.
    ligne.msProjection = [1, 2, 3].map(() => { const u = Date.now(); jeu2.brut('snapshot', {}); return Date.now() - u; });
    ligne.libres = jeu2.bridge.vm.run('S.economy.freeAgents.length');
    if (texte) { t = Date.now(); const i = jeu2.brut('import', { text: texte }); ligne.msImport = Date.now() - t; ligne.importOk = i.ok; if (!i.ok) ligne.erreurImport = i.error; }
    jeu2.fermer();
  } catch (err) { ligne.erreur = String(err.stack || err).split('\n').slice(0, 4).join(' | '); }
  try { fs.rmSync(dataDir, { recursive: true, force: true }); } catch (e) { /* ignoré */ }
  rapport.saisons.push(ligne);
  console.log(JSON.stringify(ligne));
}
if (SORTIE) fs.writeFileSync(SORTIE, JSON.stringify(rapport, null, 1));
