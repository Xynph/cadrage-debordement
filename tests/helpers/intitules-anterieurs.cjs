'use strict';
// Intitulés de staff d'un registre antérieur, pour les tests : jamais écrits dans le dépôt. Ils sont lus dans l'historique
// git quand il est là (empreintes réelles vérifiées) ; sinon des intitulés fictifs sont déclarés au moteur à leur place.
const { execFileSync } = require('node:child_process');
const path = require('node:path');
const staff = require('../../native/engine/staff.cjs');
const baseNames = require('../../scripts/base-names.cjs');

const racine = path.resolve(__dirname, '../..');
// Dernière version de main dont les registres portaient les intitulés d'avant.
const AVANT = 'f3b4fee3a';
const FICHIERS = ['world-staff-registry.json', 'world-pacific-staff-extension.json'];
const fonctions = baseNames.staffRoles();
// Même nettoyage que la carrière du staff (staff-career.cjs).
const enregistre = x => x.replace(/&/g, ' et ').slice(0, 160);

function deLHistorique() {
  const anciens = new Map();
  try {
    for (const fichier of FICHIERS) {
      const texte = execFileSync(process.env.CD_GIT || 'git', ['-C', racine, 'show', AVANT + ':native/engine/' + fichier],
        { maxBuffer: 1 << 26, stdio: ['ignore', 'pipe', 'ignore'] }).toString();
      for (const p of JSON.parse(texte).clubs.flatMap(c => c.members)) if (fonctions.has(p.id)) anciens.set(p.id, p.role);
    }
  } catch { return null; }
  return anciens;
}

const historique = deLHistorique();
const anciens = historique ?? new Map([...fonctions].map(([id, role], i) => [id, 'Ancienne fonction ' + i + ' ' + role]));
if (!historique) for (const [id, ancien] of anciens)
  for (const forme of new Set([ancien, enregistre(ancien)])) staff.anterieurs.push(staff.signature(forme, fonctions.get(id)));

// Chemins d'une réponse du moteur qui montrent encore un intitulé d'avant (export de la carrière excepté).
const plis = x => x.toLowerCase().replace(/’/g, "'");
const cherches = [...new Set([...anciens.values()].flatMap(a => [a, enregistre(a)]).map(plis))];
function restes(valeur, chemin = 'reponse', sortie = []) {
  if (typeof valeur === 'string') {
    if (!chemin.endsWith('.exportText') && cherches.some(c => plis(valeur).includes(c))) sortie.push(chemin);
  } else if (valeur && typeof valeur === 'object') for (const [k, v] of Object.entries(valeur)) restes(v, chemin + '.' + k, sortie);
  return sortie;
}

// Même recherche sur la ligne envoyée à l'interface (ces intitulés n'ont aucun caractère échappé en JSON).
const cite = ligne => { const t = plis(ligne); return cherches.some(c => t.includes(c)); };

module.exports = { cite, historique: Boolean(historique), anciens, fonctions, enregistre, restes };
