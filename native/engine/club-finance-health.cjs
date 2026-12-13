'use strict';
// Santé financière des clubs, façon Football Manager (demande de Léo du 18/11/2026 : « ça doit rester léger pour le
// joueur, ce n'est pas un jeu de comptabilité »). Trois choses visibles, aucun chiffre de plus :
//   - une étiquette : Fragile, Correcte, Saine, Riche ;
//   - le type de propriétaire : association, groupe actionnaire, mécène ;
//   - une mini-courbe des résultats des trois dernières saisons (résultat avant l'apport du propriétaire).
//
// Étiquette : caisse nette (trésorerie moins la dette) rapportée à la réserve que le club se fixe (club-budget.cjs,
// reserveCible : 10 à 20 % des recettes, 20 à 30 % en Pro D2, 30 à 45 % en Nationale). La caisse retenue est la plus
// basse entre le départ de la saison et aujourd'hui : l'étiquette ne clignote pas d'une semaine à l'autre, mais une
// saison qui tourne mal se voit. Un club en dette ou à découvert est fragile.
//   Fragile  : moins de la moitié de sa réserve, ou endetté ;
//   Correcte : entre la moitié et la réserve entière ;
//   Saine    : réserve couverte ;
//   Riche    : une fois et demie la réserve (au-delà, l'excédent est normalement réinvesti : il faut le vouloir).
const ETIQUETTES = Object.freeze({ fragile: 'Fragile', correcte: 'Correcte', saine: 'Saine', riche: 'Riche' });
const SEUILS = Object.freeze({ correcte: 0.5, saine: 1, riche: 1.5 });
// Une dette sous 10 % de la réserve (reliquat d'un découvert remboursé) ne suffit pas à rendre un club fragile.
const DETTE_TOLEREE = 0.1;
const PROPRIETAIRES = Object.freeze({ association: 'Association', entreprise: 'Groupe actionnaire', mecene: 'Mécène' });
const HISTORIQUE = 3;

const fini = x => typeof x === 'number' && Number.isFinite(x);

// pret : part de la dette due à l'actionnaire (club-owner.cjs) : elle pèse sur la caisse nette, sans rendre fragile à elle seule.
function etiquette({ tresorerie, depart = tresorerie, reserve, dette = 0, pret = 0 }) {
  if (!fini(tresorerie)) return null;
  const caisse = Math.min(tresorerie, fini(depart) ? depart : tresorerie), d = fini(dette) && dette > 0 ? dette : 0;
  if (tresorerie < 0) return 'fragile';
  if (!(fini(reserve) && reserve > 0)) return caisse - d > 0 ? 'correcte' : 'fragile';
  if (d - (fini(pret) && pret > 0 ? Math.min(pret, d) : 0) > DETTE_TOLEREE * reserve) return 'fragile';
  const r = (caisse - d) / reserve;
  return r >= SEUILS.riche ? 'riche' : r >= SEUILS.saine ? 'saine' : r >= SEUILS.correcte ? 'correcte' : 'fragile';
}

// Historique compact d'un club : [[saison, résultat en milliers d'euros], …], trois saisons au plus, une par saison.
function historiser(liste, saison, resultat) {
  const propre = (Array.isArray(liste) ? liste : []).filter(x => Array.isArray(x) && Number.isInteger(x[0]) && fini(x[1]) && x[0] !== saison);
  propre.push([saison, Math.round(resultat / 1000)]);
  return propre.sort((a, b) => a[0] - b[0]).slice(-HISTORIQUE);
}

// Fiche d'un club pour l'interface : rien d'autre que l'étiquette, le propriétaire et la courbe.
function fiche({ tresorerie, depart, reserve, dette, pret, type, historique }) {
  const e = etiquette({ tresorerie, depart, reserve, dette, pret });
  return {
    etiquette: e, libelle: e ? ETIQUETTES[e] : null,
    proprietaire: Object.hasOwn(PROPRIETAIRES, type ?? '') ? { type, libelle: PROPRIETAIRES[type] } : null,
    courbe: (Array.isArray(historique) ? historique : []).map(([saison, k]) => ({ saison, resultat: k * 1000 })),
  };
}
// Ordre du classement financier : de la plus solide à la plus fragile (caisse nette sur réserve).
function solidite({ tresorerie, depart = tresorerie, reserve, dette = 0 }) {
  if (!fini(tresorerie)) return -Infinity;
  const caisse = Math.min(tresorerie, fini(depart) ? depart : tresorerie) - (fini(dette) ? dette : 0);
  return fini(reserve) && reserve > 0 ? caisse / reserve : caisse / 1e6;
}

