'use strict';
// Suites Godot qui ont besoin d'un match précis d'avant #2061 (25/12/2026, plus de renvois aux 22 m et de cartons jaunes) : le
// moteur lancé par le jeu crée ses matchs avec les réglages d'alors (dist/rugby.js, ancienRealisme), comme le font les suites JS
// par `globalThis.nativeAncienRealisme = true`. Le jeu et l'écran testés restent ceux d'aujourd'hui.
//   NODE_OPTIONS = require('./helpers/ancien-realisme.cjs').options(process.env)
const vm = require('node:vm');

module.exports = { options: env => ((env.NODE_OPTIONS || '') + ' --require=' + JSON.stringify(__filename.replaceAll('\\', '/'))).trim() };

// Préchargé dans le seul processus du moteur (native/engine/worker.cjs).
if (/[\\/]worker\.cjs$/.test(process.argv[1] || '')) {
  const creer = vm.createContext;
  vm.createContext = (...a) => { const ctx = creer(...a); if (ctx.CDNativeHeadless === true) ctx.nativeAncienRealisme = true; return ctx; };
}
