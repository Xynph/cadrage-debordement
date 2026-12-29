'use strict';
// Conseil de fatigue et avis du staff (décision du 02/12/2026) : pour faire souffler un titulaire, un spécialiste frais
// du poste même hors des 23, un dépanneur seulement faute de mieux ; l'avis du staff ne propose jamais un joueur sous
// 70 % de forme et ne contredit pas le conseil, ni avant (même joueur au poste d'un fatigué) ni après « Suivre le
// conseil ». Feuille toujours légale.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const outils = jeu => {
  const vm = code => jeu.bridge.vm.run(code);
  const json = code => JSON.parse(vm(`JSON.stringify(${code})`));
  const feuille = () => json('[S.lineup,S.reserves]');
  const remettre = f => vm(`(()=>{const f=${JSON.stringify(f)};S.lineup=f[0];S.reserves=f[1]})()`);
  // Mêmes fonctions que le modèle publié (selection.fatigue, selection.staffAdvice, selection.errors).
  const fatigue = () => json('nativePositionAptitudes.fatigueAdvice(club(),S.lineup,S.reserves,70)');
  const conseils = () => json('(staffSheetAdvice()||{conseils:[]}).conseils');
  const erreurs = () => json('sheetErrors()');
  // selection.slots[].mieuxIds : les seuls joueurs que la bulle de composition de Gabi peut proposer à chaque maillot.
  const mieux = () => json('staffSheetBetter()');
  // Familiarité au maillot (3 Confirmé, 4 Naturel : spécialiste ; en dessous : dépanneur).
  vm(`globalThis.__specialiste=(id,k)=>nativePositionAptitudes.project(player(id)).positionFamiliarityLevels[nativePositionAptitudes.positionNumber(k)-1]>=3`);
  const quota = () => json(`(()=>{const q=CDJiff.qualifierFor(S,S.club);return q?{n:[...S.lineup,...S.reserves].filter(id=>id&&q.yes(player(id))).length,cible:q.target}:null})()`);
  // Joueurs frais (au moins 75 % et 10 points de plus que le sortant), disponibles, hors XV, à leur aise au maillot.
  const frais = (slot, sortant, specialistes) => json(`(()=>{const c=club(),s=player(${JSON.stringify(sortant)});
    const f=CDWorldCareer.fixtures(S).find(f=>f.homeId===c.id||f.awayId===c.id);
    const repos=new Set((nativeSystems.domain('doublons').project().players||[]).filter(p=>p.mustRest).map(p=>p.id));
    return c.players.filter(p=>!p.injury&&!S.lineup.includes(p.id)&&!repos.has(p.id)&&!(f&&CDWorldCareer.clubReleaseOn(S,p.id,f.date))
      &&p.condition>=75&&p.condition>=s.condition+10&&slotEligible(p,${slot})&&nativePositionAptitudes.rating(p,${slot})>=40
      &&__specialiste(p.id,${slot})===${specialistes}).map(p=>p.id)})()`);
  const staffSous70 = ou => conseils()
    .filter(a => vm(`player(${JSON.stringify(a.staffId)}).condition`) < 70)
    .map(a => `${ou} staff n°${a.slot + 1} propose ${Math.round(vm(`player(${JSON.stringify(a.staffId)}).condition`))} %`);
  // Formes reproductibles : effectif entre 62 et 100 %, un titulaire sur trois entre 55 et 68 %.
  const formes = tirage => vm(`(()=>{const h=x=>{let n=2166136261;for(const c of String(x))n=Math.imul(n^c.charCodeAt(0),16777619);return n>>>0};
    for(const p of club().players)p.condition=62+h(p.id+':${tirage}')%39;
    S.lineup.forEach((id,i)=>{if((i+${tirage})%3===0)player(id).condition=55+h(id)%14})})()`);
  const alerteQuota = () => json('nativePositionAptitudes.quotaAdvice(club(),S.lineup,S.reserves)');
  // Échanges non qualifié -> qualifié encore compatibles avec le conseil et le staff, en plus de ceux déjà proposés
  // (recalculés ici, sans les règles du moteur) : { prevu, fatigues } avant « Suivre », { regles } après.
  const echangesPossibles = (faits, regle) => json(`(()=>{const c=club(),R=${JSON.stringify(regle)},faits=${JSON.stringify(faits)};
    const q=CDJiff.qualifierFor(S,c.id),feuille=[...S.lineup,...S.reserves],prevu=new Map(R.prevu||[]),entrants=new Set(prevu.values());
    const fatigues=new Set(R.fatigues||[]),regles=new Set(R.regles||[]);
    const f=CDWorldCareer.fixtures(S).find(f=>f.homeId===c.id||f.awayId===c.id);
    const repos=new Set((nativeSystems.domain('doublons').project().players||[]).filter(p=>p.mustRest).map(p=>p.id));
    const libres=c.players.filter(p=>q.yes(p)&&!p.injury&&!feuille.includes(p.id)&&!faits.some(x=>x.playerId===p.id)&&!repos.has(p.id)
      &&!(f&&CDWorldCareer.clubReleaseOn(S,p.id,f.date))&&p.condition>=70);
    const out=[];
    feuille.forEach((id,k)=>{const y=player(id);if(!y||q.yes(y)||faits.some(x=>x.slot===k)||regles.has(k)||entrants.has(id))return;
      for(const p of libres){
        if(p.condition<75&&y.condition>=75||(fatigues.has(k)?prevu.get(k)!==p.id:entrants.has(p.id)))continue;
        if(!(k<15?slotEligible(p,k):benchEligible(p,k-15))||k<15&&__specialiste(y.id,k)&&!__specialiste(p.id,k))continue;
        out.push('n°'+(k+1)+' '+p.id);return;
      }});
    return out})()`);
  // Nouvelle carrière et une semaine passée (la règle JIFF / EQP est alors en place), sans jouer de match.
  const club = id => { M.creer(jeu, id); jeu.regler(jeu.call('finish_round')); if (erreurs().length) jeu.call('auto_lineup'); assert.deepEqual(erreurs(), [], 'club ' + id + ' : feuille de départ valide'); };
  return { vm, json, feuille, remettre, fatigue, conseils, erreurs, mieux, quota, frais, staffSous70, formes, alerteQuota, echangesPossibles, club };
};

