'use strict';

const continuer = require('../../native/engine/continuer.cjs');

// Ne déclenche aucun arrêt : le vrai calendrier et les événements restent contrôlés par le worker.
// Pour une avance partielle à 1 ms, chaque journée achevée prend la durée choisie par le test.
function installer(msParJour = 1) {
  const { validate, arrets } = continuer;
  const horloge = globalThis.performance;
  const definirMaintenant = Object.getOwnPropertyDescriptor(horloge, 'now');
  const tempsReel = horloge.now.bind(horloge);
  let instant = null;

  continuer.validate = payload => {
    instant = null;
    const options = validate(payload);
    if (options.budgetMs === 1 && options.partial && !options.stop) {
      instant = Math.floor(tempsReel());
      // Le traitement de la commande est synchrone. Les écritures et commandes suivantes ont l'heure réelle.
      queueMicrotask(() => { instant = null; });
    }
    return options;
  };
  continuer.arrets = (...params) => {
    const resultat = arrets(...params);
    if (instant !== null) instant += msParJour;
    return resultat;
  };
  Object.defineProperty(horloge, 'now', { configurable: true, value: () => instant ?? tempsReel() });

  return () => {
    continuer.validate = validate;
    continuer.arrets = arrets;
    if (definirMaintenant) Object.defineProperty(horloge, 'now', definirMaintenant);
    else delete horloge.now;
  };
}

// Le script Godot précharge cette horloge dans son vrai processus moteur.
if (process.env.CD_TEST_CONTINUER_HORLOGE === '1') installer();
module.exports = installer;