// Carte des puissances (Finances > Classement) : masse salariale et trésorerie des autres clubs vues par le staff (bruit stable
// d'estimationStaff), ramenées à des positions de 0 à 1 dans le championnat (le plus bas à 0, la médiane à 0,5, le plus haut
// à 1). Aucun montant ne sort d'ici. puissance : fourchette de la moyenne des deux positions, d'autant plus étroite que le
// staff est bon ; pour le club du manager, ses vrais comptes et une fourchette réduite à un point.
const borner = x => Math.max(0, Math.min(1, x));
const millieme = x => Math.round(borner(x) * 1000) / 1000;
function echelle(valeurs) {
  const tri = [...valeurs].sort((a, b) => a - b), n = tri.length;
  const min = tri[0], max = tri[n - 1], milieu = (tri[Math.floor((n - 1) / 2)] + tri[Math.ceil((n - 1) / 2)]) / 2;
  return v => v <= milieu ? (milieu > min ? 0.5 * (v - min) / (milieu - min) : 0.5) : 0.5 + 0.5 * (v - milieu) / (max - milieu);
}
function estimer(lignes, niveau, graine, estimationStaff) {
  if (!lignes.length || lignes.some(l => !fini(l.masse) || !fini(l.tresorerie))) return [];
  const vu = (l, champ) => l.own ? l[champ] : Math.sign(l[champ]) * estimationStaff(Math.abs(l[champ]), niveau, champ + '|' + l.id + '|' + graine, 1000);
  const vues = lignes.map(l => ({ own: !!l.own, masse: vu(l, 'masse'), tresorerie: vu(l, 'tresorerie') }));
  const x = echelle(vues.map(v => v.masse)), y = echelle(vues.map(v => v.tresorerie));
  const marge = 0.03 + (80 - Math.max(45, Math.min(80, fini(niveau) ? niveau : 45))) / 400;
  return vues.map(v => {
    const px = x(v.masse), py = y(v.tresorerie), p = (px + py) / 2, demi = v.own ? 0 : marge;
    return { x: millieme(px), y: millieme(py), puissance: [millieme(p - demi), millieme(p + demi)] };
  });
}

// Code exécuté dans le moteur (après club-budget.cjs) : historique tenu à la clôture de chaque club (budgetCloturer),
// fiche d'un club et classement financier d'un championnat. Attend : nativeClubHealth (ce module).
//   S.clubFinances = {version:1, clubs:{"<id>":[[saison, k€], …]}}
const BRANCHEMENT = `
const santeEtat=()=>{const f=S.clubFinances;if(!f||f.version!==1||!f.clubs||typeof f.clubs!=='object'||Array.isArray(f.clubs))S.clubFinances={version:1,clubs:{}};return S.clubFinances;};
function santeHistoriser(id,resultat,saison=S.season){if(!Number.isFinite(resultat))return;const f=santeEtat();f.clubs[id]=nativeClubHealth.historiser(f.clubs[id],saison,resultat);}
function santeEntrees(id){
 const c=S.clubs[id],b=typeof budgetLisible==='function'&&budgetLisible(S.clubBudget)?S.clubBudget.clubs[id]:null;
 const info=typeof worldClub==='function'?worldClub(id):null;
 return {tresorerie:c?.cash,depart:b?.depart,reserve:b?.reserve,dette:info?.debt||0,pret:typeof pretRestant==='function'?pretRestant(id):0,type:b?.type,historique:S.clubFinances?.clubs?.[id]||[]};
}
function santeFiche(id){return S&&S.clubs[id]?nativeClubHealth.fiche(santeEntrees(id)):null;}
// Classement financier du championnat d'un club : du plus solide au plus fragile.
function santeClassement(id){
 if(!S||typeof budgetLigue!=='function')return [];
 const lg=budgetLigue(id);
 const lignes=S.clubs.filter(c=>budgetLigue(c.id)===lg).map(c=>{const e=santeEntrees(c.id);return {id:c.id,name:c.name,abbr:c.abbr,color:c.color,slug:c.slug,own:c.id===S.club,solidite:nativeClubHealth.solidite(e),...nativeClubHealth.fiche(e)};})
  .sort((a,b)=>b.solidite-a.solidite||a.id-b.id).map(({solidite,...x})=>x);
 // Estimations du staff, en lecture seule (ni hasard consommé ni donnée gardée).
 if(typeof budgetMasse!=='function'||typeof nativeClubBudget==='undefined')return lignes;
 const r=typeof budgetResponsable==='function'&&S.clubs[S.club]?budgetResponsable(S.clubs[S.club]):null;
 const vues=nativeClubHealth.estimer(lignes.map(x=>({id:x.id,own:x.own,masse:budgetMasse(S.clubs[x.id])*52,tresorerie:S.clubs[x.id].cash})),r?r.niveau:45,S.season+'|'+(r?.id??''),nativeClubBudget.estimationStaff);
 return lignes.map((x,i)=>vues[i]?{...x,estimation:vues[i]}:x);
}
`;

module.exports = Object.freeze({ ETIQUETTES, SEUILS, DETTE_TOLEREE, PROPRIETAIRES, HISTORIQUE, etiquette, historiser, fiche, solidite, estimer, BRANCHEMENT });
