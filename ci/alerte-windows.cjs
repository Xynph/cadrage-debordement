'use strict';
// Alerte « VERSION WINDOWS ROUGE » sur #591 (accord de Léo du 27/12/2026). La recette de l'EXE (windows-release.yml) n'est pas
// bloquante : rouge du 19 au 26/12/2026 sans que personne ne soit prévenu.
//  - deux passages PROGRAMMÉS de main rouges de suite : un seul message, premier passage rouge et étapes en échec ;
//  - premier passage vert ensuite : un seul message ; rien entre les deux.
// Un passage annulé ou sauté ne compte pas : il ne casse ni n'allonge une série. L'état se lit dans les messages déjà postés
// (marque cachée, auteur github-actions seulement) : relancer un passage ne répète rien, un envoi manqué part au passage suivant.
// Usage : node ci/alerte-windows.cjs [--essai]   (GH_TOKEN, GITHUB_REPOSITORY ; --essai affiche sans poster)
const { execFileSync } = require('node:child_process');

const WORKFLOW = 'windows-release.yml', TABLEAU = 591, AUTEUR = 'github-actions[bot]';
const ROUGES = new Set(['failure', 'timed_out', 'startup_failure']);
const MARQUE = { rouge: '<!-- alerte-windows:rouge -->', verte: '<!-- alerte-windows:verte -->' };

// Passages qui comptent, du plus ancien au plus récent.
const compter = runs => runs.filter(r => r.event === 'schedule' && r.head_branch === 'main' && r.status === 'completed' &&
  (r.conclusion === 'success' || ROUGES.has(r.conclusion))).sort((a, b) => a.run_number - b.run_number);

// Dernière série d'au moins deux rouges ; `finie` : un vert l'a suivie.
function derniereSerie(runs) {
  const passages = compter(runs);
  let fin = passages.length - 1;
  while (fin >= 0) {
    while (fin >= 0 && passages[fin].conclusion === 'success') fin--;
    let debut = fin;
    while (debut > 0 && passages[debut - 1].conclusion !== 'success') debut--;
    if (fin - debut >= 1) return { rouges: passages.slice(debut, fin + 1), retour: passages[fin + 1] || null, actuel: passages.at(-1) };
    fin = debut - 1;
  }
  return null;
}

// Dernière alerte postée depuis le début de la série : 'rouge', 'verte' ou null.
function dejaDit(commentaires, depuis) {
  const dits = commentaires.filter(c => c.user?.login === AUTEUR && c.created_at >= depuis)
    .sort((a, b) => a.created_at.localeCompare(b.created_at))
    .map(c => Object.keys(MARQUE).find(k => c.body.includes(MARQUE[k]))).filter(Boolean);
  return dits.at(-1) || null;
}

function decider(runs, commentairesDepuis) {
  const serie = derniereSerie(runs);
  if (!serie) return null;
  const dit = dejaDit(commentairesDepuis(serie.rouges[0].created_at), serie.rouges[0].created_at);
  if (serie.actuel.conclusion !== 'success') return serie.actuel === serie.rouges.at(-1) && dit !== 'rouge' ? { type: 'rouge', ...serie } : null;
  return dit === 'rouge' ? { type: 'verte', ...serie } : null;
}

const echecs = jobs => jobs.filter(j => ROUGES.has(j.conclusion)).map(j => {
  const etapes = (j.steps || []).filter(s => ROUGES.has(s.conclusion)).map(s => '« ' + s.name + ' »');
  return j.name + ' : ' + (etapes.join(', ') || 'aucune étape en échec, passage coupé');
});
const quand = r => r.created_at.slice(0, 16).replace('T', ' ') + ' UTC';
const lien = r => `[passage ${r.run_number}](${r.html_url}), ${quand(r)}, \`${r.head_sha.slice(0, 8)}\``;

function message(decision, jobsDe) {
  const premier = decision.rouges[0], dernier = decision.rouges.at(-1);
  if (decision.type === 'verte') return [MARQUE.verte, 'VERSION WINDOWS VERTE de nouveau : ' + lien(decision.retour) + '.',
    `Rouge depuis : ${lien(premier)} (${decision.rouges.length} passages programmés rouges).`].join('\n');
  const lignes = [MARQUE.rouge, `VERSION WINDOWS ROUGE : ${decision.rouges.length} passages programmés de suite en échec sur main. Rien n’est bloqué, mais la version Windows n’est plus prouvée.`,
    '', 'Premier passage rouge : ' + lien(premier)];
  const etapes = echecs(jobsDe(premier.id)), recentes = echecs(jobsDe(dernier.id));
  lignes.push(...etapes.map(e => '- ' + e));
  lignes.push('Dernier passage rouge : ' + lien(dernier));
  lignes.push(...(recentes.join() === etapes.join() ? ['- mêmes étapes en échec'] : recentes.map(e => '- ' + e)));
  lignes.push('', 'Prochain message quand elle redevient verte.');
  return lignes.join('\n');
}

function main() {
  const repo = process.env.GITHUB_REPOSITORY, essai = process.argv.includes('--essai');
  if (!repo) throw Error('GITHUB_REPOSITORY manquant');
  const api = (chemin, ...args) => JSON.parse(execFileSync('gh', ['api', `repos/${repo}/${chemin}`, ...args], { encoding: 'utf8', maxBuffer: 1 << 28 }));
  const pages = (chemin, champ) => { const tout = []; for (let p = 1; p <= 10; p++) { const r = api(`${chemin}&per_page=100&page=${p}`), l = champ ? r[champ] : r; tout.push(...l); if (l.length < 100) break; } return tout; };
  // Cent passages programmés : plus de deux semaines.
  const runs = api(`actions/workflows/${WORKFLOW}/runs?event=schedule&branch=main&per_page=100`).workflow_runs;
  const decision = decider(runs, depuis => pages(`issues/${TABLEAU}/comments?since=${depuis}`));
  if (!decision) return console.log('Rien à dire.');
  const texte = message(decision, id => pages(`actions/runs/${id}/jobs?filter=latest`, 'jobs'));
  console.log(texte);
  if (!essai) api(`issues/${TABLEAU}/comments`, '-f', 'body=' + texte);
}

if (require.main === module) main();
module.exports = { decider, derniereSerie, message, MARQUE, AUTEUR };