const lot = list => ({ changes: list.map(c => ({ slot: c.slot, playerId: c.playerId })) });

// Contrôle d'une alerte : l'avis du staff avant, « Suivre le conseil », puis les écarts constatés.
function suivre(jeu, o, ou, ecarts) {
  const changes = o.fatigue().changes, depart = o.feuille(), avant = o.quota();
  const legale = r => r.ok && !o.erreurs().length && (!avant || o.quota().n >= Math.min(avant.n, avant.cible));
  ecarts.sous70.push(...o.staffSous70(ou));
  // Avant de suivre : au poste d'un titulaire fatigué, le staff nomme le joueur du conseil ou se tait ; et il
  // n'envoie pas ailleurs un joueur que le conseil destine à un autre poste.
  const prevu = new Map(changes.map(c => [c.slot, c.playerId])), entrants = new Set(prevu.values());
  const fatigues = new Set(o.fatigue().starters.map(s => s.slot));
  for (const a of o.conseils()) {
    const contredit = fatigues.has(a.slot) ? prevu.get(a.slot) !== a.staffId : entrants.has(a.staffId);
    if (contredit) ecarts.avant.push(`${ou} n°${a.slot + 1}`);
  }
  // Bulle de composition de Gabi : au maillot d'un fatigué, au plus le joueur du conseil.
  o.mieux().forEach((ids, slot) => { if (fatigues.has(slot) && ids.some(id => id !== prevu.get(slot))) ecarts.gabi.push(`${ou} avant n°${slot + 1}`); });
  for (const c of changes) {
    if (o.vm(`__specialiste(${JSON.stringify(c.playerId)},${c.slot})`)) continue;
    const pris = new Set(changes.map(x => x.playerId));
    // Un spécialiste frais qui donne une feuille légale à la place de ce dépanneur : le conseil devait le prendre.
    for (const id of o.frais(c.slot, c.sortant, true).filter(id => !pris.has(id))) {
      const possible = legale(jeu.brut('set_lineup', lot(changes.map(x => x === c ? { slot: c.slot, playerId: id } : x))));
      o.remettre(depart);
      if (possible) { ecarts.depanneurs.push(`${ou} n°${c.slot + 1}`); break; }
    }
  }
  if (!changes.length) return;
  const r = jeu.brut('set_lineup', lot(changes));
  if (!legale(r)) { ecarts.illegales.push(`${ou} ${r.error || o.erreurs().join(' ') || 'quota'}`); o.remettre(depart); return; }
  const sortis = new Set(changes.map(c => c.sortant)), regles = new Set(changes.map(c => c.slot));
  for (const a of o.conseils()) {
    if (a.slot >= 15) continue;
    if (sortis.has(a.staffId)) ecarts.redemandes.push(`${ou} n°${a.slot + 1}`);
    else if (regles.has(a.slot)) ecarts.autres.push(`${ou} n°${a.slot + 1}`);
  }
  // Après : à un maillot réglé, la bulle de Gabi (candidats à 80 % au moins, gabi_avis.gd) n'a personne à proposer.
  o.mieux().forEach((ids, slot) => { if (regles.has(slot) && ids.some(id => o.vm(`player(${JSON.stringify(id)}).condition`) >= 80)) ecarts.gabi.push(`${ou} après n°${slot + 1}`); });
  ecarts.sous70.push(...o.staffSous70(ou));
}
const rien = () => ({ depanneurs: [], avant: [], redemandes: [], autres: [], gabi: [], sous70: [], illegales: [] });

