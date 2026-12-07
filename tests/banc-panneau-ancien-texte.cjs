'use strict';
// Ancien direct (sans bancVersion) : panneau du banc (dist/rugby.js, revisedSubPanel) et aide de la première ligne
// (dist/frontrow.js, frontRowPanel) gardent les textes de main ; le banc v1 garde les siens.
const assert = require('node:assert/strict');
const { context } = require('./monde-harness.cjs');

const panneau = (jeu, regime) => JSON.parse(jeu.run(`(() => {
  globalThis.nativeBancVersion = ${regime};
  try { beginMatch(); } finally { delete globalThis.nativeBancVersion; }
  pauseMatch();
  const l = S.live;
  return JSON.stringify({ banc: l.bancVersion ?? 0, html: revisedSubPanel(l) });
})()`));

let jeu = context(4242, { club: 102 }).toMatch();
try {
  const ancien = panneau(jeu, 0);
  assert.equal(ancien.banc, 0);
  // Textes de origin/main (dist/rugby.js, revisedSubPanel ; dist/frontrow.js, frontRowPanel).
  assert.ok(ancien.html.includes('<span class="tag">0 / 4 RETOURS</span>'), 'ancien régime : compteur des retours de main');
  assert.ok(ancien.html.includes('Huit joueurs de banc désignés ; quatre retours tactiques au maximum.'), 'ancien régime : cadre de main');
  assert.ok(ancien.html.includes('0 changement(s) effectué(s).'), 'ancien régime : décompte de main');
  assert.ok(ancien.html.includes('Ces ajustements ne consomment pas les quatre retours tactiques.'), 'ancien régime : aide de main');
  assert.ok(!/CHANGEMENT|Huit remplacements définitifs|mouvement\(s\)|Le joueur désigné peut revenir/.test(ancien.html), 'aucun texte du banc v1');
} finally { jeu.close(); }
jeu = context(4242, { club: 102 }).toMatch();
try {
  const banc = panneau(jeu, 1);
  assert.equal(banc.banc, 1);
  assert.ok(banc.html.includes('8 CHANGEMENTS RESTANTS') && banc.html.includes('Huit remplacements définitifs.'), 'banc v1 : ses textes');
  // Première ligne : aide de main, sans la phrase des quatre retours tactiques que le banc v1 n'a plus.
  assert.ok(banc.html.includes('le staff organise automatiquement l’entrée d’un spécialiste et désigne le joueur à sortir.</p>'), 'banc v1 : aide de la première ligne');
  assert.ok(!/quatre retours tactiques|Le joueur désigné peut revenir/.test(banc.html), 'banc v1 : ni retours tactiques ni retour du désigné');
  console.log('Panneau du banc : textes de main en ancien régime, textes du banc v1 sinon.');
} finally { jeu.close(); }
