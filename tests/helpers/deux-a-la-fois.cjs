'use strict';
// Parts indépendantes d'une suite jouées deux à la fois (25/12/2026) : un runner GitHub a deux cœurs physiques et une carrière Monde n'en
// occupe qu'un. Chaque part est un processus à part : même code, mêmes contrôles, rien de partagé.
const { spawn } = require('node:child_process');

// Lance un processus et rend { status, signal, output, error } comme spawnSync (sorties réunies).
function lancer(commande, args, options = {}) {
  return new Promise(resolve => {
    let output = '', error = null;
    const enfant = spawn(commande, args, { windowsHide: true, ...options, stdio: ['ignore', 'pipe', 'pipe'] });
    for (const flux of [enfant.stdout, enfant.stderr]) { flux.setEncoding('utf8'); flux.on('data', d => { output += d; }); }
    enfant.on('error', e => { error = e; resolve({ status: null, signal: null, output, error }); });
    enfant.on('close', (status, signal) => resolve({ status, signal, output, error }));
  });
}

// Exécute `travail(element)` pour chaque élément, deux à la fois ; toutes les parts vont au bout, puis la première erreur est levée.
async function deuxALaFois(elements, travail) {
  const resultats = Array(elements.length), erreurs = [];
  let suivant = 0;
  const place = async () => {
    while (suivant < elements.length) {
      const i = suivant++;
      try { resultats[i] = await travail(elements[i], i); } catch (e) { erreurs.push(e); }
    }
  };
  await Promise.all([place(), place()]);
  if (erreurs.length) throw erreurs[0];
  return resultats;
}
module.exports = { lancer, deuxALaFois };