test('Carrière jouée : conseil suivi, le staff ne redemande ni le joueur sorti ni un autre au poste réglé', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    let model = M.creer(jeu), vus = 0;
    const o = outils(jeu), ecarts = rien();
    for (let w = 0; w < 30 && vus < 3; w++) {
      model = jeu.regler(model);
      if (!model.selection.valid) model = jeu.call('auto_lineup');
      if (!model.next) { model = jeu.call('finish_round'); continue; }
      if (model.selection.fatigue?.changes.length) {
        vus++;
        assert.deepEqual(model.selection.slots.slice(0, 15).map(s => s.mieuxIds), o.mieux(), 'liste publiée pour la bulle de Gabi');
        suivre(jeu, o, 'J' + w, ecarts);
      }
      model = jeu.call('begin_match', { delegated: true, composition: false });
      model = skipMatchTalk(jeu.call('delegate'), jeu.call);
      model = jeu.call('finish_round');
    }
    assert.ok(vus >= 1, 'au moins une alerte de fatigue');
    assert.deepEqual(ecarts, rien());
  } finally { jeu.fermer(); }
});

// Plusieurs clubs et tirages de forme, sans jouer de matchs : sans quota, JIFF, EQP et inscriptions League One.
test('Plusieurs clubs et formes : spécialiste d’abord, staff jamais sous 70 % ni contre le conseil, feuille légale', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    const ecarts = rien(), o = outils(jeu);
    let alertes = 0, entrants = 0, horsGroupe = 0;
    for (const club of [102, 29, 30, 68]) {
      o.club(club);
      const depart = o.feuille();
      for (let tirage = 0; tirage < 6; tirage++) {
        o.remettre(depart);
        o.formes(tirage);
        const f = o.fatigue();
        assert.ok(f, 'club ' + club + ' : alerte de fatigue attendue');
        alertes++; entrants += f.changes.length; horsGroupe += f.changes.filter(c => !c.fromBench).length;
        suivre(jeu, o, `club ${club} tirage ${tirage}`, ecarts);
      }
    }
    console.log(`${alertes} alertes, ${entrants} entrants dont ${horsGroupe} hors des 23`);
    assert.ok(horsGroupe >= 1, 'au moins un entrant pris hors des 23');
    assert.deepEqual(ecarts, rien());
  } finally { jeu.fermer(); }
});

