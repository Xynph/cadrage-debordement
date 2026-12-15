'use strict';
// « Frise de la saison » (bandeau du Bureau, maquette B choisie par Léo le 14/12/2026) : lecture seule du modèle déjà
// construit. Aucun tirage, aucune écriture : une carrière rechargée d'avant se reconstruit de son historique
// (calendrier du club : `played` / `score`, contrats, bracket de la ligue, fenêtre des mutations).
// build(model) → null hors carrière Monde, sinon
//   { journees:[{n, date, etat:'V'|'N'|'D'|'joue'|'prochain'|'avenir', adversaire, lieu}],
//     prochain:{libelle, journee, competitionId, enLigue, adversaire, lieu, date, heure}|null, autre:{competitionId, libelle, court, date, memeLigue}|null,
//     amical:true quand le prochain match du club est un amical (aucune pastille cernée),
//     phases:[{cle, libelle, date, etat:'joue'|'perdu'|'prochain'|'courant'|'avenir'|'hors'}],
//     mercato:{ouvert, date}|null, contrats:{date, nombre} }
const VENTE = require('./vente-joueurs.json');

const ISO = /^\d{4}-\d{2}-\d{2}$/;
const iso = v => typeof v === 'string' && ISO.test(v);
// Phases finales de la ligue (pluriel : plusieurs matchs).
const PHASES = { barrage: 'Barrages', elimination: 'Barrages', quarter: 'Quarts', semi: 'Demi-finales', final: 'Finale' };
// Une rencontre précise (singulier), mêmes mots que le Calendrier (ui/club_views.gd phase_name) : jamais un code interne.
const MOTS = {
  barrage: 'Barrage', elimination: 'Match de barrage', promotion: 'Barrage aller-retour', 'third-place': 'Petite finale',
  r16: 'Huitième de finale', 'round-of-16': 'Huitième de finale', quarter: 'Quart de finale', 'quarter-final': 'Quart de finale',
  semi: 'Demi-finale', 'semi-final': 'Demi-finale', final: 'Finale', 'bronze-final': 'Petite finale', placement: 'Match de classement',
  access: 'Barrage d’accession', relegation: 'Match de maintien', 'relegation-playoff': 'Match de maintien', maintien: 'Match de maintien',
};
// Forme courte pour la pastille de la frise (« Coupe Accession · Huitième ») : le texte n'est jamais rétréci ni coupé.
const COURT = {
  barrage: 'Barrage', elimination: 'Barrage', promotion: 'Barrage aller-retour', 'third-place': 'Petite finale', r16: 'Huitième', 'round-of-16': 'Huitième',
  quarter: 'Quart', 'quarter-final': 'Quart', semi: 'Demi', 'semi-final': 'Demi', final: 'Finale', 'bronze-final': 'Petite finale',
  placement: 'Classement', access: 'Barrage d’accession', relegation: 'Maintien', 'relegation-playoff': 'Maintien', maintien: 'Maintien',
};
const CODE = /^[a-z0-9-]+$/;

// Étape d'une rencontre : « J13 » en championnat ou en poule, sinon le mot du Calendrier.
function etape(f) {
  if ((f.phase === 'league' || f.phase === 'pool') && Number.isInteger(f.competitionRound)) return 'J' + (f.competitionRound + 1);
  if (MOTS[f.phase]) return MOTS[f.phase];
  const fin = typeof f.label === 'string' ? f.label.split(' · ').slice(1).join(' · ') : '';
  return fin && !CODE.test(fin) ? fin : 'Rencontre';
}

// Étape courte : « J1 » en poule ou championnat, sinon la forme courte, sinon l'étape entière.
// Une compétition qui est elle-même un barrage (« Barrage d’accession ») se nomme sans étape : pas de « Barrage · Accession ».
const BARRAGES = new Set(['access', 'access-nationale', 'jlo-d1-d2']);
function courte(f) {
  if (BARRAGES.has(f.competitionId)) return '';
  const e = etape(f);
  return (f.phase === 'league' || f.phase === 'pool') ? e : COURT[f.phase] || e;
}

// Rencontre perdue par le club : vainqueur nommé par le moteur (tirs au but compris), sinon le score.
function perdu(f, own) {
  if (Number.isSafeInteger(f.winner)) return f.winner !== own;
  return resultat(f, own) === 'D';
}

function score(f) {
  const s = f?.score;
  if (Array.isArray(s) && s.length >= 2 && Number.isFinite(+s[0]) && Number.isFinite(+s[1])) return [+s[0], +s[1]];
  return null;
}

function lieu(f, own) {
  if (f.neutral) return 'Terrain neutre';
  return f.home?.id === own ? 'Domicile' : 'Extérieur';
}

function resultat(f, own) {
  const s = score(f);
  if (!s) return 'joue';
  const [pour, contre] = f.home?.id === own ? s : [s[1], s[0]];
  return pour > contre ? 'V' : pour < contre ? 'D' : 'N';
}

// Fenêtre des mutations entre clubs (vente-joueurs.json, source unique) : ouverte → date de fin ; fermée → date de réouverture.
function mercato(model, today) {
  const f = VENTE.fenetres;
  if (!f || f.mode !== 'fenetres' || !Array.isArray(f.periodes) || !iso(today)) return null;
  const inter = model.mutations?.interclub;
  if (!inter) return null;
  if (!inter.open) return iso(inter.reopens) ? { ouvert: false, date: inter.reopens } : null;
  const md = today.slice(5), an = +today.slice(0, 4);
  for (const p of f.periodes) {
    const enjambe = p.debut > p.fin;
    const dedans = enjambe ? md >= p.debut || md <= p.fin : md >= p.debut && md <= p.fin;
    if (!dedans) continue;
    return { ouvert: true, date: (enjambe && md >= p.debut ? an + 1 : an) + '-' + p.fin };
  }
  return null;
}

