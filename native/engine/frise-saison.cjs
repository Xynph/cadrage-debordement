'use strict';
// « Frise de la saison » (bandeau du Bureau, maquette B choisie par Léo le 14/12/2026) : lecture seule du modèle déjà
// construit. Aucun tirage, aucune écriture : une carrière rechargée d'avant se reconstruit de son historique
// (calendrier du club : `played` / `score`, contrats, bracket de la ligue, fenêtre des mutations).
// build(model) → null hors carrière Monde, sinon
//   { journees:[{n, date, etat:'V'|'N'|'D'|'joue'|'prochain'|'avenir', adversaire, lieu}],
//     prochain:{libelle, adversaire, lieu, date, heure, journee}|null,
//     phases:[{cle, libelle, date, etat:'joue'|'courant'|'avenir'|'hors'}],
//     mercato:{ouvert, date}|null, contrats:{date, nombre} }
const VENTE = require('./vente-joueurs.json');

const ISO = /^\d{4}-\d{2}-\d{2}$/;
const iso = v => typeof v === 'string' && ISO.test(v);
const PHASES = { barrage: 'Barrages', elimination: 'Barrages', quarter: 'Quarts', semi: 'Demi-finales', final: 'Finale' };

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

function phases(model, own, ligueFinie) {
  const ligue = (model.leagues || []).find(l => l.id === model.meta?.leagueId);
  const etapes = ligue?.bracket?.stages;
  if (!Array.isArray(etapes)) return [];
  // « Hors » seulement quand c'est acquis : têtes de série réellement qualifiées (base « qualified » ou « done »). Une
  // projection du classement du jour (base « projected ») bouge à chaque journée : jamais un « éliminé » avant l'heure.
  const { seeds: graines, basis } = ligue.bracket;
  const acquis = basis === 'qualified' || basis === 'done';
  const hors = acquis && Array.isArray(graines) && graines.length > 0 && graines.every(Number.isInteger) && !graines.includes(own);
  const sorties = [];
  let courant = false;
  for (const e of etapes) {
    const libelle = PHASES[e.phase];
    if (!libelle || !Array.isArray(e.matches) || !e.matches.length) continue;
    if (sorties.some(s => s.cle === e.phase || s.libelle === libelle)) continue;
    const dates = e.matches.map(m => m.date).filter(iso).sort();
    const joue = e.matches.every(m => m.played);
    let etat = hors ? 'hors' : joue ? 'joue' : 'avenir';
    if (!hors && !joue && ligueFinie && !courant) { etat = 'courant'; courant = true; }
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
  const journees = reguliers.map(f => {
    const n = Number.isInteger(f.competitionRound) ? f.competitionRound + 1 : 0;
    const etat = f.played ? resultat(f, own) : suivante === f ? 'prochain' : 'avenir';
    return { n, date: f.date, etat, adversaire: (f.home?.id === own ? f.away : f.home)?.abbr || '', lieu: lieu(f, own) };
  });
  let prochain = null;
  if (suivante) {
    const adv = suivante.home?.id === own ? suivante.away : suivante.home;
    const j = suivante.phase === 'league' && Number.isInteger(suivante.competitionRound) ? suivante.competitionRound + 1 : 0;
    prochain = {
      libelle: j ? 'J' + j : (PHASES[suivante.phase] || suivante.phase || ''),
      journee: j, adversaire: adv?.abbr || adv?.name || '', lieu: lieu(suivante, own),
      date: suivante.date, heure: typeof suivante.kickoffLocal === 'string' ? suivante.kickoffLocal : '',
    };
  }
  const today = [model.meta?.calendarToday, model.meta?.date].find(iso) || null;
  const annee = Number.isInteger(model.meta?.seasonStartYear) ? model.meta.seasonStartYear + 1 : (today ? +today.slice(0, 4) + (today.slice(5) > '07-01' ? 1 : 0) : null);
  const echus = (model.squad || []).filter(p => p && p.contractEnd === model.meta?.season).length;
  const ligueFinie = reguliers.length > 0 && reguliers.every(f => f.played);
  return {
    journees, prochain, phases: phases(model, own, ligueFinie),
    mercato: mercato(model, today),
    contrats: { date: annee ? annee + '-07-01' : null, nombre: echus },
  };
}

module.exports = Object.freeze({ build });
