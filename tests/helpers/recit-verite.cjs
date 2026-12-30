'use strict';
// Vérité des phrases du récit d'après-match : chaque fait affirmé est recalculé ici, sans le code du récit, depuis d'autres
// sources (fil des marques, historique, classement et journaux APRÈS validation du résultat). Une phrase inconnue est une faute.
const lireClub = `({club:S.club,saison:S.season,bonus:(id=>{try{const r=CDWorldCareer.rows(S,CDWorldCareer.leagueId(S)).find(x=>x.clubId===S.club);return r?.bonus??null}catch(e){return null}})(),
 histoire:(S.history||[]).filter(r=>Array.isArray(r.pair)&&r.pair.includes(S.club)).map(r=>({id:r.fixtureId,pair:r.pair,score:r.score})),
 debuts:S.memoireJoueurs?.debuts||[],detail:S.matchNotes?.detail||{},memoire:(S.memoireClub?.saisons||[]).filter(l=>l.club===S.club)})`;
const avant = lire => lire(lireClub), apres = lire => lire(lireClub);

function controler(c, a, club) {
  const fautes = [], ok = (vrai, x) => { if (!vrai) fautes.push(x); };
  const { titre: t, souvenir: s } = c.recit || {}, u = c.camp, nous = c.score[u], eux = c.score[1 - u], e = nous - eux;
  if (!t) return ['pas de phrase-titre'];
  ok(!/[{}]|undefined|NaN/.test(t.texte + (s?.texte || '')), 'gabarit visible : ' + t.texte);
  const issue = e > 0 ? 'victoire' : e < 0 ? 'defaite' : 'nul';
  ok(t.issue === issue || e === 0, 'issue ' + t.issue + ' pour ' + nous + '-' + eux);
  // Fil : écart après chaque marque, minute ; lu dans les marques affichées au bilan.
  const fil = c.marques.map(m => ({ min: m.minute, e: m.score[u] - m.score[1 - u], s: [m.score[u], m.score[1 - u]] })), x = t.texte, sg = e > 0 ? 1 : -1;
  const precedents = c.avant.histoire.map(r => { const k = r.pair.indexOf(club); return r.score[k] - r.score[1 - k]; });
  const n = Number((x.match(/\d+/) || [])[0]);
  const alaMinute = x.match(/à la (\d+)e/), min = alaMinute ? Number(alaMinute[1]) : /sirène/.test(x) ? 81 : null;
  if (min) ok(fil.some(m => min === 81 ? m.min > 80 : m.min === min), 'aucune marque à la minute dite : ' + x);
  const suite = v => { let k = 0; for (let i = precedents.length - 1; i >= 0 && Math.sign(precedents[i]) === v; i--) k++; return k; };
  const menaitTard = v => fil.some((m, i) => m.e * v > 0 && (fil[i + 1]?.min ?? 999) >= 70);
  const pire = Math.max(0, ...fil.map(m => -m.e * sg));
  switch (t.cle) {
    case 'retournement': ok(menaitTard(-sg), 'pas de retournement tardif'); break;
    case 'remontee': ok(pire >= 12 && n === pire, 'remontée de ' + pire + ' : ' + x); break;
    case 'exploit': ok(c.force === 'underdog' && e >= 0, 'pas outsiders'); break;
    case 'favori': ok(c.force === 'favorite' && e <= 0, 'pas favoris'); break;
    case 'large': ok(Math.abs(e) >= 25, 'écart ' + e); break;
    case 'arrache': ok(fil.at(-1) && fil.some((m, i) => m.min >= 75 && (fil[i - 1]?.e ?? 0) === 0 && m.e * sg > 0), 'pas d’égalité rompue tard'); break;
    case 'premiere': ok(precedents.length >= 3 && precedents.every(p => p <= 0) && e > 0, 'pas la première victoire'); break;
    case 'finSerie': ok(suite(-sg) >= 3 && (!n || n === suite(-sg)), 'série ' + suite(-sg) + ' : ' + x); break;
    case 'parfait': ok(precedents.every(p => p > 0) && n === precedents.length + 1, 'pas de sans-faute'); break;
    case 'serie': ok(n === suite(sg) + 1, 'série ' + (suite(sg) + 1) + ' : ' + x); break;
    case 'bout': ok(fil.every(m => m.e > 0), 'pas mené de bout en bout'); break;
    case 'court': ok(Math.abs(e) <= 7, 'écart ' + e); break;
    case 'net': ok(Math.abs(e) > 7 && Math.abs(e) < 25, 'écart ' + e); break;
    case 'nulArrache': ok(e === 0 && menaitTard(-1), 'nul arraché'); break;
    case 'nulPerdu': ok(e === 0 && menaitTard(1), 'nul perdu'); break;
    case 'bonusArrache': case 'bonusPerdu': {
      // Classement du club : le point est là (ou pas) une fois le résultat validé (championnat seulement).
      const gagne = a.bonus !== null && c.avant.bonus !== null ? a.bonus - c.avant.bonus : null;
      if (gagne !== null && a.enLigue !== false) ok((gagne > 0) === (t.cle === 'bonusArrache'), 'bonus au classement ' + gagne + ' : ' + x);
      break;
    }
    case 'derby': case 'departage': case 'prolongation': case 'nul': break;
    default: ok(false, 'cas inconnu ' + t.cle);
  }
  // Faits cités dans la tournure, quel que soit le cas.
  const pause = c.marques.filter(m => !/^(4[1-9]|[5-9]\d)/.test(m.horloge) || /^40\+/.test(m.horloge)).map(m => m.score[u] - m.score[1 - u]).at(-1) ?? 0;
  const es = [c.essais[u], c.essais[1 - u]], h60 = fil.filter(m => m.min <= 60).at(-1)?.s || [0, 0];
  if (/Menés à la pause/.test(x)) ok(pause < 0, 'pause ' + pause + ' : ' + x);
  if (/Devant à la pause/.test(x)) ok(pause > 0, 'pause ' + pause + ' : ' + x);
  if (/égalité à la pause/.test(x)) ok(pause === 0, 'pause ' + pause + ' : ' + x);
  if (/après l’heure de jeu/.test(x)) ok(/encaissé|Rideau/.test(x) ? h60[1] === eux : h60[0] === nous, 'heure de jeu : ' + x);
  if (/Moins d’essais/.test(x)) ok(es[0] < es[1], 'essais ' + es); if (/Plus d’essais/.test(x)) ok(es[0] > es[1], 'essais ' + es); if (/Autant d’essais/.test(x)) ok(es[0] === es[1], 'essais ' + es);
  if (/Aucun essai|pas un essai encaissé|Pas un essai pour eux/.test(x)) ok(es[1] === 0, 'essais ' + es);
  if (/Pas un essai(, et| pour nous)/.test(x)) ok(es[0] === 0, 'essais ' + es);
  if (/chez eux, de|déplacement|chez plus fort|coup chez eux/.test(x)) ok(u === 1, 'lieu : ' + x);
  if (/maison|Bien reçus|chez nous, de|notre public/.test(x)) ok(u === 0, 'lieu : ' + x);
  if (/déroulé|vu le jour|sens unique|Sans partage|Match maîtrisé/.test(x)) ok(fil.every(m => m.e >= 0), 'menés dans le match : ' + x);
  if (/Menés un moment/.test(x)) ok(fil.some(m => m.e < 0), 'jamais menés : ' + x);
  if (/Rien n’a marché/.test(x)) ok(nous <= 10, 'marqué ' + nous + ' : ' + x);
  const ecartDit = x.match(/(\d+) points? (?:d’écart|d’avance|de moins|dans la vue)|(?:Battus|Gagné|succès|perdu)[^.]* de (\d+) point|[+−](\d+)/);
  if (ecartDit && t.cle !== 'remontee') ok(Number(ecartDit[1] || ecartDit[2] || ecartDit[3]) === Math.abs(e), 'écart dit ' + ecartDit[0] + ' pour ' + e);
  if (s) {
    const id = s.joueur, lignes = id ? a.detail[id] || [] : [], moments = a.debuts.filter(d => d[0] === id && d[9] === club);
    if (id) ok(c.minutes[id] > 0 && lignes.length > 0, 'souvenir d’un joueur qui n’a pas joué');
    const total = lignes.filter(l => l[3] > 0).length + a.memoire.reduce((k, l) => k + (l.joueurs.find(j => j[0] === id)?.[2] || 0), 0);
    if (s.cle === 'debuts') ok(total === 1, 'débuts au ' + total + 'e match');
    if (s.cle === 'premierEssai') ok(c.marques.some(m => m.joueur === id && /^essai/.test(m.nature)) && moments.filter(d => d[1] === 3).length === 1 && !c.avant.debuts.some(d => d[0] === id && d[1] === 3), 'premier essai non confirmé par le journal des débuts');
    if (s.cle === 'cap') ok(Number(s.texte.match(/\d+/)[0]) === total, 'cap ' + s.texte + ' pour ' + total);
    if (s.cle === 'plusLarge') ok(precedents.every(p => p < e), 'pas la plus large');
  }
  return fautes;
}