// Alerte de quota (JIFF en Top 14 / Pro D2, EQP en Premiership) : mêmes règles que le conseil et l'avis du staff.
test('Sous quota : l’alerte ne contredit ni le conseil de fatigue ni le staff, avant comme après « Suivre »', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    const o = outils(jeu);
    const vide = () => ({ contraires: [], sous70: [], depanneurs: [], contestes: [], muettes: [], illegales: [] });
    const ecarts = vide();
    let feuilles = 0, propositions = 0, sans = 0, apres = 0;
    // Top 14, Pro D2, Premiership.
    for (const club of [0, 29, 30]) {
      o.club(club);
      const depart = o.feuille();
      for (let tirage = 0; tirage < 8; tirage++) {
        o.remettre(depart);
        o.formes(tirage);
        // Retard calé sur la feuille du jour : il manque 3 qualifiés au prochain match. Au moins 8 feuilles déjà comptées ;
        // davantage quand la feuille du jour dépasse l'objectif : 8 feuilles ne suffiraient pas à créer ce retard (total négatif, carrière invalide).
        o.vm(`(()=>{S.jiff.counts[S.club]=[8,8*16];const p=CDJiff.project(),besoin=(p.effective+3)*p.remaining;
          const n=Math.max(8,Math.ceil(besoin/p.target)-p.remaining);
          S.jiff.counts[S.club]=[n,p.target*(n+p.remaining)-besoin]})()`);
        const ou = `club ${club} tirage ${tirage}`, alerte = o.alerteQuota(), f = o.fatigue();
        assert.ok(alerte && f, ou + ' : alertes de quota et de fatigue attendues');
        feuilles++;
        const controler = (a, quand, regles) => {
          const feuille = o.feuille().flat(), repos = o.fatigue();
          const prevu = new Map(repos?.changes.map(c => [c.slot, c.playerId])), entrants = new Set(prevu.values());
          const fatigues = new Set(repos?.starters.map(s => s.slot));
          for (const c of a.changes) {
            propositions++;
            const ici = `${ou} ${quand} n°${c.slot + 1}`;
            if (o.vm(`player(${JSON.stringify(c.playerId)}).condition`) < 70) ecarts.sous70.push(ici);
            if (c.slot < 15 && o.vm(`__specialiste(${JSON.stringify(c.sortant)},${c.slot})&&!__specialiste(${JSON.stringify(c.playerId)},${c.slot})`)) ecarts.depanneurs.push(ici);
            if (regles && (regles.has(c.slot) || regles.has(feuille.indexOf(c.sortant)))) ecarts.contestes.push(ici);
            if ((fatigues.has(c.slot) ? prevu.get(c.slot) !== c.playerId : entrants.has(c.playerId)) || entrants.has(c.sortant)) ecarts.contraires.push(ici);
          }
          // Muette ou incomplète seulement si aucun échange compatible ne reste.
          if (a.changes.length < Math.min(a.missing, 4)) {
            const reste = o.echangesPossibles(a.changes, { prevu: [...prevu], fatigues: [...fatigues], regles: [...regles || []] });
            if (reste.length) ecarts.muettes.push(`${ou} ${quand} ${reste[0]}`);
          }
          if (!a.changes.length) { sans++; return; }
          // « Suivre le conseil » (set_lineup, changements dans l'ordre) : feuille légale, autant de qualifiés en plus.
          const avant = o.feuille(), n = o.quota().n;
          const ok = jeu.brut('set_lineup', lot(a.changes)).ok;
          if (!ok || o.erreurs().length || o.quota().n !== n + a.changes.length) ecarts.illegales.push(`${ou} ${quand}`);
          o.remettre(avant);
        };
        controler(alerte, 'avant');
        // Après « Suivre » le conseil de fatigue, tel que la bulle l'applique (six changements au plus, dans l'ordre).
        const suivis = f.changes.slice(0, 6);
        assert.equal(jeu.brut('set_lineup', lot(suivis)).ok, true, ou + ' : conseil suivi');
        const suite = o.alerteQuota();
        if (suite) { apres++; controler(suite, 'après', new Set(suivis.map(c => c.slot))); }
      }
      // Aucun échange compatible (tous les qualifiés hors feuille sont entamés) : l'alerte reste, sans changement.
      o.remettre(depart);
      o.vm(`(()=>{const q=CDJiff.qualifierFor(S,S.club),f=new Set([...S.lineup,...S.reserves]);for(const p of club().players)if(q.yes(p)&&!f.has(p.id))p.condition=60})()`);
      const seule = o.alerteQuota();
      assert.ok(seule && seule.missing > 0, 'alerte de quota toujours signalée');
      assert.deepEqual(seule.changes, [], 'aucun joueur entamé proposé');
    }
    console.log(`${feuilles} feuilles sous quota, ${apres} encore sous quota après « Suivre », ${propositions} échanges proposés, ${sans} alertes sans proposition`);
    console.log('écarts : ' + Object.entries(ecarts).map(([k, v]) => `${k} ${v.length}`).join(', '));
    assert.deepEqual(ecarts, vide());
  } finally { jeu.fermer(); }
});

