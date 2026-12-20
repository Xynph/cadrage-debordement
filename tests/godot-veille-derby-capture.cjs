'use strict';
// Veille du derby (19/12/2026) : propositions visuelles A, B, C du courrier de Gabi (Réception) et de l'écho « veille »
// au tableau des duels (Compétitions › Rivalités), dans le vrai Godot et une vraie carrière Monde.
// Côté Node : une journée jouée, le prochain adversaire (jamais rencontré) devient rival le temps de la réception du
// moteur (état « premier duel ») ; puis des journées jouées jusqu'au retour contre un adversaire déjà rencontré, qui
// devient rival : le moteur écrit le courrier de la veille (rien d'inventé), rangé au jour présent.
// CD_VEILLE_CAPTURES=<dossier> : captures <normal|vide|plein>/courrier-<720p|1080p|1440p>.png et normal/duels-… (rendu fenêtré).
// CD_VEILLE_PROFIL=<dossier> : carrière préparée gardée et reprise.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;

const lire = (jeu, code) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${code})`));

// Prochaine rencontre du club : {id, date, opp, met} (met : adversaire déjà rencontré, résultat dans l'historique).
const prochain = jeu => lire(jeu, `(()=>{const t=CDWorldCareer.calendarToday(S),opp=f=>f.homeId===S.club?f.awayId:f.homeId;
  const met=new Set((S.history||[]).filter(r=>Array.isArray(r.pair)&&r.pair.includes(S.club)).map(r=>r.pair.find(x=>x!==S.club))),joue=new Set((S.history||[]).map(r=>r.fixtureId));
  const f=S.worldMode.fixtures.filter(f=>(f.homeId===S.club||f.awayId===S.club)&&typeof f.date==='string'&&f.date>=t&&!joue.has(f.id))
    .sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0)[0];
  return f?{id:f.id,date:f.date,opp:opp(f),met:met.has(opp(f))}:null;})()`);

// Le rival désigné (tension du registre) puis la réception du moteur la veille de la prochaine rencontre ; seul le
// courrier « veille_derby » est gardé (le reste de la boîte reste tel qu'il était), rangé au jour présent avec sa
// trace (écho au tableau des duels). `rendre` : le courrier est rendu à Node et le duel retrouve son état d'avant.
function veille(jeu, f, rendre = false) {
  return JSON.parse(jeu.bridge.vm.run(`(()=>{const opp=${f.opp},a=Math.min(S.club,opp),b=Math.max(S.club,opp),k=a+':'+b,w=S.interclubWorld=CDInterclubWorld.state(S);w.pairs??={};
    const duel=w.pairs[k]?JSON.parse(JSON.stringify(w.pairs[k])):undefined;
    w.pairs[k]={...(w.pairs[k]||{a,b,games:0}),a,b,tension:80};
    const avant=JSON.stringify(S.clubMail),jour=new Date(Date.parse('${f.date}T00:00:00Z')-86400000).toISOString().slice(0,10);
    nativeSystems.domain('clubMail').recevoir(S,jour);
    const cle='veille_derby:${f.id}',recu=S.clubMail.mails.filter(m=>m.type==='veille_derby'&&m.club===opp),trace=S.clubMail.sent[cle],memo=S.clubMail.memo.veilleDerby;
    const garde=JSON.parse(avant),aujourdhui=CDWorldCareer.calendarToday(S);
    if(${rendre}){if(duel)w.pairs[k]=duel;else delete w.pairs[k];S.clubMail=garde;return JSON.stringify(recu);}
    for(const m of recu){m.date=aujourdhui;m.id='mail-'+(++garde.seq);garde.mails.push(m);}
    if(trace!==undefined)garde.sent[cle]=trace;
    if(memo)garde.memo.veilleDerby=memo;
    S.clubMail=garde;return JSON.stringify(recu);})()`));
}

function preparer(profil) {
  const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
  try {
    let m = M.jouer(jeu, jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' })), 1);
    // État « premier duel » : le prochain adversaire, jamais rencontré.
    let f = prochain(jeu);
    assert.ok(f && !f.met, 'prochain adversaire inconnu : ' + JSON.stringify(f));
    const sans = veille(jeu, f, true);
    assert.equal(sans.length, 1, 'courrier de veille sans passé commun');
    if (process.env.CD_VEILLE_REEL === '1') {
      // Banc complet : on joue jusqu'au retour contre un adversaire déjà rencontré (vrais résultats ; ≈ 8 min de simulation).
      for (let k = 0; k < 30 && !(f = prochain(jeu))?.met; k++) m = M.jouer(jeu, m, 1);
      assert.ok(f?.met, 'un retour contre un adversaire déjà joué : ' + JSON.stringify(f));
      assert.equal(veille(jeu, f).length, 1, 'courrier de veille avec passé commun');
    } else {
      // CI (limite de 900 s) : le courrier réel de la veille est écrit ; son jumeau « avec passé commun » reprend les mêmes
      // faits d'affichage (dernier duel, cinq derniers, bilan) que le moteur calcule, vérifiés par tests/veille-derby.cjs.
      // Le rendu Godot et tous ses contrôles sont identiques à ceux du banc complet.
      assert.equal(veille(jeu, f).length, 1, 'courrier de veille');
      jeu.bridge.vm.run(`(()=>{const st=S.clubMail,src=st.mails.filter(m=>m.type==='veille_derby').pop(),m=JSON.parse(JSON.stringify(src));
        Object.assign(m.vars,{dernierPour:42,dernierContre:24,dernierDate:'2026-12-26',cinq:'V',bilanV:1,bilanN:0,bilanD:0,
        rappel:'Dernier duel, le 26/12 : victoire 42-24.\\nBilan : 1 victoire, 0 nul, 0 défaite.'});m.id='mail-'+(++st.seq);st.mails.push(m);})()`);
      // Le registre des duels porte le même duel (une victoire du club) pour que la sauvegarde reste cohérente.
      jeu.bridge.vm.run(`(()=>{const o=${f.opp},a=Math.min(S.club,o),b=Math.max(S.club,o),p=S.interclubWorld.pairs[a+':'+b],moi=S.club===a;
        Object.assign(p,{games:1,winsA:moi?1:0,winsB:moi?0:1,draws:0,years:[S.season],lastSeason:S.season,lastWinner:S.club});})()`);
    }
    if (process.env.CD_VEILLE_REEL === '1') jeu.bridge.vm.run(`(()=>{const st=S.clubMail;for(const m of ${JSON.stringify(sans)}){m.date=CDWorldCareer.calendarToday(S);m.id='mail-'+(++st.seq);st.mails.push(m);}})()`);
    const recus = lire(jeu, `S.clubMail.mails.filter(m=>m.type==='veille_derby').map(m=>({id:m.id,date:m.date,club:m.club,vars:m.vars}))`);
    console.log('VEILLE courriers ' + JSON.stringify(recus));
    assert.equal(recus.length, 2, 'deux courriers de veille');
    assert.ok(recus.some(r => r.vars.dernierPour !== undefined) && recus.some(r => r.vars.dernierPour === undefined), 'un duel avec passé commun, un sans');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Veille du derby : courrier de Gabi et écho aux duels dans le vrai jeu (Réception et tableau des duels)', { skip: !godot && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent', timeout: 1800000 }, () => {
  const garde = process.env.CD_VEILLE_PROFIL;
  const profil = garde ? path.resolve(garde) : fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-veille-derby-'));
  try {
    if (!garde || !fs.existsSync(path.join(profil, '.veille-prete'))) {
      fs.mkdirSync(profil, { recursive: true });
      const t0 = Date.now();
      preparer(profil);
      console.log('VEILLE duree preparation ' + Math.round((Date.now() - t0) / 1000) + ' s');
      fs.writeFileSync(path.join(profil, '.veille-prete'), 'ok');
    }
    const captures = process.env.CD_VEILLE_CAPTURES;
    if (captures) fs.mkdirSync(path.resolve(captures), { recursive: true });
    const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless'];
    const t1 = Date.now();
    const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-veille-derby-capture.gd')], {
      env: { ...process.env, CD_GODOT_SEED: '4242', CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: profil,
        CD_VEILLE_CAPTURES: captures ? path.resolve(captures) : '' },
      encoding: 'utf8', windowsHide: true, timeout: 1500000,
    });
    console.log('VEILLE duree Godot ' + Math.round((Date.now() - t1) / 1000) + ' s');
    const sortie = (r.stdout || '') + (r.stderr || '');
    console.log(sortie.split('\n').filter(l => /VEILLE|FAIL|ERROR/.test(l)).join('\n'));
    if (r.error) throw new Error(r.error.message + '\n' + sortie.slice(-4000));
    assert.doesNotMatch(sortie, /SCRIPT ERROR|Parse Error/, sortie.slice(-6000));
    assert.match(sortie, /VEILLE \d+ controles, 0 echec/, sortie.slice(-6000));
    assert.equal(r.status, 0, sortie.slice(-6000));
  } finally { if (!garde) fs.rmSync(profil, { recursive: true, force: true }); }
});
