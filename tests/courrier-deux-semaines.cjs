'use strict';
// Deux semaines de courrier (demande de Léo, 02/01/2027, marque `courrierDeuxSemaines`) : au passage de chaque jour, toute lettre plus
// vieille quitte la boîte et la sauvegarde, sauf réponse attendue et étoile ; le reste de la carrière est identique au bit près.
const test = require('node:test'), assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('./helpers/carriere-monde.cjs'), H = require('./helpers/courrier-deux-semaines.cjs');
const moins = (d, n) => new Date(Date.parse(d) - n * 864e5).toISOString().slice(0, 10);
const boite = run => JSON.parse(run('JSON.stringify(S.clubMail)'));
const jourSuivant = (jeu, m) => {
  m = jeu.regler(m);
  return m.meta.calendarCadence?.matchReady && m.next ? M.jouerLeMatch(jeu, m) : jeu.call('advance_day', { fromDate: m.meta.calendarToday });
};

test('Même carrière avec et sans la règle : mêmes lettres, même suite ; rien de plus de quatorze jours', { timeout: 900000 }, () => {
  let etoile = null, rangees = 0;
  const avec = H.jouer({ graine: 7, regle: true, jours: 34, chaque: (jeu, model, n) => {
    const run = s => jeu.bridge.vm.run(s), st = boite(run), limite = moins(model.meta.calendarToday, 14);
    if (n === 6) { etoile = st.mails.find(m => m.status === 'info' && !m.arrivee)?.id ?? st.mails[0].id; jeu.call('club_mail_etoile', { id: etoile, etoile: true }); }
    for (const m of st.mails) assert.ok(m.date >= limite || m.status === 'nouveau' || m.etoile === true || m.recu >= limite || m.type === 'arrivee_predecesseur' || ['offre_transfert', 'precontrat_approche', 'joker_medical'].includes(m.type), model.meta.calendarToday + ' : ' + m.type + ' du ' + m.date);
    assert.doesNotThrow(() => run('validateCareer(S)'), 'carrière enregistrable le ' + model.meta.calendarToday);
    rangees = st.anciens.lettres.length + st.anciens.joueurs.length;
  } });
  // Même geste des deux côtés (toute commande fait attribuer leur portrait aux joueurs arrivés ce jour-là).
  const sans = H.jouer({ graine: 7, regle: false, jours: 34, chaque: (jeu, model, n) => { if (n === 6) jeu.call('club_mail_etoile', { id: etoile, etoile: true }); } });
  try {
    assert.ok(rangees > 3, 'des lettres sont parties');
    const a = boite(avec.run), b = boite(sans.run);
    assert.ok(a.mails.length < b.mails.length);
    assert.equal(b.anciens, undefined, 'sans la règle, la boîte d’avant');
    assert.ok(!JSON.stringify(a.anciens).includes('sujet'), 'aucun texte gardé');
    const gardee = a.mails.find(m => m.id === etoile);
    assert.ok(gardee && gardee.date < moins(avec.model.meta.calendarToday, 14), 'la lettre étoilée reste');
    assert.equal(avec.model.clubLife.clubMail.mails.find(m => m.id === etoile)?.etoile, true);
    assert.equal(avec.model.clubLife.clubMail.conservation, 14);
    assert.equal(sans.model.clubLife.clubMail.conservation, undefined);
    H.comparer(avec, sans, 'graine 7');
    // Étoile retirée : la lettre part le lendemain. Lettre disparue : refus clair, rien ne casse.
    avec.jeu.call('club_mail_etoile', { id: etoile, etoile: false });
    avec.model = jourSuivant(avec.jeu, avec.jeu.call('snapshot'));
    assert.ok(!boite(avec.run).mails.some(m => m.id === etoile));
    assert.match(avec.jeu.brut('club_mail_etoile', { id: etoile, etoile: true }).error, /n’existe plus/);
  } finally { avec.jeu.fermer(); sans.jeu.fermer(); }
});

