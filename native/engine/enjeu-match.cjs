'use strict';
// « Enjeu du match » (bandeau posé avant le coup d'envoi) : lecture seule du modèle déjà construit, comme la frise de
// la saison. Aucun tirage, aucune écriture dans la partie : une carrière rechargée d'avant redonne le même résultat
// (le rejeu reste identique, rien n'entre dans la sauvegarde ni dans le journal).
// Faits publics seulement (classement, séries, face-à-face, calendrier, effectif) : jamais de probabilité ni de note.
// build(model) → null hors carrière Monde, hors match officiel à venir, ou quand rien de particulier ne se joue ; sinon
//   { adversaire, lieu, etiquettes:[{cle, texte}], niveau:1|2|3, duel:{moi:{rang,points}, lui:{rang,points}, ecart}|null }
//   étiquettes : une ou deux, courtes, par ordre d'importance ; niveau : poids public des étiquettes (1 enjeu, 2 important, 3 décisif),
//   jamais une probabilité ; duel : classement des deux clubs en ligue (faits publics), absent hors championnat.
const { etape } = require('./frise-saison.cjs');

const ISO = /^\d{4}-\d{2}-\d{2}$/;
const iso = v => typeof v === 'string' && ISO.test(v);
const MAX = 2;
// Série minimale pour être nommée (en dessous, c'est de la forme, pas un enjeu).
const SERIE_MIN = 3;
// Un jeune de cet âge ou moins, encore jamais aligné cette saison, est « à lancer ».
const AGE_JEUNE = 20;
// Largeur de la zone de tension autour d'une frontière du classement (places).
const BANDE = 2;
const JOURNEES_MIN = 4; // classement trop ouvert avant la 4e journée : ni maintien ni qualification ni tête
// Taille d'un groupe de match : un jeune dans ce rang est prêt à jouer.
const GROUPE = 23;

// Poids de chaque étiquette dans le niveau du match.
const POIDS = { phase: 3, maintien: 2, qualification: 2, tete: 2, derby: 2, revanche: 1, serie: 1, jeune: 1 };
const ZONE_BAS = new Set(['relegation', 'relegation-playoff']);
const ZONE_HAUT = new Set(['bye', 'playoff']);

const score = f => {
  const s = f?.score;
  return Array.isArray(s) && s.length >= 2 && Number.isFinite(+s[0]) && Number.isFinite(+s[1]) ? [+s[0], +s[1]] : null;
};
const resultat = (f, own) => {
  const s = score(f);
  if (!s) return null;
  const [pour, contre] = f.home?.id === own ? s : [s[1], s[0]];
  return pour > contre ? 'V' : pour < contre ? 'D' : 'N';
};

// Série en cours du club : tous matchs officiels joués, du plus récent au plus ancien.
function serie(joues, own) {
  let genre = null, n = 0;
  for (let i = joues.length - 1; i >= 0; i--) {
    const r = resultat(joues[i], own);
    if (r === null) continue;
    if (genre === null) { if (r === 'N') break; genre = r; }
    if (r !== genre) break;
    n++;
  }
  return genre && n >= SERIE_MIN ? { genre, n } : null;
}

// Frontières du classement tirées des zones de la ligue (aucun chiffre en dur).
function frontieres(ligue) {
  const zones = Array.isArray(ligue?.zones) ? ligue.zones : [];
  const haut = Math.max(0, ...zones.filter(z => ZONE_HAUT.has(z.kind) && Number.isInteger(z.to)).map(z => z.to));
  const bas = Math.min(Infinity, ...zones.filter(z => ZONE_BAS.has(z.kind) && Number.isInteger(z.from)).map(z => z.from));
  return { haut: haut || null, bas: Number.isFinite(bas) ? bas : null };
}