// Ce que disait le bilan avant : la seule puce de Gabi (apres_match_verdict.gd, puce_gabi).
function puceGabi(raisons) {
  let garder = '';
  for (const r of raisons || []) {
    if (r.levier === 'rapport') continue;
    if (r.sens === 'negatif') return 'Chantier : ' + r.levierLabel.toLowerCase();
    garder ||= r.levierLabel.toLowerCase();
  }
  return garder ? 'À garder : ' + garder : 'Rien d’alarmant';
}

// Variété d'une suite de textes : {affiches, differents, max, ecartMin} ; nombres effacés (« 3 victoires » = « 5 victoires »).
function variete(textes) {
  const vus = new Map(), dernier = new Map(); let ecartMin = null;
  textes.forEach((t, i) => {
    if (!t) return;
    const k = t.replace(/\d+/g, '#').replace(/à la #e|après la sirène/, '@');
    vus.set(k, (vus.get(k) || 0) + 1);
    if (dernier.has(k)) ecartMin = Math.min(ecartMin ?? Infinity, i - dernier.get(k));
    dernier.set(k, i);
  });
  return { affiches: textes.filter(Boolean).length, differents: vus.size, max: Math.max(0, ...vus.values()), ecartMin };
}
function afficherVariete(nom, lignes) {
  for (const [quoi, lire] of [['avant (puce de Gabi)', l => l.gabi], ['titre', l => l.titre?.texte], ['souvenir', l => l.souvenir?.texte]]) {
    const v = variete(lignes.map(lire));
    console.log(nom + ' · ' + quoi + ' : ' + v.affiches + ' affichés, ' + v.differents + ' différents, plus répété ' + v.max + ' fois, plus petit écart ' + (v.ecartMin ?? '-'));
  }
}
module.exports = { avant, apres, controler, puceGabi, variete, afficherVariete };
