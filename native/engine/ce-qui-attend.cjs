'use strict';
// « Ce qui t'attend » (soirée de fin de saison, 30/12/2026) : trois lignes au plus, tirées de l'existant : un joueur près d'un
// record du club (records-club.cjs), un succès bien entamé (succes-carriere.cjs), un jeune qui a monté (season-recap.cjs).
// Fonction pure, sans hasard ni écriture : le sujet, l'ordre et la tournure tournent avec la saison et le club, sans se répéter
// tant que les autres n'ont pas servi. Une ligne sans fait vrai n'existe pas.
const TOURNURES = Object.freeze({
  record: [
    '{nom} est à {ecart} du record du club, détenu par {tenant}.',
    'Plus que {ecart} et {nom} rejoint {tenant} au sommet du club.',
    'Record du club en vue : {nom} en est à {valeur}, {tenant} à {record}.',
    '{tenant} tient encore le record avec {record}. Il manque {ecart} à {nom}.',
    'Encore {ecart} : {nom} peut entrer dans l’histoire du club.',
    '{nom} compte {valeur}. Le record du club, c’est {record}.',
  ],
  succes: [
    '« {titre} » se rapproche : {fait}.',
    'Prochain succès en vue : « {titre} », {fait}.',
    '{fait} : « {titre} » n’est plus loin.',
    'Tu as fait plus de la moitié du chemin vers « {titre} » ({fait}).',
    'Il reste à finir « {titre} » : {fait}.',
  ],
  jeune: [
    '{nom}, {age} ans, a pris {gain} de niveau cette saison.',
    'À {age} ans, {nom} monte vite : +{g} en une saison.',
    'Garde un œil sur {nom} : +{g} à {age} ans.',
    '{matchs} et {gain} de niveau en plus : {nom} grandit.',
    'La suite peut s’écrire avec {nom}, {age} ans, +{g} cette saison.',
    '{nom} n’a que {age} ans et vient de gagner {gain} de niveau.',
  ],
});
// Un record né dans la carrière n'en est un qu'à partir de là (les premières saisons en battent chaque mois).
const RECORDS = Object.freeze({ matchs: ['match', 100], essais: ['essai', 25], points: ['point', 300] });
const array = x => Array.isArray(x) ? x : [];
const accord = (n, mot) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, '\u202f') + ' ' + mot + (n > 1 ? 's' : '');
const remplir = (t, v) => t.replace(/\{(\w+)\}/g, (_, k) => String(v[k]));
const tour = (liste, n) => liste[((n % liste.length) + liste.length) % liste.length];

function build(recap, records) {
  const s = recap?.soiree, a = s?.aVenir;
  if (!a || !Number.isSafeInteger(recap.season)) return [];
  const n = recap.season + (Number(recap.club?.id) || 0) * 7;
  const partis = new Set(array(s.departs).map(d => String(d.id)));
  const lignes = [];
  const proches = array(records?.records).filter(r => {
    const x = r.approche;
    return RECORDS[r.id] && x?.aPortee && x.nom && x.ecart > 0 && r.aujourdhui?.nom && (r.arrivee || r.aujourdhui.valeur >= RECORDS[r.id][1]) && !partis.has(String(x.id));
  });
  if (proches.length) {
    const r = tour(proches, n), mot = RECORDS[r.id][0];
    lignes.push({ genre: 'record', texte: remplir(tour(TOURNURES.record, n), { nom: r.approche.nom, tenant: r.aujourdhui.nom, ecart: accord(r.approche.ecart, mot), valeur: accord(r.approche.valeur, mot), record: accord(r.aujourdhui.valeur, mot) }) });
  }
  const succes = array(a.succes).slice(0, 3);
  if (succes.length) {
    const x = tour(succes, n);
    lignes.push({ genre: 'succes', texte: remplir(tour(TOURNURES.succes, n), x) });
  }
  // La révélation a déjà sa carte : un autre jeune, s'il y en a un.
  const autres = array(a.jeunes).filter(j => j.id !== s.revelation?.id), jeunes = (autres.length ? autres : array(a.jeunes)).slice(0, 2);
  if (jeunes.length) {
    const j = tour(jeunes, n);
    lignes.push({ genre: 'jeune', texte: remplir(tour(TOURNURES.jeune, n), { nom: j.name, age: j.age, g: j.gain, gain: accord(j.gain, 'point'), matchs: accord(j.matchs, 'match') }) });
  }
  // L'ordre tourne aussi : jamais toujours le même sujet en tête.
  const d = lignes.length ? n % lignes.length : 0;
  return [...lignes.slice(d), ...lignes.slice(0, d)];
}

module.exports = { build, TOURNURES };
