'use strict';
// Prolongations confiées au directeur sportif (décision de Léo, 17/11/2026, suite de #870).
//
// Mesure de #870 : un manager qui ne prolonge personne voit sa masse salariale et son effectif fondre (les contrats
// échus ne sont remplacés que pour compléter la feuille). Case « Confier aussi les prolongations au staff »
// (S.manager.delegation.contracts, absente = cochée, comme « Confier aussi la composition au staff ») : de mars à
// juin, le directeur sportif du club joué tranche lui-même les fins de contrat que le manager n'a pas réglées.
//
// Règles :
//  - Jugement imparfait : il voit chaque joueur à travers sa compétence (note estimée de club-directions.cjs,
//    bruit selon son trait « évaluation » ; potentiel estimé de même). Il peut garder un joueur moyen ou laisser
//    partir un bon : comme les choix de joueurs façon FM.
//  - Il prolonge les joueurs utiles au salaire qu'ils demandent (askingWage), dans la limite de la masse que le club
//    s'autorise (budgetLimites) et jamais au-dessus du plafond de la ligue ; les autres partent à l'échéance.
//  - Un groupe complet d'abord (décision de Léo, 27/12/2026, marque groupeComplet) : il garde de quoi payer une
//    quarantaine de joueurs, puis sert les cadres avec le reste, quitte à laisser partir une ou deux vedettes trop
//    chères (planifierGroupe). Avant : les mieux notés jusqu'au bout du budget, et un gros club à 30 joueurs en deux ans.
//  - Il n'empiète pas sur le manager : un joueur en discussion avec lui, ou qui a rompu les discussions, est laissé.
//  - Chaque décision part en courrier (club-mail.cjs, types ds_prolongation et ds_depart) avec des réponses :
//    annuler une prolongation, prolonger quand même, ou lui donner une consigne (économe, jeunes, équilibre).
//  - Filet : si la saison se termine avant qu'il ait tranché (case cochée tard), il tranche à la bascule de saison.
//  - Mode Monde uniquement ; décision déterministe (empreinte par joueur et saison, jamais le flux de hasard).

const FENETRE = Object.freeze({ debut: 3, fin: 6 }); // mois du calendrier : mars à juin
const CONSIGNES = Object.freeze({
  equilibre: { part: 1, label: 'équilibre' },
  econome: { part: 0.92, label: 'économe' },
  jeunes: { part: 1, label: 'miser sur les jeunes' },
});
const RAISONS = Object.freeze({
  cadre: 'Il compte à son poste, je préfère ne pas prendre le risque de le perdre.',
  jeune: 'Il a encore de la marge et il ne coûte pas cher : je le garde.',
  profondeur: 'On manque de monde à son poste pour la saison prochaine.',
  effectif: 'Il nous faut du nombre pour la saison prochaine, il fera l’affaire.',
  niveau: 'À mon avis, il n’a plus le niveau pour nous.',
  budget: 'Le garder nous ferait dépasser la masse salariale que le club s’autorise.',
  plafond: 'Le plafond salarial de la ligue ne le permet pas.',
  groupe: 'Au salaire qu’il demande, je ne pourrais plus payer un groupe complet la saison prochaine.',
  tresorerie: 'La trésorerie ne permet pas de payer la prime de signature.',
  quota: 'Formé en France : il nous le faut pour le quota.',
});

// Groupe complet (planifierGroupe) : effectif à atteindre ; écart au niveau du club accepté pour y arriver, et âge jusqu'où
// un joueur bon marché y a sa place quel que soit son niveau ; ce que vaut une place remplie, en points de valeur ;
// vedettes sacrifiées au plus par saison, salaire qui en fait une (en parts égales du budget) et gain demandé pour en
// sacrifier une (part de ce qu'elle apporte au-dessus d'un joueur de complément).
const GROUPE = Object.freeze({ cible: 40, ecart: 16, ageJeune: 23, place: 8, vedettes: 2, salaireVedette: 1.75, gain: 0.2 });

// Effectif complet et quota de formation (28/12/2026, marque quotaStaff) : joueurs à garder au moins par famille de poste
// (pilier, talonneur, deuxième ligne, troisième ligne, mêlée, ouverture, ailier, centre, arrière) et joueurs formés en France
// à garder pour aligner 16 par feuille malgré les blessures.
const POSTES_MINIMUM = Object.freeze([4, 3, 3, 4, 2, 2, 3, 3, 2]);
// Sous ce plancher (titulaire et remplaçant), la limite que le club s'autorise ne retient plus le staff.
const POSTES_PLANCHER = Object.freeze([3, 2, 3, 3, 2, 2, 2, 2, 2]);
const FORMES_MINIMUM = 22;