test('Un spécialiste hors des 23 passe devant un dépanneur du banc ; sans spécialiste frais, un dépanneur', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    const o = outils(jeu), slot = 14; // arrière
    o.club(102);
    const sortant = o.vm(`S.lineup[${slot}]`);
    o.vm(`(()=>{for(const p of club().players)p.condition=100;player(S.lineup[${slot}]).condition=55;
      for(const id of S.reserves)if(__specialiste(id,${slot}))player(id).condition=50})()`);
    const banc = o.json('S.reserves');
    const specialistes = o.frais(slot, sortant, true), depanneurs = o.frais(slot, sortant, false);
    assert.ok(specialistes.length && specialistes.every(id => !banc.includes(id)), 'montage : spécialistes frais hors des 23 seulement');
    assert.ok(depanneurs.some(id => banc.includes(id)), 'montage : un dépanneur frais sur le banc');
    let change = o.fatigue().changes.find(c => c.slot === slot);
    assert.ok(change && specialistes.includes(change.playerId), 'spécialiste hors des 23 attendu : ' + JSON.stringify(change));
    assert.equal(change.fromBench, false);
    for (const id of specialistes) o.vm(`player(${JSON.stringify(id)}).condition=50`);
    change = o.fatigue().changes.find(c => c.slot === slot);
    assert.ok(change && depanneurs.includes(change.playerId), 'faute de spécialiste frais, un dépanneur : ' + JSON.stringify(change));
  } finally { jeu.fermer(); }
});

// Mémoire des maillots reposés (S.reposFatigue) : gardée jusqu'au match, puis absente de la sauvegarde.
test('Maillots reposés : gardés jusqu’au match, effacés une fois joué ou périmés', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
  try {
    const o = outils(jeu), memoire = () => o.json("'reposFatigue' in S");
    const reposer = () => {
      o.vm(`(()=>{for(const p of club().players)p.condition=100;player(S.lineup[14]).condition=55})()`);
      jeu.call('set_lineup', lot(o.fatigue().changes));
      assert.equal(memoire(), true, 'maillot reposé retenu');
      jeu.call('auto_lineup');
      assert.equal(memoire(), true, 'match pas encore joué : mémoire gardée');
    };
    o.club(0);
    let model = M.jusquAuMatch(jeu, jeu.call('snapshot'));
    reposer();
    model = jeu.call('begin_match', { delegated: true, composition: false });
    skipMatchTalk(jeu.call('delegate'), jeu.call);
    assert.equal(memoire(), false, 'match terminé : mémoire vidée');
    model = M.jusquAuMatch(jeu, jeu.call('finish_round'));
    // Champ périmé d'une sauvegarde (saison précédente), puis champ mal formé du match à venir.
    o.vm(`S.reposFatigue={match:(S.season-1)+':'+CDJiff.standing(S,S.club).nextDate,maillots:{}}`);
    jeu.call('auto_lineup');
    assert.equal(memoire(), false, 'champ périmé débarrassé');
    reposer();
    // Match passé par l'avance du calendrier (semaine simulée, sans direct).
    o.vm('finishRound()');
    // Première commande après la semaine simulée ; la conférence d'après-match qu'elle réclame est déléguée.
    if (!jeu.brut('auto_lineup').ok) jeu.call('press_delegate', { context: o.json('S.clubMeetings.current.context') });
    assert.equal(memoire(), false, 'semaine avancée sans direct : mémoire vidée');
    for (const maillots of ['', ',maillots:null']) {
      o.vm(`S.reposFatigue={match:S.season+':'+CDJiff.standing(S,S.club).nextDate${maillots}};S.jiff.counts[S.club]=[8,8*10]`);
      assert.doesNotThrow(() => o.alerteQuota(), 'champ mal formé');
    }
  } finally { jeu.fermer(); }
});
