'use strict';
// Écrans de transfert « un écran par offre » (décision de Léo du 29/11/2026) : liste des affaires, dossier → « Faire une offre » →
// A1 (cinq paliers cliquables), clic sur un palier → A2 (réponse du club) ou A3, fil des échanges, Revoir l'offre, abandon, retours ;
// A3 (grille de salaires, propositions n/3, réaction de l'agent, rupture), A4 (récapitulatif, signature, accord conclu) ;
// V1 (trois offres de vente reçues préparées par le vrai moteur : accepter, demander plus, refuser) et courrier portant l'id de l'affaire.
// Godot réel + worker réel, carrière Monde jetable, vitesse maximale. Captures : CD_TRANSFERTS_CAPTURES=<dossier>
// (rendu fenêtré ; CD_TRANSFERTS_RESOLUTIONS=1280,1920 pour plusieurs tailles, une exécution chacune).
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const racine = path.resolve(__dirname, '..');
const captures = process.env.CD_TRANSFERTS_CAPTURES || '';
const tailles = captures ? (process.env.CD_TRANSFERTS_RESOLUTIONS || '1920').split(',') : [''];
const HAUTEURS = { 1280: 720, 1920: 1080, 2560: 1440 };

for (const taille of tailles) {
  test('Écrans de transfert : liste, offre au club, réponse du club, fil, retours' + (taille ? ' · ' + taille : ''), { skip: !godot && 'SDK Godot requis' }, () => {
    const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-transferts-ecrans-'));
    try {
      // Carrière Monde (club 102, veille de match) préparée par le vrai moteur : trois offres reçues pour nos joueurs et le courrier de l'une d'elles.
      let attendu;
      let jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
      try {
        let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
        // Au club 102, les joueurs visés ici refusent de venir (vedettes-petits-clubs.cjs). Godot relance son propre moteur : la
        // règle ne s'y neutralise pas, notre effectif est donc relevé de 10 points (6 avant l'écart de refus de 5 points, #1947) pour que ces mêmes joueurs acceptent, puis le
        // moteur est rouvert (le marché entre clubs est gardé en mémoire).
        jeu.bridge.vm.run('for(const p of club().players){p.rating=Math.min(95,p.rating+10);if(p.dev.potential<p.rating)p.dev.potential=p.rating;}');
        // Piste A (21/12/2026) : la prime d'un libre noté 75 ou plus vaut au moins 15 % de sa valeur (50 000 à 70 000 € ici, contre
        // 5 000 à 10 000 € avant) ; l'enveloppe de départ (70 000 €) n'en payait plus qu'un. Le scénario signe un libre puis rompt
        // avec l'agent d'un deuxième : enveloppe portée à 250 000 € (le joueur d'un autre club reste choisi entre 50 000 et 70 000 €).
        jeu.bridge.vm.run('budgetTransfertsEtat(true).enveloppe=250000;');
        jeu.call('save');
        jeu.fermer();
        jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
        m = jeu.regler(jeu.call('snapshot'));
        assert.ok(m.clubLife.interclubMarket.candidates.some(c => c.id === 'lnr:11251' && c.available), 'le joueur à acheter accepte de venir');
        const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
        // accord du directeur, 04/12
        const plafond = p => lire(`calIndemnite(player('${p.id}'), 1e9)`);
        const libres = m.squad.filter(p => !p.sale.blocked);
        const a = libres.find(p => plafond(p) >= 173000);
        const b = libres.find(p => p !== a && plafond(p) > 100000);
        const c = libres.find(p => p !== a && p !== b);
        assert.ok(a && b && c, 'trois joueurs vendables, dont un relançable à +15 %');
        const riche = lire('S.clubs.filter(c=>c.id!==S.club&&professionalPlaces(c)>0&&c.cash>=3e6).slice(0,3).map(c=>c.id)');
        jeu.bridge.vm.run(`S.economy.offers.push({id:'godot-hors-plafond',playerId:'${a.id}',buyer:${riche[0]},fee:${plafond(a) + 1},expires:S.economy.week+1})`);
        jeu.call('save');
        const refuse = jeu.brut('sale_answer', { offerId: 'godot-hors-plafond', action: 'accept', confirmed: true });
        assert.equal(refuse.ok, false, 'une offre hors plafond doit être refusée');
        assert.match(refuse.error, /plafond.*indemnit/iu);
        jeu.bridge.vm.run("S.economy.offers=S.economy.offers.filter(o=>o.id!=='godot-hors-plafond')");
        jeu.bridge.vm.run(`S.economy.offers.push({id:'godot-offre',playerId:'${a.id}',buyer:${riche[0]},fee:150000,expires:S.economy.week+1});
          S.economy.offers.push({id:'godot-fauche',playerId:'${b.id}',buyer:${riche[2]},fee:${Math.min(900000, plafond(b))},expires:S.economy.week+1});
          S.economy.offers.push({id:'godot-spontanee',playerId:'${c.id}',buyer:${riche[1]},fee:${Math.min(320000, plafond(c))},expires:S.economy.week,spontaneous:true});
          S.clubs[${riche[2]}].cash=100000;
          if(!S.clubMail)nativeSystems.domain('clubMail').recevoir(S,CDWorldCareer.calendarToday(S));
          const k=venteCourriers(S).find(x=>x.key==='godot-offre'),st=S.clubMail;
          st.mails.push({id:'mail-'+(++st.seq),type:'offre_transfert',date:CDWorldCareer.calendarToday(S),f:0,vars:k.vars,player:k.player,club:k.club,affaire:k.affaire,status:'info',choice:null});`);
        // Rupture : l'agent du second joueur acheté (même choix que le test Godot : le plus cher de 30 à 70 k€, hors premier) est hostile (relation au plus bas).
        const libre = c => c.available && c.clause == null && !(c.releaseReason);
        const candidats = m.clubLife.interclubMarket.candidates.filter(libre);
        const premier = candidats.filter(c => c.fee >= 50000 && c.fee <= 70000).sort((x, y) => y.fee - x.fee)[0];
        const second = candidats.filter(c => c !== premier && c.id !== premier?.id && c.fee >= 30000 && c.fee <= 70000).sort((x, y) => y.fee - x.fee)[0];
        if (second) jeu.bridge.vm.run(`(()=>{const a=agentJoueurId('${second.id}');if(!S.tonAgent||S.tonAgent.version!==2)S.tonAgent={version:2,tons:{},relations:{}};if(a)S.tonAgent.relations[a]=-10;})()`);
        jeu.call('save');
        m = jeu.call('snapshot');
        assert.ok(m.market.filter(p => p.available && p.salary >= 2000).length >= 3, 'trois joueurs libres approchables');
        attendu = { offres: m.sales.offers.map(o => ({ id: o.id, fee: o.fee, buyer: o.buyer, playerId: o.playerId })) };
        assert.equal(attendu.offres.length, 3);
        assert.deepEqual(m.sales.offers.find(o => o.id === 'godot-offre').counter.availablePercents, [5, 10, 15]);
        assert.match(m.sales.offers.find(o => o.id === 'godot-fauche').accept.reason, /n’a plus les moyens ou plus de place/);
        assert.equal(m.sales.offers.find(o => o.id === 'godot-spontanee').accept.available, true);
        assert.ok(m.clubLife.clubMail.mails.some(x => x.type === 'offre_transfert' && x.affaireId === 'v:godot-offre'), 'le courrier porte l’id de l’affaire');
      } finally { jeu.fermer(); }
      const affichage = captures ? ['--display-driver', process.platform === 'win32' ? 'windows' : 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', `${taille}x${HAUTEURS[taille] || 1080}`] : ['--headless'];
      const r = spawnSync(godot, [...affichage, '--audio-driver', 'Dummy', '--path', 'native/godot', '--script', path.resolve(__dirname, 'godot-transferts-ecrans.gd')], {
        cwd: racine, encoding: 'utf8', timeout: 420000,
        env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_GUIDE_MODULE_TEST: '1', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: profil, CD_TRANSFERTS_CAPTURES: captures ? path.resolve(captures) : '', CD_TRANSFERTS_RESOLUTION: taille, CD_TRANSFERTS_ATTENDU: JSON.stringify(attendu) },
      });
      const journal = (r.stdout || '') + (r.stderr || '');
      if (r.error) throw new Error(r.error.message + '\n' + journal.slice(-4000));
      assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/, journal.slice(-4000));
      const ligne = journal.split('\n').find(l => l.startsWith('TRANSFERTS_ECRANS '));
      assert.ok(ligne, 'rapport Godot\n' + journal.slice(-4000));
      const rapport = JSON.parse(ligne.slice('TRANSFERTS_ECRANS '.length));
      if (process.env.CD_TRANSFERTS_VERBOSE) console.log(journal.split('\n').filter(l => /^(FAIL|ETAPE)/.test(l)).join('\n'));
      console.log('Écrans de transfert (Godot) : ' + rapport.checks + ' contrôles');
      assert.deepEqual(rapport.failures, [], journal.slice(-3000));
      assert.ok(rapport.checks >= (process.env.CD_TRANSFERTS_SOUS_ENSEMBLE ? 40 : 120), 'contrôles : ' + rapport.checks);
      assert.equal(r.status, 0, journal.slice(-3000));
    } finally { fs.rmSync(profil, { recursive: true, force: true }); }
  });
}