function build(model) {
  if (!model || model.meta?.mode !== 'world' || !Number.isSafeInteger(model.club?.id)) return null;
  const f = model.next;
  if (!f || !Array.isArray(f.pair) || f.pair.length < 2) return null;
  const own = model.club.id;
  if (!f.pair.includes(own)) return null;
  const advId = f.pair[0] === own ? f.pair[1] : f.pair[0];
  const today = [model.meta?.calendarToday, model.meta?.date].find(iso) || null;
  // Un amical avant le prochain match officiel : même règle que la frise, pas d'enjeu à annoncer.
  const calendrier = (model.calendar || []).filter(x => x && iso(x.date) && (x.home?.id === own || x.away?.id === own)).sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0);
  const suivante = calendrier.find(x => !x.played);
  if ((model.amicaux || []).some(a => a && !a.played && iso(a.date) && (!today || a.date >= today) && (!suivante || a.date < suivante.date))) return null;

  const etiquettes = [];
  const ajoute = (cle, texte) => { if (etiquettes.length < MAX && !etiquettes.some(e => e.cle === cle)) etiquettes.push({ cle, texte }); };
  const enLigue = f.phase === 'league' && (f.competitionId ?? f.leagueId) === model.meta?.leagueId;

  // 1. Phase à élimination : le match couperet se dit tel quel (mots du Calendrier).
  if (f.phase && f.phase !== 'league' && f.phase !== 'pool' && suivante) {
    const mot = etape(suivante);
    if (mot && mot !== 'Rencontre') ajoute('phase', mot);
  }
  // 2. Derby (rivalité du registre, même valeur que le match et la presse).
  if (f.derby && Number.isFinite(f.derby.tension)) ajoute('derby', 'Derby');
  // 3. Revanche : une défaite déjà subie cette saison contre ce même adversaire.
  const joues = calendrier.filter(x => x.played && resultat(x, own) !== null);
  if (joues.some(x => (x.home?.id === advId || x.away?.id === advId) && resultat(x, own) === 'D')) ajoute('revanche', 'Revanche');
  // 4. Classement : maintien ou qualification, seulement quand l'adversaire est lui aussi dans la zone de tension.
  if (enLigue) {
    const ligue = (model.leagues || []).find(l => l.id === model.meta?.leagueId);
    const rang = id => (ligue?.rows || []).find(r => r.id === id)?.rank;
    const moi = rang(own), lui = rang(advId), { haut, bas } = frontieres(ligue);
    if (Number.isInteger(moi) && Number.isInteger(lui)) {
      const joue = (ligue.rows.find(r => r.id === own)?.played) || 0;
      if (joue >= JOURNEES_MIN) {
        const proche = (r, borne) => borne !== null && Math.abs(r - borne) <= BANDE;
        if (bas !== null && ((moi >= bas - BANDE && lui >= bas - BANDE))) ajoute('maintien', 'Maintien en jeu');
        else if (haut !== null && proche(moi, haut) && proche(lui, haut)) ajoute('qualification', 'Qualification en jeu');
        else if (Math.max(moi, lui) <= BANDE + 1 && moi !== lui) ajoute('tete', 'Duel de tête');
      }
    }
  }
  // 5. Série en cours.
  const s = serie(joues, own);
  if (s) ajoute('serie', s.genre === 'V' ? s.n + ' victoires d’affilée' : s.n + ' défaites d’affilée');
  // 6. Jeune à lancer : un espoir jamais aligné, pourtant assez fort pour figurer parmi les premiers de l'effectif (un groupe de match).
  if (joues.length >= SERIE_MIN) {
    const notes = (model.squad || []).filter(p => p && Number.isFinite(p.note)).sort((x, y) => y.note - x.note).slice(0, GROUPE);
    if (notes.some(p => Number.isFinite(p.age) && p.age <= AGE_JEUNE && !(p.appearances > 0) && !(p.injury > 0))) ajoute('jeune', 'Jeune à lancer');
  }

  if (!etiquettes.length) return null;
  const poids = etiquettes.reduce((t, e) => t + (POIDS[e.cle] || 1), 0);
  const niveau = poids >= 3 ? 3 : poids >= 2 ? 2 : 1;
  let duel = null;
  if (enLigue) {
    const ligue = (model.leagues || []).find(l => l.id === model.meta?.leagueId);
    const a = (ligue?.rows || []).find(r => r.id === own), b = (ligue?.rows || []).find(r => r.id === advId);
    if (a && b && Number.isInteger(a.rank) && Number.isInteger(b.rank) && Number.isFinite(a.points) && Number.isFinite(b.points) && (a.played > 0 || b.played > 0)) {
      duel = { moi: { rang: a.rank, points: a.points }, lui: { rang: b.rank, points: b.points }, ecart: a.points - b.points };
    }
  }
  const adv = f.home?.id === own ? f.away : f.home;
  return { adversaire: adv?.abbr || adv?.name || '', lieu: f.neutral ? 'Terrain neutre' : f.home?.id === own ? 'Domicile' : 'Extérieur', etiquettes, niveau, duel };
}

module.exports = Object.freeze({ build });
