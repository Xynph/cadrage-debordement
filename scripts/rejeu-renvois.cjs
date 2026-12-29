'use strict';
// Étude seule (29/12/2026, docs/renvois-manager-severite-20261229.md) : rejoue les réunions du conseil sur les lundis relevés par
// scripts/mesure-equilibre-saisons.cjs (`saisons[].lundis`), avec les réglages du jeu puis des sévérités hypothétiques.
// « actuel » : règles en cours de saison seules ; « equilibree » : avec le jugement de fin de saison, dans le jeu depuis le 29/12/2026.
// `renvoiJeu` : le renvoi vraiment décidé par le jeu pendant la mesure (motif, ou null).
// Aucune règle du jeu n'est lue ni changée à l'exécution de la partie. La logique copie reunion() de renvoi-manager.cjs ; le rejeu
// « actuel » est comparé à l'étape réellement relevée chaque lundi (colonne « écarts »).
// Après un premier renvoi, la carrière rejouée s'arrête (la suite n'aurait pas été la même).
// Usage : node scripts/rejeu-renvois.cjs m1.json m2.json …
const fs = require('node:fs'), path = require('node:path');
const REGLES = require('../native/engine/renvoi-manager.json');

const ACTUEL = { avert: 40, ultimatum: 35, retour: 40, renvoi: 15, delai: 6, protection: 10, fin: null };
// fin : jugement après la dernière journée ; renvoyé si le retard sur l'objectif atteint `places` ET la confiance est sous `sous`.
const SEVERITES = {
  actuel: ACTUEL,
  clemente: { ...ACTUEL, fin: { places: 6, sous: 40 } },
  // Retenue par Léo le 29/12/2026 : règle du jeu (renvoi-manager.json, finSaison ; jugement() de renvoi-manager.cjs).
  equilibree: { ...ACTUEL, fin: { places: REGLES.finSaison.placesRetard, sous: REGLES.finSaison.confiance } },
  dure: { ...ACTUEL, avert: 50, ultimatum: 42, retour: 50, renvoi: 20, fin: { places: 2, sous: 50 } },
  // Témoin : seuls les seuils en cours de saison durcis, sans jugement de fin de saison.
  seuilsSeuls: { ...ACTUEL, avert: 50, ultimatum: 42, retour: 50, renvoi: 20 }
};

const categorie = ecart => ecart >= 3 ? 'ratée' : ecart >= 1 ? 'moyenne' : 'réussie';

function rejouer(rapport, R) {
  const out = [];
  let st = null, fini = false;
  for (const s of rapport.saisons) {
    if (fini || s.incomplete || !s.lundis?.length) break;
    const L = s.lundis.filter(l => l.phase === 'league' && l.club === rapport.club);
    if (!L.length) break;
    st = { etape: 'serein', lettre: null, ultimatum: null, ultimatumSaison: false };
    const ligne = { saison: s.saison, avertissements: 0, ultimatums: 0, renvoi: null, renvoiJeu: s.renvoi?.renvois?.find(r => r.saison === s.saison)?.motif ?? null, ecarts: 0 };
    for (const l of L) {
      const restants = w => l.matchs.filter(x => x >= w).length;
      const calmer = (etape = 'serein') => { st.etape = etape; st.ultimatum = null; };
      const t = Math.max(l.trust, l.bilans[0]?.[1] ?? 0), w = l.w;
      const enPoste = (s.saison - 1) * l.max + w;
      const tenu = l.cible !== null && l.rang > 0 && l.joues > 0 && l.rang <= l.cible;
      (() => {
        if (!(enPoste >= R.protection && l.bilans.length && restants(w) >= REGLES.matchsRestantsMin)) { if (st.etape !== 'serein') calmer(); return; }
        if (st.etape !== 'serein' && t >= R.retour) return calmer();
        if (st.etape === 'serein') {
          if (t < R.avert) {
            st.etape = 'averti';
            if (st.lettre === null || w - st.lettre >= REGLES.delais.rappel) { st.lettre = w; ligne.avertissements++; }
          }
          return;
        }
        if (st.lettre === null || !l.bilans.some(b => b[0] >= st.lettre)) return;
        if (tenu) { if (st.etape === 'ultimatum') { st.ultimatumSaison = false; calmer('averti'); } return; }
        if (t < R.renvoi) { ligne.renvoi = { semaine: w, motif: 'confiance' }; return; }
        if (st.etape === 'ultimatum') {
          const u = st.ultimatum, M = REGLES.remontee;
          if (w < u.echeance) return;
          if (!u.remontee && l.rang > 0 && t - u.confiance >= M.confiance && u.rang - l.rang >= M.places) { u.remontee = true; u.echeance = w + M.sursis; return; }
          ligne.renvoi = { semaine: w, motif: 'ultimatum' }; return;
        }
        if (t < R.ultimatum && !st.ultimatumSaison && restants(w + R.delai) >= REGLES.matchsRestantsMin) {
          st.etape = 'ultimatum'; st.lettre = w; st.ultimatumSaison = true; ligne.ultimatums++;
          st.ultimatum = { echeance: w + R.delai, confiance: t, rang: l.rang };
        }
      })();
      if (R === ACTUEL && l.etape !== null && l.etape !== 'sans_club' && !ligne.renvoi && l.etape !== st.etape) ligne.ecarts++;
      if (ligne.renvoi) break;
    }
    // Fin de saison : dernier relevé de la saison (classement de la saison régulière, confiance après l'objectif jugé).
    const fin = s.semaines.at(-1), cible = L.at(-1).cible;
    const rang = [...s.lundis].reverse().find(l => l.club === rapport.club && l.rang > 0)?.rang ?? null;
    Object.assign(ligne, { rang, cible, ecart: rang - cible, confiance: fin.trust, plancher: Math.min(...s.semaines.map(x => x.trust)) });
    ligne.categorie = categorie(ligne.ecart);
    if (!ligne.renvoi && R.fin && ligne.ecart >= R.fin.places && fin.trust < R.fin.sous) ligne.renvoi = { semaine: 'fin', motif: 'bilan de saison' };
    out.push(ligne);
    if (ligne.renvoi) fini = true;
  }
  return out;
}

const fichiers = process.argv.slice(2);
if (!fichiers.length) throw Error('Indiquer au moins un relevé JSON.');
const total = {};
for (const f of fichiers) {
  const r = JSON.parse(fs.readFileSync(f, 'utf8'));
  for (const [nom, R] of Object.entries(SEVERITES)) for (const l of rejouer(r, R)) {
    console.log(JSON.stringify({ carriere: path.basename(f, '.json'), severite: nom, ...l }));
    const c = ((total[nom] ||= {})[l.categorie] ||= { saisons: 0, avertissements: 0, ultimatums: 0, renvois: 0 });
    c.saisons++; c.avertissements += l.avertissements > 0; c.ultimatums += l.ultimatums > 0; c.renvois += !!l.renvoi;
  }
}
console.log('TOTAL ' + JSON.stringify(total, null, 1));