// Après le plan : reprend les moins chers des joueurs écartés tant qu'un poste ou le quota manque. Jamais au-dessus du plafond
// de la ligue ni de la trésorerie. La limite que le club s'autorise n'est dépassée que pour le plancher par poste et le quota.
// x.postes : joueurs sous contrat la saison prochaine par famille ; x.formes : {min, restants} (null hors quota).
function completer(plan, candidats, x) {
  const par = new Map(candidats.map(c => [c.id, c])), out = new Map(plan.map(d => [d.id, d]));
  const gardes = plan.filter(d => d.decision === 'prolonge').map(d => par.get(d.id));
  let engage = x.engage + gardes.reduce((t, c) => t + c.demande, 0);
  let caisse = (Number.isFinite(x.tresorerie) ? x.tresorerie : Infinity) - gardes.reduce((t, c) => t + c.prime, 0);
  const moinsChers = candidats.filter(c => out.get(c.id).decision !== 'prolonge')
    .sort((a, b) => a.demande - b.demande || b.estime - a.estime || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const garder = (manque, convient, raison, sousLimite) => {
    for (const c of moinsChers) {
      if (manque <= 0) return;
      if (!convient(c) || out.get(c.id).decision === 'prolonge') continue;
      const bornes = x.bornesAvec?.(c, gardes) || x, plafond = Math.min(bornes.plafond ?? Infinity, sousLimite ? bornes.limite ?? Infinity : Infinity);
      if (engage + c.demande > plafond || c.prime > caisse) continue;
      engage += c.demande; caisse -= c.prime; gardes.push(c); manque--;
      out.set(c.id, { id: c.id, decision: 'prolonge', raison });
    }
  };
  const postes = (minima, sousLimite) => minima.forEach((min, fam) => garder(min - x.postes[fam] - gardes.filter(c => c.fam === fam).length, c => c.fam === fam, 'profondeur', sousLimite));
  postes(POSTES_PLANCHER, false);
  if (x.formes) garder(x.formes.min - x.formes.restants - gardes.filter(c => c.forme).length, c => c.forme, 'quota', false);
  postes(POSTES_MINIMUM, true);
  return plan.map(d => out.get(d.id));
}

// Valeur perçue d'un joueur pour le club, selon la consigne du manager.
function valeur(c, consigne) {
  const marge = Math.max(0, c.potentiel - c.estime);
  let v = c.estime;
  if (consigne === 'jeunes') v += c.age <= 24 ? 2 + Math.min(6, marge * 0.5) : c.age >= 31 ? -3 : 0;
  else if (c.age <= 23) v += Math.min(3, marge * 0.3);
  if (c.age >= 33) v -= 3;
  return v;
}

// Plan pur (testé à part) : candidats {id, estime, potentiel, age, demande (hebdo), ancien (salaire actuel), prime,
// profondeur}, contexte {base, engage (masse hebdo déjà engagée la saison prochaine), limite, plafond, tresorerie,
// restants (joueurs sous contrat la saison prochaine), cible (effectif visé), consigne}.
// bornesAvec(candidat, gardes) permet de compter les crédits de formation des prolongations proposées.
// place : salaire hebdomadaire d'un joueur de complément ; s'il est donné, un groupe complet passe d'abord (planifierGroupe).
function planifier(candidats, x) {
  if (x.postes) return completer(planifier(candidats, { ...x, postes: null }), candidats, x);
  if (Number.isFinite(x.place)) return planifierGroupe(candidats, x);
  const consigne = CONSIGNES[x.consigne] ? x.consigne : 'equilibre';
  const bornesFixes = { limite: x.limite, plafond: Number.isFinite(x.plafond) ? x.plafond : Infinity };
  const tries = candidats.map(c => ({ ...c, valeur: valeur(c, consigne) }))
    .sort((a, b) => b.valeur - a.valeur || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  let engage = x.engage, caisse = Number.isFinite(x.tresorerie) ? x.tresorerie : Infinity;
  const out = [], gardes = [];
  for (const c of tries) {
    const effectif = x.restants + gardes.length;
    let motif = null;
    if (c.valeur >= x.base - 6) motif = c.age <= 23 && c.potentiel - c.estime >= 4 ? 'jeune' : 'cadre';
    else if (c.profondeur < 2 && c.valeur >= x.base - 12) motif = 'profondeur';
    else if (effectif < x.cible && c.valeur >= x.base - 10) motif = 'effectif';
    else if (consigne === 'jeunes' && c.age <= 22 && c.potentiel >= x.base - 4) motif = 'jeune';
    if (!motif) { out.push({ id: c.id, decision: 'libere', raison: 'niveau' }); continue; }
    const { limite, plafond } = x.bornesAvec?.(c, gardes) ?? bornesFixes;
    if (engage + c.demande > plafond) { out.push({ id: c.id, decision: 'libere', raison: 'plafond' }); continue; }
    if (engage + c.demande > limite * CONSIGNES[consigne].part) { out.push({ id: c.id, decision: 'libere', raison: 'budget' }); continue; }
    if (c.prime > caisse) { out.push({ id: c.id, decision: 'libere', raison: 'tresorerie' }); continue; }
    engage += c.demande; caisse -= c.prime; gardes.push(c);
    out.push({ id: c.id, decision: 'prolonge', raison: motif });
  }
  return out;
}

// Un groupe complet d'abord. Même ordre que planifier (du plus utile au moins utile, jusqu'au bout du budget), mais tant
// qu'il manque du monde, le directeur sportif laisse partir un joueur trop cher si l'argent rendu garde, parmi ceux qui
// restent à trancher, plus de valeur dans le groupe : une ou deux vedettes au plus, jamais pour l'argent d'une recrue
// qui n'existe pas. Groupe complet : personne n'est sacrifié.
function planifierGroupe(candidats, x) {
  const consigne = CONSIGNES[x.consigne] ? x.consigne : 'equilibre', part = CONSIGNES[consigne].part;
  const bornesFixes = { limite: x.limite, plafond: Number.isFinite(x.plafond) ? x.plafond : Infinity };
  const complement = x.base - GROUPE.ecart;
  // Fait nombre : pas trop loin du niveau, ou jeune au salaire d'un joueur de complément.
  const faitNombre = c => c.valeur >= complement || c.age <= GROUPE.ageJeune && c.demande <= x.place;
  const tries = candidats.map(c => ({ ...c, valeur: valeur(c, consigne) }))
    .sort((a, b) => b.valeur - a.valeur || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const essayer = sacrifies => {
    let engage = x.engage, caisse = Number.isFinite(x.tresorerie) ? x.tresorerie : Infinity, apport = 0;
    const out = [], gardes = [];
    for (const c of tries) {
      const effectif = x.restants + gardes.length, libere = raison => out.push({ id: c.id, decision: 'libere', raison });
      let motif = null;
      if (c.valeur >= x.base - 6) motif = c.age <= 23 && c.potentiel - c.estime >= 4 ? 'jeune' : 'cadre';
      else if (c.profondeur < 2 && c.valeur >= x.base - 12) motif = 'profondeur';
      else if (effectif < x.cible && c.valeur >= x.base - 10 || effectif < GROUPE.cible && faitNombre(c)) motif = 'effectif';
      else if (consigne === 'jeunes' && c.age <= 22 && c.potentiel >= x.base - 4) motif = 'jeune';
      if (!motif) { libere('niveau'); continue; }
      if (sacrifies.has(c.id)) { libere(sacrifies.get(c.id)); continue; }
      const bornes = x.bornesAvec?.(c, gardes) ?? bornesFixes, limite = bornes.limite * part, masse = engage + c.demande;
      if (masse > bornes.plafond) { libere('plafond'); continue; }
      if (masse > limite) { libere('budget'); continue; }
      if (c.prime > caisse) { libere('tresorerie'); continue; }
      engage = masse; caisse -= c.prime; gardes.push(c); apport += Math.max(0, c.valeur - complement) + (effectif < GROUPE.cible ? GROUPE.place : 0);
      out.push({ id: c.id, decision: 'prolonge', raison: motif });
    }
    return { out, gardes, apport };
  };
  const vedette = (x.bornesAvec?.(tries[0], []) ?? bornesFixes).limite * part / GROUPE.cible * GROUPE.salaireVedette;
  const star = c => c.demande >= vedette, prix = c => star(c) ? Math.max(1, (c.valeur - complement) * GROUPE.gain) : 1;
  const sacrifies = new Map(); // id → raison
  let plan = essayer(sacrifies), vedettes = 0;
  while (x.restants + plan.gardes.length < GROUPE.cible) {
    const gardes = new Set(plan.gardes), chers = tries.filter(c => c.demande > x.place && !sacrifies.has(c.id));
    let mieux = null;
    const tenter = ecartes => {
      const departs = ecartes.filter(c => gardes.has(c)), stars = departs.filter(star).length;
      if (!departs.length || stars && vedettes + stars > GROUPE.vedettes) return;
      const essai = essayer(new Map([...sacrifies, ...ecartes.map(c => [c.id, gardes.has(c) ? 'groupe' : 'budget'])]));
      const gain = essai.apport - plan.apport;
      if (gain >= departs.reduce((t, c) => t + prix(c), 0) && (!mieux || gain > mieux.gain)) mieux = { gain, essai, ecartes, stars };
    };
    for (const c of chers) tenter([c]);
    // Un départ seul ne suffit pas toujours : deux ensemble, ou un départ sans reprendre aussitôt un autre joueur cher.
    if (!mieux) chers.forEach((a, k) => chers.slice(k + 1).forEach(b => tenter([a, b])));
    if (!mieux) break;
    for (const c of mieux.ecartes) sacrifies.set(c.id, gardes.has(c) ? 'groupe' : 'budget');
    plan = mieux.essai; vedettes += mieux.stars;
  }
  return plan.out;
}

// Saisons ajoutées selon l'âge, bornées par la retraite prévue (années de contrat restantes, saison en cours comprise).
function saisonsAjoutees(age, anneesCarriere) {
  const voulu = age <= 26 ? 3 : age <= 30 ? 2 : 1;
  return Math.max(0, Math.min(voulu, anneesCarriere - 1));
}

// Conseil du staff sur chaque contrat, toute l'année (revue FM27 idée 12 « contrats en un coup d'œil », décision de Léo du
// 23/11/2026) : la même grille que les prolongations ci-dessus, avec le même jugement imparfait du directeur sportif,
// appliquée à tout l'effectif et pas seulement aux fins de contrat de mars à juin. Lecture seule : rien n'est décidé.
// Conseils : prolonger, partir (laisser partir à l'échéance), vendre, vente (déjà en vente ou offre en cours), garder.
// c : {estime, potentiel, age, reste (saisons de contrat après la saison en cours : 0 = fin cette saison),
//      possibles (saisons qu'il peut encore signer, saisonsAjoutees), profondeur (joueurs de sa famille de poste encore
//      sous contrat la saison prochaine), part (part de la masse salariale), vente (bool), decision ('libere' si le
//      directeur sportif l'a déjà laissé partir cette saison)}.
// x : {base (niveau du club), effectif (nombre de joueurs), consigne}.
const CONSEILS = Object.freeze(['prolonger', 'partir', 'vendre', 'vente', 'garder']);
const RAISONS_CONSEIL = Object.freeze({
  vente: 'Vente en cours',
  decide: 'Départ décidé à l’échéance',
  retraite: 'Fin de carrière',
  cadre: 'Compte à son poste',
  jeune: 'Jeune avec de la marge',
  profondeur: 'Manque de monde à son poste',
  niveau: 'Plus le niveau',
  salaire: 'Salaire élevé pour son niveau',
  effectif: 'Utile au groupe',
});
function conseiller(c, x) {
  if (c.vente) return { conseil: 'vente', raison: 'vente' };
  if (c.decision === 'libere') return { conseil: 'partir', raison: 'decide' };
  const v = valeur(c, x.consigne), marge = Math.max(0, c.potentiel - c.estime);
  if (c.reste <= 0) {
    if (c.possibles < 1) return { conseil: 'partir', raison: 'retraite' };
    if (v >= x.base - 6) return { conseil: 'prolonger', raison: c.age <= 23 && marge >= 4 ? 'jeune' : 'cadre' };
    if (c.profondeur < 2 && v >= x.base - 12) return { conseil: 'prolonger', raison: 'profondeur' };
    return { conseil: 'partir', raison: 'niveau' };
  }
  // Dernière année de contrat la saison prochaine : verrouiller tôt les jeunes prometteurs et les cadres.
  if (c.reste === 1 && c.possibles >= 1) {
    if (c.age <= 24 && marge >= 6) return { conseil: 'prolonger', raison: 'jeune' };
    if (c.age <= 29 && v >= x.base + 3) return { conseil: 'prolonger', raison: 'cadre' };
  }
  if (c.age >= 30 && v < x.base - 8 && c.part > 1.2 / Math.max(1, x.effectif)) return { conseil: 'vendre', raison: 'salaire' };
  if (c.age >= 24 && v < x.base - 14) return { conseil: 'vendre', raison: 'niveau' };
  return { conseil: 'garder', raison: v >= x.base - 3 ? 'cadre' : 'effectif' };
}

// Prolongation signée par le directeur sportif, salaire applicable à la bascule.
function joueurEnAttente(e, joueurs, saison) {
  if ((e.d !== 'prolonge' && e.etat !== 'force') || e.etat === 'annule') return null;
  return joueurs.find(p => p.id === e.id && p.contractEnd === e.end && p.contractEnd > saison) || null;
}

const eurosHebdo = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 });
const effetSaison = ' par semaine dès la saison prochaine';
const conditionsSignature = salaire => eurosHebdo.format(salaire) + effetSaison;

function debutAnnonce(e, nom) {
  const saison = globalThis.libelleSaison?.(e.end) ?? String(e.end);
  return nom + ' prolonge jusqu’à la fin de la saison ' + saison + ', à ';
}
const finAnnonce = e => e.etat === 'force' ? '.' : ' (décision du directeur sportif).';

function annonce(e, nom) {
  return debutAnnonce(e, nom) + conditionsSignature(e.salary) + finAnnonce(e);
}

function corrigerPromesses(s, plafond) {
  const bureau = s?.manager?.contractDesk;
  if (!s?.worldMode || s.franceMode || bureau?.season !== s.season) return false;
  const joueurs = s.clubs[s.club].players;
  const annuel = salaire => Math.round(salaire * 52).toLocaleString('fr-FR').replace(/[\u202f\u00a0]/g, ' ');
  let modifie = false;
  for (const e of bureau.decisions) {
    if (!joueurEnAttente(e, joueurs, s.season)) continue;
    const salaire = Math.min(e.salary, plafond), corrige = salaire !== e.salary;
    if (salaire === plafond) {
      // Une annonce de prolongation alimente le fil, la boîte du manager et le journal du mercato.
      // Une reprise précédente peut avoir borné la promesse en conservant son annonce d’origine.
      const debut = debutAnnonce(e, e.name), fin = effetSaison + finAnnonce(e);
      const actualiser = texte => {
        if (!texte.startsWith(debut) || !texte.endsWith(fin)) return texte;
        const devise = texte.slice(debut.length, -fin.length);
        const montant = Number(devise.replace(/\D/g, ''));
        if (montant <= plafond || eurosHebdo.format(montant) !== devise) return texte;
        modifie = true;
        return debut + eurosHebdo.format(salaire) + fin;
      };
      if (s.news) s.news = s.news.map(actualiser);
      for (const t of s.economy?.transfers || []) if (t.season === s.season) t.text = actualiser(t.text);
      for (const m of s.manager.inbox || []) if (m.season === s.season) m.title = actualiser(m.title);
    }
    if (e.date && !e.final && (corrige || e.etat === 'force')) {
      for (const m of s.clubMail?.mails || []) {
        if (m.player !== e.id || m.date < e.date) continue;
        if (corrige && m.type === 'ds_prolongation' && m.vars.salaire === annuel(e.salary)) {
          m.vars.salaire = annuel(salaire);
        }
        if (e.etat === 'force' && m.type === 'ds_depart' && m.choice === 'garder') {
          const verdict = 'À ' + conditionsSignature(salaire) + '.';
          if (m.verdict !== verdict) {
            m.verdict = verdict;
            modifie = true;
          }
        }
      }
    }
    e.salary = salaire;
    modifie ||= corrige;
  }
  return modifie;
}

// Code exécuté dans le moteur (après le BRANCHEMENT de club-budget.cjs) : attend nativeProlongations (ce module).
const BRANCHEMENT = `
const dsContratsMonde=()=>!!S&&!S.franceMode&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&!!S.manager?.delegation;
const dsContratsActif=()=>dsContratsMonde()&&S.manager.delegation.contracts!==false;
const dsContratsConsigne=()=>{const c=S.manager?.delegation?.contractsPolicy;return nativeProlongations.CONSIGNES[c]?c:'equilibre';};
const dsContratsBureau=()=>{const m=S.manager;if(!m.contractDesk||m.contractDesk.season!==S.season)m.contractDesk={season:S.season,decisions:[]};return m.contractDesk;};
const dsContratsAujourdhui=()=>{try{return CDWorldCareer.calendarToday(S);}catch(e){return null;}};
const dsContratsHash=t=>{let h=2166136261;for(let i=0;i<t.length;i++){h^=t.charCodeAt(i);h=Math.imul(h,16777619)>>>0;}return (h>>>0)/4294967296;};
function dsContratsEnAttente(e){return nativeProlongations.joueurEnAttente(e,club().players,S.season);}
function dsContratsSalaireSuivant(p){
 const b=S.manager?.contractDesk;
 const e=b&&b.season===S.season?b.decisions.find(x=>x.id===p.id&&dsContratsEnAttente(x)===p):null;
 if(!e)return p.salary||0;
 return contractRulesVersion()>=2?Math.min(e.salary,CONTRACT_MAX_WEEKLY_WAGE):e.salary;
}
const dsContratsHistorique=()=>contractRulesVersion()<0;
const dsContratsSalaireDemande=p=>{const demande=askingWage(p,'renew');return contractRulesVersion()<=-3?demande:Math.min(CONTRACT_MAX_WEEKLY_WAGE,demande);};
// Règles des salaires (version 3 des contrats) : le directeur sportif raisonne sur l'effectif de juillet
// (arrivées et départs déjà conclus, ligue de la saison suivante, crédits de formation). Avant, calcul de main.
const dsContratsJuillet=()=>contractRulesVersion()>=3;
// Le filet intersaison intervient après le vieillissement et l'exécution des pré-contrats et achats.
function dsContratsJoueurProjete(p,salaire){
 const age=p.age+Number(S.development?.rolledSeason!==S.season);
 return {id:p.id,fam:p.fam,age,salary:salaire};
}
function dsContratsMouvements(){
 const sorties=new Set(),arrivees=[];
 for(const x of (typeof calJoueMouvements==='function'?calJoueMouvements():[])){
  if(x.de===S.club)sorties.add(x.playerId);
  if(x.vers!==S.club)continue;
  const p=S.clubs[x.de]?.players.find(q=>q.id===x.playerId);
  if(p)arrivees.push(dsContratsJoueurProjete(p,x.salaire));
 }
 return {sorties,arrivees};
}
// Prêts de la saison rendus à la clôture (CDNativeAcademy.returnLoans) : les prêtés du club reviennent, ceux qu'il
// accueille repartent.
function dsContratsPrets(){
 const prets=typeof CDNativeAcademy!=='undefined'&&typeof CDNativeAcademy.dueLoans==='function'?CDNativeAcademy.dueLoans(S):[];
 const partants=new Set(prets.filter(l=>l.to===S.club&&l.from!==S.club).map(l=>l.id)),vus=new Set(),revenants=[];
 // Empruntés (prets-entrants.cjs) : ils repartent eux aussi.
 for(const l of S.pretsEntrants?.prets||[])if(l.statut==='en-cours'&&l.vers===S.club)partants.add(l.joueur);
 for(const l of prets){
  if(l.from!==S.club||l.to===S.club||vus.has(l.id))continue;
  vus.add(l.id);
  const p=S.clubs[l.to]?.players.find(q=>q.id===l.id);
  if(p)revenants.push(p);
 }
 return {partants,revenants};
}
function dsContratsProjection(mouvements=dsContratsMouvements()){
 const restants=[],prets=dsContratsPrets();
 for(const p of club().players.concat(prets.revenants)){
  if(mouvements.sorties.has(p.id)||prets.partants.has(p.id)||p.espoirLoan||!Number.isFinite(p.contractEnd)||p.contractEnd<=S.season)continue;
  const q=dsContratsJoueurProjete(p,dsContratsSalaireSuivant(p));
  if(q.age<(p.dev?.retireAge??40))restants.push(q);
 }
 return restants.concat(mouvements.arrivees);
}
const dsContratsMasseProjetee=joueurs=>joueurs.reduce((t,p)=>t+p.salary,0);
function dsContratsLiguesJuillet(){
 const monde=S.worldMode,destinations=new Map();
 for(const id of Object.keys(monde.leagues)){
  const membres=monde.nationale?.movement?.[id]||monde.movement?.[id]||monde.japan?.movement?.[id]||[];
  for(const clubId of membres)destinations.set(clubId,id);
 }
 if(!destinations.has(S.club)||destinations.get(S.club)===budgetLigue(S.club))return null;
 return S.clubs.map(c=>destinations.get(c.id)??budgetLigue(c.id));
}
function dsContratsPlafond(joueurs,ligue,saison){
 const plafond=typeof budgetActif==='function'&&budgetActif()?budgetPlafondAnnuel(club(),joueurs,ligue,saison):null;
 return plafond?plafond/52:Infinity;
}
function dsContratsDirecteur(){const d=S.clubDirections?.clubs?.[S.club]?.director;return {nom:typeof d?.name==='string'?d.name:'',evaluation:Number.isFinite(d?.traits?.evaluation)?d.traits.evaluation:50};}
// Note et potentiel vus par le directeur sportif : même bruit que ses estimations de recrutement (club-directions).
function dsContratsVue(p,ev){
 let estime;
 try{estime=S.clubDirections&&typeof nativeClubDirections!=='undefined'?nativeClubDirections.estimate(club(),p,null):null;}catch(e){estime=null;}
 if(!Number.isFinite(estime))estime=roleNote(p)+(dsContratsHash('ds-eval|'+S.club+'|'+p.id+'|'+S.season)-.5)*2*(2+(100-ev)*.08);
 const amp=3+(100-ev)*.1,pot=(Number.isFinite(p.dev?.potential)?p.dev.potential:p.rating)+(dsContratsHash('ds-pot|'+S.club+'|'+p.id+'|'+S.season)-.5)*2*amp;
 return {estime:Math.round(estime*10)/10,potentiel:Math.round(pot*10)/10};
}
// Bornes hebdomadaires du directeur sportif. Avec l'effectif de juillet (joueurs) et les bornes de juillet du budget
// (budgetBornesJuillet), celles de cet effectif ; sinon, celles de l'effectif actuel.
function dsContratsLimites(joueurs=null,juillet=null){
 if(joueurs&&juillet)return juillet(joueurs);
 const c=club();let limite=Infinity;
 if(typeof budgetActif==='function'&&budgetActif()){const l=budgetLimites(false).get(c.id);if(l)limite=l.limite/52;}
 if(!Number.isFinite(limite)&&typeof aiRosterWageLimit==='function')limite=aiRosterWageLimit(c);
 return {limite,plafond:dsContratsPlafond(c.players)};
}
const dsContratsAgeEntree=p=>p.age+(contractRulesVersion()>=-1&&S.development?.rolledSeason===S.season?0:1);
function dsContratsDuree(p){
 const version=contractRulesVersion();
 if(version<=-3)return nativeProlongations.saisonsAjoutees(p.age,careerContractYears(p));
 ensureDevelopment(p);
 // Le filet intervient après le vieillissement annuel. La retraite borne les saisons jouables dès la rentrée.
 const ageEntree=p.age+(S.development?.rolledSeason===S.season?0:1);
 return nativeProlongations.saisonsAjoutees(version===-2?ageEntree-1:p.age,p.dev.retireAge-ageEntree+1);
}
// Contrats qui passent en juillet, au salaire promis. Une arrivée ou une vente conclue
// pour la bascule est déjà engagée, même si le joueur figure encore chez le vendeur.
function dsContratsMasseSuivante(joueurs){
 const mouvements=contractRulesVersion()>=2?calJoueMouvements():[];
 const depart=new Set(mouvements.filter(m=>m.de===S.club).map(m=>m.playerId));
 const arrivees=mouvements.reduce((s,m)=>s+(m.vers===S.club?m.salaire:0),0);
 const logement=p=>typeof negoAvantagesHebdo==='function'&&dsContratsContinue(p)?negoAvantagesHebdo({id:S.club,players:[p]}):0;
 return joueurs.reduce((s,p)=>s+(depart.has(p.id)?0:dsContratsSalaireSuivant(p)+logement(p)),arrivees);
}
const dsContratsContinue=p=>Number.isFinite(p.contractEnd)&&p.contractEnd>S.season&&dsContratsAgeEntree(p)<(p.dev?.retireAge??40);
function dsContratsRefusMasse(p,salaire){
 if(contractRulesVersion()<2||S.franceMode||!CDWorldCareer.active(S))return '';
 const autres=club().players.filter(q=>q.id!==p.id&&dsContratsContinue(q));
 const suivante=dsContratsMasseSuivante(autres)+salaire;
 const actuelle=S.phase==='ended'?0:(typeof budgetMasse==='function'?budgetMasse(club()):totalWages())-p.salary+salaire;
 const masse=Math.max(actuelle,suivante),{limite,plafond}=dsContratsLimites();
 if(masse>plafond)return nativeProlongations.RAISONS.plafond;
 return masse>limite?nativeProlongations.RAISONS.budget:'';
}
// Joueurs dont le contrat s'achève cette saison et que le directeur sportif peut trancher.
function dsContratsCandidats(bureau){
 const c=club(),decides=new Set(bureau.decisions.map(x=>x.id)),talks=S.economy?.talks||{};
 const enMain=new Set(Object.values(talks).filter(t=>t&&t.kind==='renew'&&['ready','counter','withdrawn'].includes(t.status)).map(t=>t.id));
 const choisis=recapContratsChoix();
 return c.players.filter(p=>p.contractEnd===S.season&&!decides.has(p.id)&&!enMain.has(p.id)&&choisis[p.id]!=='prolonger'&&choisis[p.id]!=='partir'&&!p.espoirLoan&&!(typeof onLoan==='function'&&onLoan(p.id))&&!(typeof pretEntrantEst==='function'&&pretEntrantEst(p.id))&&dsContratsDuree(p)>=1);
}
// Salaire d'un joueur de complément : au tiers de l'échelle des salaires du club (planifierGroupe). Rien pour une ligne de
// journal d'avant la marque groupeComplet : les mieux notés d'abord, comme à l'origine.
function dsContratsGroupe(c){
 if(globalThis.nativeAncienGroupeComplet===true)return {};
 const salaires=c.players.map(p=>p.salary).filter(n=>n>0).sort((a,b)=>a-b);
 return salaires.length?{place:salaires[Math.floor(salaires.length/3)]}:{};
}
// Ce qui manque aux joueurs déjà sous contrat la saison prochaine (marque quotaStaff). Rien pour une ligne d'avant.
function dsContratsBesoins(restants,candidats){
 if(globalThis.nativeAncienQuotaStaff===true)return {};
 const postes=Array(9).fill(0);for(const p of restants)if(p.fam>=0&&p.fam<9)postes[p.fam]++;
 const q=typeof CDJiff!=='undefined'&&CDJiff&&S.jiff?.version===1?CDJiff.quota(S,S.club):null;
 if(q?.kind!=='jiff')return {postes,formes:null};
 const tous=new Map(S.clubs.flatMap(c=>c.players.map(p=>[p.id,p]))),forme=p=>CDJiff.isJiff(S,tous.get(p.id)||p);
 for(const c of candidats)c.forme=forme(c);
 return {postes,formes:{min:nativeProlongations.FORMES_MINIMUM,restants:restants.filter(forme).length}};
}
// Tranche toutes les fins de contrat encore ouvertes. final : bascule de saison (pas de courrier, filet seulement).
function dsContratsTrancher(final){
 if(!dsContratsActif()||S.live)return 0;
 const juillet=dsContratsJuillet(),bureau=dsContratsBureau();
 const mouvements=juillet?dsContratsMouvements():null;
 const liste=dsContratsCandidats(bureau).filter(p=>!mouvements?.sorties.has(p.id));
 if(!liste.length)return 0;
 const c=club(),ds=dsContratsDirecteur();
 let candidats,plan;
 if(!juillet){
  const ids=new Set(liste.map(p=>p.id));
  const partants=dsContratsPrets().partants,restants=c.players.filter(p=>!ids.has(p.id)&&!partants.has(p.id)&&dsContratsContinue(p));
  const engage=dsContratsMasseSuivante(restants),{limite,plafond}=dsContratsLimites();
  const cible=typeof aiRosterTarget==='function'?aiRosterTarget(c):32;
  candidats=liste.map(p=>({id:p.id,fam:p.fam,age:p.age,...dsContratsVue(p,ds.evaluation),demande:dsContratsSalaireDemande(p),prime:contractFee(p,'renew'),profondeur:restants.filter(q=>q.fam===p.fam).length}));
  plan=nativeProlongations.planifier(candidats,{base:c.base,engage,limite,plafond,tresorerie:c.cash,restants:restants.length,cible,consigne:dsContratsConsigne(),...dsContratsGroupe(c),...dsContratsBesoins(restants,candidats)});
 }else{
  const restants=dsContratsProjection(mouvements),engage=dsContratsMasseProjetee(restants);
  const cible=typeof aiRosterTarget==='function'?aiRosterTarget(c):32;
  candidats=liste.map(p=>{
   const demande=dsContratsSalaireDemande(p);
   return {id:p.id,fam:p.fam,age:p.age,...dsContratsVue(p,ds.evaluation),demande,prime:contractFee(p,'renew'),
    profondeur:restants.filter(q=>q.fam===p.fam).length,juillet:dsContratsJoueurProjete(p,demande)};
  });
  const bornes=typeof budgetActif==='function'&&budgetActif()?budgetBornesJuillet(c,dsContratsLiguesJuillet()):null;
  const bornesAvec=(candidat,gardes)=>dsContratsLimites(restants.concat(gardes.map(q=>q.juillet),candidat.juillet),bornes);
  plan=nativeProlongations.planifier(candidats,{base:c.base,engage,bornesAvec,tresorerie:c.cash,restants:restants.length,cible,consigne:dsContratsConsigne(),...dsContratsGroupe(c),...dsContratsBesoins(restants,candidats)});
 }
 const date=dsContratsAujourdhui()||'';let n=0;
 for(const d of plan){
  const p=c.players.find(x=>x.id===d.id),q=candidats.find(x=>x.id===d.id);
  const entree={id:p.id,name:String(p.name||''),pos:String(p.pos||''),age:p.age,d:d.decision,raison:d.raison,oldSalary:p.salary,oldEnd:p.contractEnd,salary:p.salary,end:p.contractEnd,fee:0,date,etat:'actif',final:!!final};
  if(d.decision==='prolonge'){
   const ajout=dsContratsDuree(p);
   entree.salary=q.demande;entree.end=S.season+ajout;entree.fee=q.prime;
   if(entree.fee)ledgerEntry('Prolongation : '+p.name,-entree.fee);
   p.contractEnd=entree.end;
   transferEvent(nativeProlongations.annonce(entree,p.name));
  }
  bureau.decisions.push(entree);n++;
 }
 bureau.decisions=bureau.decisions.slice(-80);
 const gardes=plan.filter(x=>x.decision==='prolonge').length;
 if(final&&n)news('Fin de saison : le directeur sportif a prolongé '+gardes+' joueur'+(gardes>1?'s':'')+' et laissé partir '+(n-gardes)+' autre'+(n-gardes>1?'s':'')+' dont le contrat s’achevait.');
 return n;
}
// Après chaque commande (worker.cjs) : de mars à juin, le directeur sportif tranche ce qui reste ouvert.
function dsContratsObserver(){
 if(!dsContratsActif()||S.live||S.phase==='ended')return false;
 if(typeof CDPreseason!=='undefined'&&CDPreseason.pending(S))return false;
 const d=dsContratsAujourdhui();if(typeof d!=='string')return false;
 const mois=Number(d.slice(5,7));
 if(mois<nativeProlongations.FENETRE.debut||mois>nativeProlongations.FENETRE.fin)return false;
 return dsContratsTrancher(false)>0;
}
// Réponses du manager à un courrier du directeur sportif (club-mail.cjs) : '' si possible, sinon la raison.
function dsContratsRefus(kind,playerId){
 const bureau=S.manager?.contractDesk,e=bureau?.season===S.season?bureau.decisions.find(x=>x.id===playerId):null,p=club().players.find(x=>x.id===playerId);
 if(kind==='econome'||kind==='jeunes'||kind==='equilibre')return dsContratsConsigne()===kind?'C’est déjà sa consigne.':'';
 if(!e||!p)return 'Ce joueur ne fait plus partie de l’effectif.';
 if(kind==='annuler'){
  if(e.d!=='prolonge'||e.etat!=='actif'||p.contractEnd!==e.end)return 'Cette prolongation ne peut plus être annulée.';
  return '';
 }
 if(kind==='forcer'){
  const juillet=dsContratsJuillet(),mouvements=juillet?dsContratsMouvements():null;
  if(e.d!=='libere'||e.etat!=='actif'||p.contractEnd!==S.season||mouvements?.sorties.has(p.id))return 'Son contrat a déjà été réglé.';
  if(nativeProlongations.saisonsAjoutees(p.age,careerContractYears(p))<1)return 'Il arrive au bout de sa carrière.';
  let masse,plafond;
  if(!juillet){
   const partants=dsContratsPrets().partants,autres=club().players.filter(x=>x.id!==p.id&&!partants.has(x.id)&&Number.isFinite(x.contractEnd)&&x.contractEnd>S.season);
   plafond=dsContratsLimites().plafond;
   masse=dsContratsMasseSuivante(autres)+dsContratsSalaireDemande(p);
  }else{
   const projet=dsContratsProjection(mouvements).concat(dsContratsJoueurProjete(p,dsContratsSalaireDemande(p)));
   const ligue=typeof budgetActif==='function'&&budgetActif()?dsContratsLiguesJuillet()?.[S.club]:undefined;
   masse=dsContratsMasseProjetee(projet);plafond=dsContratsPlafond(projet,ligue,S.season+1);
  }
  if(masse>plafond)return 'Le plafond salarial de la ligue ne le permet pas.';
  if((club().cash??0)<contractFee(p,'renew'))return 'Trésorerie insuffisante pour la prime de signature.';
  return '';
 }
 return 'Réponse inconnue.';
}
function dsContratsAction(kind,playerId){
 const raison=dsContratsRefus(kind,playerId);if(raison)throw Error('Courrier du club : '+raison.replace(/\\.$/,''));
 if(kind==='econome'||kind==='jeunes'||kind==='equilibre'){S.manager.delegation.contractsPolicy=kind;return true;}
 const e=S.manager.contractDesk.decisions.find(x=>x.id===playerId),p=club().players.find(x=>x.id===playerId);
 if(kind==='annuler'){
  if(e.fee)ledgerEntry('Prolongation annulée : '+p.name,e.fee);
  p.contractEnd=e.oldEnd;e.etat='annule';
  // Nouveau salaire déjà versé depuis le 1er juillet : rendu avec l'ancien contrat.
  if(typeof calJuilletEtat==='function'&&calJuilletEtat()&&Number.isFinite(e.oldSalary))p.salary=e.oldSalary;
  transferEvent('La prolongation de '+p.name+' est annulée : il quittera le club à la fin de son contrat.');
  return true;
 }
 const ajout=nativeProlongations.saisonsAjoutees(p.age,careerContractYears(p)),salaire=dsContratsSalaireDemande(p),prime=contractFee(p,'renew');
 if(prime)ledgerEntry('Prolongation : '+p.name,-prime);
 p.contractEnd=S.season+ajout;e.etat='force';e.salary=salaire;e.end=p.contractEnd;e.fee=prime;
 transferEvent(nativeProlongations.annonce(e,p.name));
 return true;
}
// Conseil du staff sur chaque contrat du club, toute l'année (nativeProlongations.conseiller) : Map id → {conseil, raison}.
// Lu par model.cjs (squad[].conseilStaff). Lecture seule ; mode Monde.
function dsContratsConseils(){
 if(!dsContratsMonde()||!club())return null;
 const c=club(),ds=dsContratsDirecteur(),e=S.economy||{},bureau=S.manager?.contractDesk;
 const decides=new Map((bureau?.season===S.season?bureau.decisions:[]).filter(x=>x.etat!=='force'&&(x.d==='libere'||x.etat==='annule')).map(x=>[x.id,'libere']));
 const sous=c.players.filter(p=>Number.isFinite(p.contractEnd)&&!p.espoirLoan);
 const total=sous.reduce((t,p)=>t+(Number.isFinite(p.salary)?p.salary:0),0);
 const suivants=dsContratsJuillet()?dsContratsProjection():sous.filter(p=>p.contractEnd>S.season&&p.age+1<(p.dev?.retireAge??40)&&!(typeof pretEntrantEst==='function'&&pretEntrantEst(p.id)));
 const accord=id=>{try{return typeof venteAccord==='function'&&!!venteAccord(id);}catch(err){return false;}};
 const out=new Map();
 for(const p of sous){
  const vue=dsContratsVue(p,ds.evaluation);
  const vente=!!e.listings?.[p.id]||(e.offers||[]).some(o=>o.playerId===p.id&&o.expires>=e.week)||accord(p.id);
  out.set(p.id,nativeProlongations.conseiller({...vue,age:p.age,reste:p.contractEnd-S.season,possibles:dsContratsDuree(p),
   profondeur:suivants.filter(q=>q.id!==p.id&&q.fam===p.fam).length,part:total>0&&Number.isFinite(p.salary)?p.salary/total:0,vente,decision:decides.get(p.id)||null},
   {base:c.base,effectif:sous.length,consigne:dsContratsConsigne()}));
 }
 return out;
}
// Décisions du manager depuis le récap de la saison (écran 7, choix de Léo du 08/12/2026) : des intentions, changées d'un
// clic jusqu'à « Nouvelle saison ». S.manager.recapContrats = {season, choix:{id:'prolonger'|'partir'|'plus_tard'}}, écrit
// seulement par la commande recap_contract : un ancien journal n'en a pas, il se rejoue à l'identique.
function recapContratsChoix(){const r=S.manager?.recapContrats;return r&&r.season===S.season?r.choix:{};}
// Prolongation impossible : '' sinon 'veut_partir' (role-contrat.cjs), 'ailleurs' (pré-contrat signé) ou 'retraite'.
function recapContratBlocage(p){
 if(typeof pretEntrantEst==='function'&&pretEntrantEst(p.id))return 'pret';
 if(typeof rolePromisDepart==='function'&&rolePromisDepart(p.id))return 'veut_partir';
 if(typeof preContratRefusProlongation==='function'&&preContratRefusProlongation(p.id))return 'ailleurs';
 return p.dev&&dsContratsDuree(p)<1?'retraite':'';
}
// Lecture seule (season-recap.cjs) : état d'un contrat qui s'achève.
function recapContratEtat(p){
 if(!dsContratsMonde())return null;
 const b=S.manager.contractDesk,e=b&&b.season===S.season?b.decisions.find(x=>x.id===p.id):null;
 return {choix:recapContratsChoix()[p.id]||'',blocage:recapContratBlocage(p),staffDepart:!!e&&(e.d==='libere'&&e.etat==='actif'||e.etat==='annule'),delegue:dsContratsActif()};
}
// Joueur parti libre le 1er juillet (calContratsClubJuillet), toujours sans club.
function recapContratParti(id){
 const j=typeof calJuilletEtat==='function'?calJuilletEtat():null;
 return j&&j.libres?.includes(id)?S.economy.freeAgents.find(p=>p.id===id)||null:null;
}
function recapContratChoisir(id,choix){
 const p=dsContratsMonde()?club().players.find(x=>x.id===id)||recapContratParti(id):null;
 if(!p||!(p.contractEnd<=S.season)||!nativeProlongations.CHOIX_RECAP.includes(choix))throw Error('Ce contrat ne se décide pas ici.');
 if(choix==='prolonger'&&recapContratBlocage(p))throw Error('Ce joueur ne peut plus être prolongé.');
 S.manager.recapContrats={season:S.season,choix:{...recapContratsChoix(),[p.id]:choix}};
 return {recapContract:{playerId:p.id,choice:choix}};
}
// Au passage de saison, avant la bascule : les prolongations voulues sont négociées avec les règles ordinaires
// (nativeContratSigner : trésorerie, durée, patience de l'agent). Rien n'est acquis : une contre-demande n'est suivie que
// de 10 % au plus et dans la masse du club ; sinon le joueur part à l'échéance.
function recapContratsAppliquer(){
 for(const [id,choix] of Object.entries(recapContratsChoix())){
  if(choix!=='prolonger')continue;
  // Parti libre le 1er juillet et toujours sans club : le récap peut encore le reprendre (mêmes règles de prolongation).
  const parti=club().players.some(x=>x.id===id)?null:recapContratParti(id);
  if(parti){
   S.economy.freeAgents=S.economy.freeAgents.filter(x=>x!==parti);S.market=S.market.filter(x=>x.id!==id);
   parti.contractEnd=S.season;club().players.push(parti);
  }
  const p=club().players.find(x=>x.id===id);
  if(!p||!(p.contractEnd<=S.season)||recapContratBlocage(p))continue;
  const plancher=typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000;
  const salaire=Math.min(CONTRACT_MAX_WEEKLY_WAGE,Math.max(plancher,Math.round(dsContratsSalaireDemande(p))));
  try{
   const r=nativeContratSigner('extend_contract',{playerId:id,salary:salaire,years:dsContratsDuree(p),confirmed:true});
   const cle=talkKey(id,'renew'),t=S.economy.talks[cle];
   if(r.negotiation.status==='counter'&&t&&Number.isSafeInteger(t.acceptedSalary)&&t.acceptedSalary<=salaire*1.1&&!dsContratsRefusMasse(p,t.acceptedSalary)
     &&confirmContract(cle)&&typeof calendrierApresProlongation==='function')calendrierApresProlongation(id);
  }catch(e){}
  const b=S.manager.contractDesk;
  if(p.contractEnd>S.season&&b&&b.season===S.season)b.decisions=b.decisions.filter(x=>x.id!==id);
  else if(!(p.contractEnd>S.season))news(p.name+' n’a pas trouvé d’accord avec le club.');
  if(parti&&!(p.contractEnd>S.season)){
   club().players=club().players.filter(x=>x!==p);p.contractEnd=null;S.economy.freeAgents.push(p);S.market.push(p);
  }
 }
}
// Les prolongations du directeur sportif prennent effet avec la nouvelle saison : nouveau salaire le 1er juillet (calJuilletObserver)
// ou, au plus tard, à la bascule. Même valeur aux deux moments : l'application se rejoue sans effet.
function dsContratsSalairesAppliquer(){
 const version=contractRulesVersion(),b=S.manager.contractDesk;
 if(b&&b.season===S.season)for(const e of b.decisions){
  const p=dsContratsEnAttente(e);
  if(!p)continue;
  // La paie prend effet en juillet. Le montant promis par l'ancien directeur reste dans son dossier.
  p.salary=version<=-3?e.salary:Math.min(e.salary,CONTRACT_MAX_WEEKLY_WAGE);
  if(version===-2)e.salary=p.salary;
 }
}
// Filet de la bascule de saison : ce qui n'a pas été tranché l'est avant le départ des joueurs libres.
// Au 1er juillet (calContratsJuillet) puis, au plus tard, à la bascule : ce que le directeur sportif n'a pas tranché l'est.
function dsContratsSolder(){
 if(!dsContratsMonde())return;
 const version=contractRulesVersion();
 if(version===-1||version===1)nativeProlongations.corrigerPromesses(S,CONTRACT_MAX_WEEKLY_WAGE);
 dsContratsTrancher(true);
 dsContratsSalairesAppliquer();
}
const dsContratsSettleV1=settleContracts;
settleContracts=function(){
 if(S.economy&&S.economy.settled!==S.season)dsContratsSolder();
 return dsContratsSettleV1.apply(this,arguments);
};
`;

const CHOIX_RECAP = Object.freeze(['prolonger', 'partir', 'plus_tard']);

// Validation de sauvegarde (exécutée dans le moteur, S en argument implicite) : réglages et bureau du directeur sportif.
function valider(m, saison) {
  if (!m || typeof m !== 'object') return true;
  const d = m.delegation || {};
  if (d.contracts !== undefined && typeof d.contracts !== 'boolean') throw Error('Sauvegarde invalide : délégation des prolongations.');
  if (d.contractsPolicy !== undefined && !CONSIGNES[d.contractsPolicy]) throw Error('Sauvegarde invalide : consigne du directeur sportif.');
  const r = m.recapContrats;
  if (r !== undefined && !(r && typeof r === 'object' && Number.isSafeInteger(r.season) && r.season >= 1 && r.season <= saison && r.choix && typeof r.choix === 'object'
    && Object.keys(r.choix).length <= 200 && Object.entries(r.choix).every(([id, c]) => id.length <= 180 && CHOIX_RECAP.includes(c)))) throw Error('Sauvegarde invalide : décisions de contrats du récap.');
  const b = m.contractDesk;
  if (b === undefined) return true;
  const ok = b && typeof b === 'object' && Number.isSafeInteger(b.season) && b.season >= 1 && b.season <= saison && Array.isArray(b.decisions) && b.decisions.length <= 80
    && b.decisions.every(e => e && typeof e.id === 'string' && e.id.length <= 180 && ['prolonge', 'libere'].includes(e.d) && ['actif', 'annule', 'force'].includes(e.etat) && RAISONS[e.raison] !== undefined
      && Number.isFinite(e.salary) && Number.isFinite(e.oldSalary) && Number.isFinite(e.fee) && typeof e.name === 'string' && e.name.length <= 120 && typeof e.date === 'string' && e.date.length <= 10);
  if (!ok) throw Error('Sauvegarde invalide : décisions du directeur sportif.');
  return true;
}

module.exports = Object.freeze({ CHOIX_RECAP, FENETRE, CONSIGNES, RAISONS, CONSEILS, RAISONS_CONSEIL, GROUPE, POSTES_MINIMUM, POSTES_PLANCHER, FORMES_MINIMUM, valeur, planifier, conseiller, saisonsAjoutees, joueurEnAttente, conditionsSignature, annonce, corrigerPromesses, valider, BRANCHEMENT });
