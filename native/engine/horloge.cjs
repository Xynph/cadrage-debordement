'use strict';
// Heure de la journée façon Football Manager (décision de Léo, 04/12/2026) : « on est toujours à une certaine heure
// de la journée », le temps s'arrête à l'heure d'un événement, les messages arrivent à leur heure.
//
// Couche de PRÉSENTATION seulement : le moteur avance toujours jour par jour (continuer.cjs, worker.cjs) ; aucune
// heure n'entre dans la carrière (S), le journal d'actions ni le hasard du moteur. Chaque arrêt et chaque courrier
// reçoivent une heure stable, tirée d'un hachage de leur identifiant et de leur date dans la plage de leur type
// (horloge.json). Une ancienne partie se rejoue donc à l'identique ; ses courriers prennent leur heure à la lecture.
const H = require('./horloge.json');

const RE = /^(?:[01]\d|2[0-3]):[0-5]\d$/;
const minutes = hhmm => { const [h, m] = String(hhmm).split(':'); return Number(h) * 60 + Number(m); };
const texte = min => { const m = Math.max(0, Math.min(23 * 60 + 59, Math.round(min))); return String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0'); };
const DEBUT = minutes(H.debutJournee), FIN = minutes(H.finJournee), PAS = Math.max(1, H.pasMinutes | 0);

// FNV-1a 32 bits : même entrée, même heure, sur toutes les machines.
function hash(str) {
  let h = 0x811c9dc5;
  for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
  return h >>> 0;
}

// Heure stable dans une plage [début, fin] (pas de H.pasMinutes), pour une clé donnée.
function dansPlage(cle, plage) {
  const a = minutes(plage[0]), b = Math.max(a, minutes(plage[1]));
  const crans = Math.floor((b - a) / PAS);
  return texte(a + (crans > 0 ? (hash(String(cle)) % (crans + 1)) * PAS : 0));
}

// Heure d'un courrier du club (club-mail.cjs, projection : {id, date, categorie}).
function heureCourrier(mail) {
  if (!mail || mail.id === undefined) return null;
  // Courrier dont l'heure vient de ce qu'il raconte (suites d'un imprévu).
  if (RE.test(mail.heureFixe || '')) return mail.heureFixe;
  const plage = H.courrier[mail.categorie] || H.courrier.autre;
  return dansPlage('courrier|' + mail.id + '|' + (mail.date || ''), plage);
}

// Heure naturelle d'un arrêt de « Continuer » (continuer.cjs) le jour `date`.
// ctx : {coupDEnvoi: 'HH:MM'|null (rencontre du club ce jour-là), heureMail: id => 'HH:MM'|null}.
function heureArret(stop, date, ctx = {}) {
  if (!stop || !stop.kind) return H.debutJournee;
  // Imprévu : l'heure fixée par ses règles (route du match, matin de l'expert).
  if (stop.kind === 'imprevu' && RE.test(stop.heure || '')) return stop.heure;
  if (stop.kind === 'match') {
    const ko = RE.test(ctx.coupDEnvoi || '') ? ctx.coupDEnvoi : H.coupDEnvoiParDefaut;
    return texte(Math.max(DEBUT, minutes(ko) - H.avantCoupDEnvoi));
  }
  // Arrêt qui porte un courrier : l'heure de ce courrier (le plus important d'abord).
  const mail = stop.mail || (Array.isArray(stop.mails) ? stop.mails[0] : null);
  if (mail && typeof ctx.heureMail === 'function') { const h = ctx.heureMail(mail); if (RE.test(h || '')) return h; }
  const cle = 'arret|' + stop.kind + '|' + (stop.type || '') + '|' + (date || '') + '|' + (stop.detail || '');
  if (stop.kind === 'info') return dansPlage(cle, H.infos[stop.type] || H.infos.autre);
  return dansPlage(cle, H.arrets[stop.kind] || [H.debutJournee, H.debutJournee]);
}

// Heures d'une suite d'arrêts du même jour, dans l'ordre où ils seront montrés : jamais en arrière (le temps ne
// recule pas) ; un arrêt plus tôt que le précédent passe juste après lui. `depuis` : heure déjà affichée ce jour-là.
function enchainer(heures, depuis = null) {
  let prec = RE.test(depuis || '') ? minutes(depuis) : -1;
  return heures.map(h => { let m = RE.test(h || '') ? minutes(h) : DEBUT; if (m <= prec) m = prec + PAS; prec = m; return texte(m); });
}

// Heure affichée hors avance (chargement, autre commande) : début de journée, ou après le dernier courrier déjà
// reçu ce jour-là (ce qui est déjà dans la Réception est forcément arrivé).
function heureDuJour(date, heuresRecues = []) {
  let m = DEBUT;
  for (const h of heuresRecues) if (RE.test(h || '')) m = Math.max(m, minutes(h));
  return texte(Math.min(m, FIN));
}

module.exports = { VERSION: H.version, DEBUT: H.debutJournee, hash, dansPlage, heureCourrier, heureArret, enchainer, heureDuJour, valide: h => RE.test(h || '') };
