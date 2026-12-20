'use strict';
// Classe de chaque courrier de la Réception : « decision » (une réponse ou un geste du manager est attendu) ou « savoir »
// (à consulter, rien n'est attendu). Sert à replier les courriers à savoir derrière une seule ligne : rien n'est supprimé
// ni marqué lu (chantier « courrier replié », 19/12/2026).
//  - Courrier du club : par type (club-mail.json). Décision = le type propose des réponses (hors bulletin météo, qui est
//    toujours à savoir), ou c'est une action qui ouvre un écran. Une fois répondu, classé ou purement informatif : à savoir.
//  - Autres sources de la Réception : table `AUTRES`, une entrée par sorte de courrier (« decision » = tant qu'il est en
//    attente ; passé son statut, il retombe à savoir).
const DATA = require('./club-mail.json');

const DECISION = 'decision', SAVOIR = 'savoir';

// Sortes de courrier hors club-mail, telles que la Réception les assemble (reception_canvas.gd, `_messages`).
const AUTRES = Object.freeze({
  actualite: SAVOIR,            // textes du journal du monde (`messages`) : jamais de réponse
  changement_de_date: DECISION, // avis du calendrier : recaler ou conserver la préparation
  invitation_club: DECISION,    // entretien ou moment au club
  invitation_presse: DECISION,  // conférence de presse
  tirage_ceremonie: SAVOIR,     // courrier qui ouvre la cérémonie du tirage
  international_callup: SAVOIR,
  international_host: SAVOIR,
  international_release: SAVOIR,
  international_result: SAVOIR,
  international_return: SAVOIR,
  international_job: SAVOIR,
  international_match: DECISION, // jour de match de la sélection gérée : la rencontre attend la décision
});

// Classe d'un courrier du club (type, statut), fonction autonome : elle est aussi injectée telle quelle dans la VM du
// moteur (club-mail.cjs, prelude), d'où l'absence de toute référence extérieure. `types` : club-mail.json « types ».
// Décision = le type propose des réponses (hors météo) ou c'est une action qui ouvre un écran, et il attend encore
// (statut « nouveau »). Répondu, classé ou purement informatif : à savoir.
function classeClub(types, type, status, enAttente) {
  const t = types[type];
  if (!t || t.categorie === 'meteo') return 'savoir';
  // Courriers sans réponse proposée (donc nés au statut « info ») mais qui demandent un geste à échéance : offre à accepter,
  // relever ou refuser ; pré-contrat à contrer par une prolongation ; joker médical à signer. Classés par TYPE, avant le
  // statut, tant que l'objet du courrier attend encore (`enAttente` : calculé par le moteur, vrai par défaut) ; le statut
  // du courrier lui-même ne change pas.
  if (['offre_transfert', 'precontrat_approche', 'joker_medical'].includes(type))
    return status !== 'repondu' && status !== 'classe' && enAttente !== false ? 'decision' : 'savoir';
  if (status !== 'nouveau') return 'savoir';
  if (Array.isArray(t.reponses) && t.reponses.length > 0) return 'decision';
  return t.nature === 'action' && t.ecran ? 'decision' : 'savoir';
}

// Classe d'un type avant tout statut (le courrier, à sa réception, est « nouveau »).
const classeType = type => classeClub(DATA.types, type, 'nouveau');
const classeCourrierClub = (mail, enAttente) => (mail ? classeClub(DATA.types, mail.type, mail.status, enAttente) : SAVOIR);

// Classe d'une sorte de courrier hors club ; `enAttente` : l'avis, l'invitation ou la rencontre attend encore.
function classeAutre(sorte, enAttente = true) {
  if (!Object.hasOwn(AUTRES, sorte)) throw new Error('sorte de courrier non classée : ' + sorte);
  return AUTRES[sorte] === DECISION && enAttente ? DECISION : SAVOIR;
}

module.exports = { DECISION, SAVOIR, AUTRES, classeClub, classeType, classeCourrierClub, classeAutre };