function phases(model, own, ligueFinie, suivante, nos) {
  const ligue = (model.leagues || []).find(l => l.id === model.meta?.leagueId);
  const etapes = ligue?.bracket?.stages;
  if (!Array.isArray(etapes)) return [];
  // « Hors » seulement quand c'est acquis : têtes de série réellement qualifiées (base « qualified » ou « done »), ou
  // une rencontre de phase finale perdue par le club. Une projection du classement du jour (base « projected ») bouge à
  // chaque journée : jamais un « éliminé » avant l'heure.
  const { seeds: graines, basis } = ligue.bracket;
  const acquis = basis === 'qualified' || basis === 'done';
  let hors = acquis && Array.isArray(graines) && graines.length > 0 && graines.every(Number.isInteger) && !graines.includes(own);
  const miennes = nos.filter(f => f.competitionId === model.meta?.leagueId && PHASES[f.phase]);
  const sorties = [];
  let courant = false;
  for (const e of etapes) {
    const libelle = PHASES[e.phase];
    if (!libelle || !Array.isArray(e.matches) || !e.matches.length) continue;
    if (sorties.some(s => s.cle === e.phase || s.libelle === libelle)) continue;
    const dates = e.matches.map(m => m.date).filter(iso).sort();
    const joue = e.matches.every(m => m.played);
    const mes = miennes.filter(f => PHASES[f.phase] === libelle);
    let etat = hors ? 'hors' : joue ? 'joue' : 'avenir';
    if (!hors && mes.some(f => f.played)) {
      etat = 'joue';
      // Battu dans cette phase : elle prend l'aspect d'une défaite (« perdu »), toutes les suivantes sont hors de portée.
      if (mes.some(f => f.played && perdu(f, own))) { etat = 'perdu'; hors = true; }
    } else if (!hors && !joue && ligueFinie && !courant) { etat = 'courant'; courant = true; }
    // Le prochain match du club est dans cette phase de sa ligue : c'est elle qui est cernée.
    if (etat !== 'hors' && !joue && suivante && suivante.competitionId === model.meta?.leagueId && PHASES[suivante.phase] === libelle) etat = 'prochain';
    sorties.push({ cle: e.phase, libelle, date: dates[0] || null, etat });
  }
  return sorties;
}

function build(model) {
  if (!model || model.meta?.mode !== 'world' || !Number.isSafeInteger(model.club?.id)) return null;
  const own = model.club.id, ligueId = model.meta.leagueId;
  const nos = (model.calendar || [])
    .filter(f => f && iso(f.date) && (f.home?.id === own || f.away?.id === own))
    .sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : 0);
  const reguliers = nos.filter(f => f.phase === 'league' && (f.competitionId ?? ligueId) === ligueId);
  const suivante = nos.find(f => !f.played);
  const today = [model.meta?.calendarToday, model.meta?.date].find(iso) || null;
  // Tant que le prochain match du club est un amical (même règle que la carte « Prochain adversaire » : un amical non joué,
  // pas encore passé, avant la prochaine rencontre officielle), la frise reste sur les seuls matchs officiels et n'en
  // cerne aucun.
  const amical = (model.amicaux || []).some(a => a && !a.played && iso(a.date) && (!today || a.date >= today) && (!suivante || a.date < suivante.date));
  const journees = reguliers.map(f => {
    const n = Number.isInteger(f.competitionRound) ? f.competitionRound + 1 : 0;
    const etat = f.played ? resultat(f, own) : suivante === f && !amical ? 'prochain' : 'avenir';
    return { n, date: f.date, etat, adversaire: (f.home?.id === own ? f.away : f.home)?.abbr || '', lieu: lieu(f, own) };
  });
  let prochain = null, autre = null;
  if (suivante) {
    const adv = suivante.home?.id === own ? suivante.away : suivante.home;
    const j = suivante.phase === 'league' && Number.isInteger(suivante.competitionRound) ? suivante.competitionRound + 1 : 0;
    const memeLigue = (suivante.competitionId ?? ligueId) === ligueId;
    // En ligue avec une pastille de phase (Barrages, Demi-finales, Finale) : c'est elle qui est cernée ; sinon une pastille de plus
    // (coupe, barrage d'accession, petite finale, match de maintien…).
    const enLigue = memeLigue && (suivante.phase === 'league' || Boolean(PHASES[suivante.phase]));
    prochain = {
      libelle: etape(suivante), journee: j, competitionId: suivante.competitionId ?? ligueId, enLigue,
      adversaire: adv?.abbr || adv?.name || '', lieu: lieu(suivante, own),
      date: suivante.date, heure: typeof suivante.kickoffLocal === 'string' ? suivante.kickoffLocal : '',
    };
    // Coupe, barrage d'accession… : une pastille de plus, cernée, pour que le prochain match se voie dans la frise.
    if (!enLigue && !amical) autre = { competitionId: prochain.competitionId, libelle: prochain.libelle, court: courte(suivante), date: suivante.date, memeLigue };
  }
  const annee = Number.isInteger(model.meta?.seasonStartYear) ? model.meta.seasonStartYear + 1 : (today ? +today.slice(0, 4) + (today.slice(5) > '07-01' ? 1 : 0) : null);
  const echus = (model.squad || []).filter(p => p && p.contractEnd === model.meta?.season).length;
  const ligueFinie = reguliers.length > 0 && reguliers.every(f => f.played);
  return {
    journees, prochain, autre, phases: phases(model, own, ligueFinie, amical ? null : suivante, nos), amical,
    mercato: mercato(model, today),
    contrats: { date: annee ? annee + '-07-01' : null, nombre: echus },
  };
}

module.exports = Object.freeze({ build, etape });