test('Carrière en cours : journal d’avant rejoué à l’identique, vieille boîte pleine rangée en une fois, étoiles et réponses gardées', { timeout: 900000 }, () => {
  const dossiers = [], dossier = () => { const d = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-deux-semaines-')); dossiers.push(d); return d; };
  const copier = (de, vers) => fs.cpSync(de, vers, { recursive: true, filter: f => !f.endsWith('.lock') });
  const options = { testVm: true, deferredCommits: true, journal: true, savePolicy: 'mois', partieJoueur: true, arriveeClub: true };
  const etat = j => H.empreinte(j.bridge.vm.run('JSON.stringify(S)')) + ':' + j.bridge.vm.seed();
  try {
    const a = dossier(), b = dossier(), c = dossier();
    let jeu = M.ouvrir({ ...options, dataDir: a, courrierDeuxSemaines: false }), attendu;
    try {
      let m = M.creer(jeu, 29);
      for (let i = 0; i < 4; i++) m = jourSuivant(jeu, m);
      attendu = etat(jeu); copier(a, b);
    } finally { jeu.fermer(); }
    // Rouverte par le jeu d'aujourd'hui : les lignes d'avant se rejouent sans la règle.
    jeu = M.ouvrir({ ...options, dataDir: b });
    try {
      const run = s => jeu.bridge.vm.run(s);
      assert.equal(etat(jeu), attendu, 'journal d’avant rejoué à l’identique');
      // Boîte pleine de vieilles lettres (une carrière de plusieurs mois) : réglées, à répondre, étoilée, offre passée.
      run(`(()=>{const st=S.clubMail,d=${JSON.stringify(moins(jeu.call('snapshot').meta.calendarToday, 40))},p=S.clubs[S.club].players[0].id,l=S.economy.freeAgents[0].id;
        const arr=st.mails.filter(m=>m.arrivee),n=160-(st.mails.length-arr.length),v=[];
        for(let i=0;i<n;i++)v.push({id:'mail-'+(++st.seq),type:'moral_groupe',date:d,f:0,vars:{capitaine:'X'},player:i%2?p:l,status:'info',choice:null});
        v[0].etoile=true;st.mails=[...v,...st.mails];})()`);
      const plein = boite(run); assert.equal(plein.mails.filter(m => !m.arrivee).length, 160);
      let m = jeu.regler(jeu.call('snapshot'));
      assert.equal(m.clubLife.clubMail.conservation, 14, 'l’écran connaît la règle avant le premier jour');
      m = jourSuivant(jeu, m);
      assert.ok(boite(run).mails.length >= 160, 'premier jour : la date seulement, le temps de transmettre les étoiles');
      const deuxieme = plein.mails[1].id; jeu.call('club_mail_etoile', { ids: [deuxieme, 'mail-1999999'], etoile: true });
      const t = process.hrtime.bigint(); run("nativeAncienCourrierDeuxSemaines=false;S.clubMail.anciens.jour='2000-01-01';nativeSystems.domain('clubMail').ranger(S)"); const ms = Number(process.hrtime.bigint() - t) / 1e6;
      const st = boite(run);
      assert.deepEqual(st.mails.filter(x => x.etoile).map(x => x.id), [plein.mails[0].id, deuxieme], 'seules les étoiles restent des vieilles lettres');
      assert.ok(st.mails.length < 40); assert.ok(st.anciens.lettres.length > 120);
      assert.ok(ms < 400, 'rangement en une fois : ' + Math.round(ms) + ' ms');
      console.log('boîte pleine rangée en ' + Math.round(ms) + ' ms : ' + JSON.stringify(plein).length + ' -> ' + JSON.stringify(st).length + ' octets');
      // Gardées : la promesse au président jusqu'à son bilan, l'enveloppe de l'ancien coach tant qu'elle est fermée.
      const vieux = moins(m.meta.calendarToday, 40), lettre = type => boite(run).mails.find(x => x.type === type);
      const ranger = () => run("nativeAncienCourrierDeuxSemaines=false;S.clubMail.anciens.jour='2000-01-01';nativeSystems.domain('clubMail').ranger(S)");
      for (let i = 0; i < 8 && !lettre('arrivee_promesse'); i++) m = jourSuivant(jeu, m);
      const promesse = lettre('arrivee_promesse'), enveloppe = lettre('arrivee_predecesseur');
      jeu.call('club_mail_reply', { id: promesse.id, choice: 'ecoute' });
      run(`for(const x of S.clubMail.mails)if(['arrivee_promesse','arrivee_predecesseur'].includes(x.type))x.date='${vieux}'`); ranger();
      assert.ok(lettre('arrivee_promesse') && lettre('arrivee_predecesseur'), 'promesse en cours et enveloppe fermée');
      jeu.call('club_mail_ouverte', { id: enveloppe.id });
      const avant = run('JSON.stringify(S.arriveeClub.promesse)'); run("S.arriveeClub.promesse.fin='tenue'"); ranger(); run('S.arriveeClub.promesse=JSON.parse(' + JSON.stringify(avant) + ')');
      assert.ok(!lettre('arrivee_promesse') && !lettre('arrivee_predecesseur'), 'bilan rendu, enveloppe ouverte : elles partent');
      // Lettre d'été datée de l'ouverture du calendrier, en avance : deux semaines à partir du jour où elle est là.
      run(`S.clubMail.mails.push({...S.clubMail.mails.find(x=>!x.arrivee),id:'mail-'+(++S.clubMail.seq),date:'2027-12-01',status:'info',choice:null,etoile:undefined})`); ranger();
      const ete = boite(run).mails.at(-1); assert.equal(ete.recu, jeu.call('snapshot').meta.calendarToday);
      run(`S.clubMail.mails.at(-1).recu='${vieux}'`); ranger(); assert.ok(!boite(run).mails.some(x => x.id === ete.id), 'lettre d’été partie');
      // Courriers de sélection : l'étoile garde une copie à part, le courrier d'origine part, rien d'inconnu dans la boîte des sélections.
      run(`S.national.mail=[...Array.from({length:44},(_,i)=>({id:'essai/'+i,kind:'international_result',title:'Résultat '+i,body:'Texte '+i,date:'${vieux}',action:'international'})),...S.national.mail].slice(0,45)`);
      const selections = Array.from({ length: 44 }, (_, i) => 'essai/' + i);
      jeu.call('club_mail_etoile', { ids: selections, etoile: true }); ranger();
      const nation = JSON.parse(run('JSON.stringify(S.national.mail)'));
      assert.ok(!nation.some(x => x.id.startsWith('essai/') || 'etoile' in x), 'aucune étoile n’occupe la boîte des sélections');
      let vue = jeu.call('snapshot').international.mail; assert.equal(vue.filter(x => x.id.startsWith('essai/') && x.etoile === true).length, 44);
      // Plus de cent étoiles : le surplus d'un envoi groupé est nommé ; une lettre seule est refusée avec la raison.
      run(`(()=>{const st=S.clubMail;for(let i=0;i<60;i++)st.mails.push({id:'mail-'+(++st.seq),type:'moral_groupe',date:st.mails.at(-1).date,f:0,vars:{capitaine:'X'},player:null,status:'info',choice:null});})()`);
      const lot = boite(run).mails.slice(-60).map(x => x.id), rep = jeu.call('club_mail_etoile', { ids: lot, etoile: true });
      const places = 100 - 44 - 2; assert.deepEqual(rep.meta.etoilesRefusees, lot.slice(places));
      assert.match(jeu.brut('club_mail_etoile', { id: lot.at(-1), etoile: true }).error, /déjà 100 lettres/);
      jeu.call('club_mail_etoile', { ids: [...lot, ...selections.slice(1)], etoile: false });
      vue = jeu.call('snapshot'); assert.deepEqual(vue.international.mail.filter(x => x.etoile).map(x => x.id), ['essai/0']); assert.equal(vue.meta.etoilesRefusees, undefined);
      m = jourSuivant(jeu, jeu.call('snapshot'));
      assert.equal(jeu.call('save').meta.saveError ?? false, false);
      // Nouvelles lignes après la sauvegarde, puis coupure : reprise identique, étoiles comprises.
      jeu.call('club_mail_etoile', { id: deuxieme, etoile: false });
      for (let i = 0; i < 2; i++) m = jourSuivant(jeu, m);
      for (const [commande, charge] of [['club_mail_reply', { id: plein.mails[2].id, choice: 'x' }], ['club_mail_etoile', { id: plein.mails[2].id, etoile: true }]])
        assert.match(jeu.brut(commande, charge).error, /n’existe plus/, commande + ' sur une lettre partie');
      const fin = etat(jeu); copier(b, c);
      const reprise = M.ouvrir({ ...options, dataDir: c });
      try { assert.equal(etat(reprise), fin, 'rechargée à l’identique'); assert.deepEqual(boite(s => reprise.bridge.vm.run(s)).mails.filter(x => x.etoile).map(x => x.id), [plein.mails[0].id]); } finally { reprise.fermer(); }
    } finally { jeu.fermer(); }
  } finally { for (const d of dossiers) fs.rmSync(d, { recursive: true, force: true }); }
});

test('Sélectionneur sans club : deux semaines de courrier de sélection, l’étoile garde le sien', { timeout: 600000 }, () => {
  const jeu = M.ouvrir({ testVm: true, partieJoueur: true }), run = s => jeu.bridge.vm.run(s);
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, nationalRole: 'nation', nation: 'ENG' })), etoile = null, vus = 0;
    m = jeu.call('national_set_feuille_mode', { mode: 'vides' });
    for (let n = 0; n < 26; n++) {
      const courrier = JSON.parse(run('JSON.stringify(S.national.mail)')); vus = Math.max(vus, courrier.length);
      if (!etoile && courrier.length) { etoile = courrier[0]; jeu.call('club_mail_etoile', { id: etoile.id, etoile: true }); }
      const fromDate = m.meta.calendarToday, match = m.international.currentManagedFixture;
      m = match && match.date === fromDate ? jeu.call('national_play_match', { fromDate, fixtureId: match.id }) : jeu.regler(jeu.call('advance_day', { fromDate }));
      assert.doesNotThrow(() => run('validateCareer(S)'));
    }
    const jour = m.meta.calendarToday, attente = new Set(JSON.parse(run('JSON.stringify(S.national.offersAnnounced??[])')).filter(o => !o.accepted).map(o => 'national-offer/' + (o.key ?? o)));
    assert.ok(etoile && vus, 'des courriers de sélection');
    assert.ok(jour > moins(etoile.date, -15), 'plus de deux semaines jouées : ' + etoile.date + ' -> ' + jour);
    for (const x of JSON.parse(run('JSON.stringify(S.national.mail)'))) assert.ok(x.date >= moins(jour, 14) || attente.has(x.id), x.id + ' du ' + x.date);
    assert.equal(boite(run).selections[0].id, etoile.id);
  } finally { jeu.fermer(); }
});
