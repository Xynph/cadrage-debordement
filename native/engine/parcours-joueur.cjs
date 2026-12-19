'use strict';
// Parcours d'un joueur du club (fiche joueur, onglet « Parcours », 19/12/2026) : une frise datée assemblée, sans rien inventer,
// à partir de ce que la carrière garde déjà (mémoire des joueurs : arrivées, débuts, effectifs de saison, faits de parcours ;
// mémoire du club : capitaines ; palmarès : titres). Fonction pure : aucune écriture, aucun hasard.
//
// Entrée : {releve: clubLife.memoireJoueurs, memoire: clubLife.memoireClub, titres: Map(saison → nombre de titres)}.
// Sortie : {id: [[saison, semaine|-1, genre, a, b, c, d]]} du plus ancien au plus récent ; un joueur sans fait n'y figure pas
// (fiche vide). Semaine -1 = fait de saison entière, rangé en fin de saison. Genres :
//   arrivee {a: motif|null, b: Niveau|null}   debut {a: moment 1 convocation | 2 titularisation | 3 essai, b: Niveau|null}
//   bilan {a: matchs, b: essais, c: minutes, d: Niveau de fin de saison|null}  capitaine  titre {a: nombre}   blessure {a: semaines}   retour {a: semaines|null}
//   prolongation {a: saison de fin}   pret {a: club d'accueil}   finpret   depart {a: motif, b: destination}
// Le Niveau est la valeur brute déjà exposée par la mémoire des joueurs : l'écran la passe par la connaissance du staff
// (lettre, ou rien pour un joueur jamais observé) ; la frise ne porte aucune seconde note.
const RANG = Object.freeze({ arrivee: 0, debut: 1, prolongation: 2, pret: 3, blessure: 4, retour: 5, finpret: 6, depart: 8, bilan: 9, capitaine: 10, titre: 11 });
const FAITS = Object.freeze([null, 'blessure', 'retour', 'prolongation', 'pret', 'finpret']);
const obj = x => !!x && typeof x === 'object' && !Array.isArray(x);
const entier = x => Number.isSafeInteger(x);

function build({ releve, memoire, titres } = {}) {
  const out = new Map();
  if (!obj(releve)) return {};
  const poser = (id, saison, semaine, genre, a = null, b = null, c = null, d = null) => {
    if (!entier(saison) || id == null) return;
    const l = out.get(String(id)) ?? out.set(String(id), []).get(String(id));
    l.push([saison, entier(semaine) ? semaine : -1, genre, a, b, c, d]);
  };
  for (const m of releve.mouvements ?? []) {
    // [saison, sens, id, semaine, montant, niveau, motif, destination]
    if (!Array.isArray(m)) continue;
    if (m[1] === 1) poser(m[2], m[0], m[3], 'arrivee', m[6] ?? null, m[5] ?? null);
    else if (m[1] === -1) poser(m[2], m[0], m[3], 'depart', m[6] ?? null, m[7] ?? null);
  }
  for (const d of releve.debuts ?? []) if (Array.isArray(d)) poser(d[0], d[2], d[3], 'debut', d[1], d[8] ?? null);
  for (const f of releve.faits ?? []) if (Array.isArray(f) && FAITS[f[1]]) poser(f[0], f[2], f[3], FAITS[f[1]], f[4] ?? null);
  // Bilan de chaque saison où le joueur a vraiment joué (minutes ou matchs) : jamais une ligne à zéro inventée.
  const totaux = new Map(); // `${id}:${saison}` → [matchs, essais] (joueurs formés au club, instantané des notes de match)
  for (const r of releve.totaux ?? []) if (Array.isArray(r)) totaux.set(r[0] + ':' + r[1], [r[2], r[3]]);
  const lignesClub = new Map();
  for (const l of [...(memoire?.saisons ?? []), ...(memoire?.courant ? [memoire.courant] : [])]) if (obj(l)) lignesClub.set(l.saison, l);
  const joue = new Map(); // saison → Set(id)
  for (const s of releve.saisons ?? []) {
    if (!Array.isArray(s)) continue;
    const [saison, , joueurs] = s;
    for (const j of joueurs ?? []) {
      if (!Array.isArray(j)) continue;
      const id = String(j[0]), tot = totaux.get(id + ':' + saison);
      const matchs = tot ? tot[0] : null, essais = tot ? tot[1] : null, minutes = j[1] | 0;
      if (!(minutes > 0) && !(matchs > 0)) continue;
      poser(id, saison, -1, 'bilan', matchs, essais, minutes, j[2] ?? null);
      (joue.get(saison) ?? joue.set(saison, new Set()).get(saison)).add(id);
    }
  }
  for (const [saison, l] of lignesClub) {
    const cap = l.capitaine?.id;
    if (cap != null) poser(cap, saison, -1, 'capitaine');
  }
  for (const [saison, n] of titres instanceof Map ? titres : []) {
    if (!(n > 0)) continue;
    for (const id of joue.get(saison) ?? []) poser(id, saison, -1, 'titre', n);
  }
  const res = {};
  for (const [id, l] of out) {
    const vus = new Set();
    res[id] = l.filter(r => { const k = JSON.stringify(r); return vus.has(k) ? false : (vus.add(k), true); })
      .sort((x, y) => x[0] - y[0] || (x[1] < 0 ? 999 : x[1]) - (y[1] < 0 ? 999 : y[1]) || RANG[x[2]] - RANG[y[2]]);
  }
  return res;
}
const files = Object.freeze([]), commands = Object.freeze([]);
function factory() { return { build, validate: () => true, execute() { throw Error('Aucune commande du parcours.'); } }; }
module.exports = { files, commands, factory, build };
