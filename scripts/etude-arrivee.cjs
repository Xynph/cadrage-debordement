'use strict';
// Étude jetable (arrivée dans un club) : cinq moments joués par le moteur, puis relevé de la Réception et maquettes dans le vrai Godot.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const { preparerFin } = require('../tests/helpers/fin-de-saison-monde.cjs');
const sortie = path.resolve(process.env.CD_ARRIVEE_OUTPUT || 'temp/arrivee');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-arrivee-')), dossier = path.join(profil, 'moments');
fs.mkdirSync(dossier); fs.mkdirSync(path.join(profil, 'jeu'));
const veut = (process.env.CD_ARRIVEE_CAS || 'renvoi').split(',');
// Données des maquettes : lues dans la carrière, rien d'inventé.
const LIGNES = [['Piliers', /^Pilier/, 2], ['Talonneur', /^Talonneur/, 1], ['Deuxième ligne', /^Deuxième/, 2], ['Troisième ligne', /^(Troisième|Numéro)/, 3], ['Mêlée', /^Demi de m/, 1], ['Ouverture', /ouverture$/, 1], ['Centres', /^Centre/, 2], ['Trois du fond', /^(Ailier|Arrière)/, 3]];
function groupe(m, vm, nom) {
  const types = ['effectif', 'vestiaire', 'contrats', 'sante', 'centre', 'saison', 'accueil', 'predecesseur'].map(t => 'arrivee_' + t);
  const ex = JSON.parse(fs.readFileSync(path.join(__dirname, 'arrivee-exemples.json'), 'utf8')).filter(x => types.includes(x.type));
  const libres = JSON.parse(vm('JSON.stringify(S.economy.freeAgents.map(p=>({id:p.id,name:p.name,pos:p.pos,age:p.age})))'));
  const gens = [...m.squad, ...m.clubLife.academyPathways.players, ...libres], cites = new Set();
  const QUI = { arrivee_contrats: ['Jérémy Lagarde, directeur sportif', 'Les dossiers sur ma table', 'Recrutement'], arrivee_sante: ['Valentin Perret, médecin', 'L’état du groupe', 'infirmerie'], arrivee_centre: ['Axel Castagné, centre de formation', 'Trois gamins à voir', 'Formation'], arrivee_saison: ['Malo Morvan, analyste', 'La route qui nous attend', 'Classements'], arrivee_accueil: ['Service de presse', 'Ce que la ville attend de toi', 'Compétitions'], arrivee_predecesseur: ['Trouvée dans ton tiroir', 'Une lettre pour toi', 'Calendrier'] };
  const nommer = o => { if (Array.isArray(o)) return o.forEach(nommer); if (!o || typeof o !== 'object') return; if (typeof o.joueur === 'string') { const p = gens.find(p => p.id === o.joueur); cites.add(o.joueur); if (p) { o.nom ??= p.name; o.poste ??= p.pos; o.age ??= p.age; } else console.log('ARRIVEE inconnu', o.joueur); } Object.values(o).forEach(nommer); };
  for (const x of ex) { if (x.arrivee.anciens) x.arrivee.anciens = x.arrivee.anciens.map(j => ({ joueur: j })); if (x.arrivee.capitaine) cites.add(x.arrivee.capitaine); nommer(x.arrivee); if (QUI[x.type]) [x.expediteur, x.sujet, x.ecran] = QUI[x.type]; x.date = m.meta.calendarToday; x.categorie ??= 'staff'; }
  fs.writeFileSync(path.join(dossier, nom + '.mails'), JSON.stringify(ex));
  const clubs = new Set([m.club.id, 98, 90, 97, 94, 88]), garde = (o, ks) => Object.fromEntries(ks.filter(k => o[k] !== undefined).map(k => [k, o[k]]));
  fs.writeFileSync(path.join(sortie, 'modele-' + nom + '.json'), JSON.stringify({ mails: ex, model: { club: m.club, meta: garde(m.meta, ['calendarToday', 'season', 'identiteManager', 'niveauDivision']), squad: m.squad, leagues: (m.leagues || []).map(l => ({ id: l.id, rows: (l.rows || []).filter(r => clubs.has(r.id)) })).filter(l => l.rows.length), clubLife: { academyPathways: { players: m.clubLife.academyPathways.players.filter(p => cites.has(p.id)) } } } }));
}
function donnees(jeu, vm, nom) {
  const m = jeu.call('snapshot'), l = m.clubLife, ids = m.league.map(r => r.id), moi = m.club.id;
  const clubs = JSON.parse(vm(`JSON.stringify(${JSON.stringify(ids)}.map(i=>({id:i,j:S.clubs[i].players.map(p=>[p.pos,p.rating])})))`));
  const force = (c, re, n) => { const r = c.j.filter(x => re.test(x[0])).map(x => x[1]).sort((a, b) => b - a).slice(0, n); return r.reduce((a, b) => a + b, 0) / n; };
  const lignes = LIGNES.map(([nom, re, n]) => { const notre = force(clubs.find(c => c.id === moi), re, n); return { nom, rang: 1 + clubs.filter(c => force(c, re, n) > notre).length, clubs: clubs.length }; });
  const LE = { 'Piliers': 'les piliers', 'Talonneur': 'le talonneur', 'Deuxième ligne': 'la deuxième ligne', 'Troisième ligne': 'la troisième ligne', 'Mêlée': 'le demi de mêlée', 'Ouverture': 'l’ouverture', 'Centres': 'les centres', 'Trois du fond': 'les ailiers et l’arrière' };
  const niv = p => p.niveauCalcule?.niveau ?? p.rating, pris = new Set(), xv = [];
  for (const n of [9, 10, 2, 1, 3, 15, 8, 4, 5, 6, 7, 12, 13, 11, 14]) { const p = m.squad.filter(p => !pris.has(p.id) && !(p.injury > 0)).sort((a, b) => b.positionRatings[n] - a.positionRatings[n] || niv(b) - niv(a))[0]; pris.add(p.id); xv.push({ numero: n, joueur: p.id }); }
  const parNiveau = [...m.squad].sort((a, b) => niv(b) - niv(a)), cadre = parNiveau[0], jeune = parNiveau.find(p => p.age <= 21 && p !== cadre);
  const tri = [...lignes].sort((a, b) => a.rang - b.rang), fort = tri[0], faible = tri.at(-1), staff = m.staff.teams.find(t => String(t.id) === String(moi)).members;
  const montent = parNiveau.filter(p => p.age <= 23).slice(0, 8).map(p => p.id);
  const P = l.clubStrategy, pres = P.board.people.find(x => x.key === 'pres'), pal = m.club.palmares, supp = P.fans, cat = m.meta.catalogue.find(c => c.id === moi);
  const rel = l.relationships.players, chef = m.histoireClub?.saisons?.at(-1)?.capitaine?.id ?? l.relationships.leaderId;
  const info = id => { const p = m.squad.find(x => x.id === id), fin = p.contractEnd <= (m.meta.season ?? 1); return { joueur: id, detail: fin ? 'contrat : juin' : p.age + ' ans', alerte: fin }; };
  const rang = h => rel.filter(r => r.discussion?.hierarchie === h).sort((a, b) => b.personality.leadership - a.personality.leadership).map(r => r.id);
  const cadres = rang('cadre').slice(0, 5).map(info), relais = montent.filter(id => !cadres.some(c => c.joueur === id)).slice(0, 5).map(info), finC = cadres.filter(c => c.alerte).length;
  const guide = staff.find(s => s.roleLabel === 'Intendant') || staff[0], r = m.club.rank, joue = m.league.find(x => x.id === moi).played > 0;
  const base = { date: m.meta.calendarToday };
  const titres = pal.totalTitles;
  const out = [
    { type: 'arrivee_club', expediteur: pres.name, sujet: 'Bienvenue chez nous', ecran: 'Club', categorie: 'direction', arrivee: { accroche: 'Bienvenue, coach', stade: { nom: m.club.stadium, places: supp.capacity }, fonde: pal.founded, president: { id: pres.id, nom: pres.name },
      mot: joue ? `On est ${r}e et le banc était vide : tu tombes bien. Je n’ai pas de gros moyens à te promettre. De la patience, si.` : 'La maison est petite mais elle tient debout depuis longtemps. Je te demande une équipe qui nous ressemble, pas un miracle.',
      rang: joue ? r : null, clubs: clubs.length, objectif: { rang: P.board.objectives.find(o => o.type === 'rank').target }, cap: { court: l.capPresident.court, annee: l.capPresident.annee },
      palmares: { texte: titres ? titres + ' titre' + (titres > 1 ? 's' : '') : 'À écrire', detail: titres ? 'Le dernier en ' + Math.max(...pal.titles.map(t => t.lastYear)) : 'Aucun titre pour l’instant' }, supporters: { abonnes: supp.subscribers, detail: supp.expectedAttendance.toLocaleString('fr-FR') + ' au stade d’habitude' },
      transferts: m.finance.transferBudget.reste, proprietaire: m.finance.health.proprietaire.libelle, sante: { etiquette: m.finance.health.etiquette, libelle: m.finance.health.libelle, caisse: m.finance.cash } } },
    { type: 'arrivee_effectif', expediteur: 'Gabi, ton adjoint', sujet: 'Ce que vaut le groupe', ecran: 'Effectif', categorie: 'staff', arrivee: { mot: `Notre force : ${LE[fort.nom]}. Le chantier : ${LE[faible.nom]}. Un nom à retenir : ${cadre.name.split(' ')[0]} ${cadre.name.split(' ').slice(1).join(' ').replace(/\S+/g, x => x[0] + x.slice(1).toLowerCase())}.`, lignes, xv,
      noms: [{ titre: 'Le patron', joueur: cadre.id, nom: cadre.name, poste: cadre.pos, age: cadre.age, detail: 'Contrat : juin ' + (2026 + cadre.contractEnd) }, { titre: 'Le jeune à suivre', joueur: jeune.id, nom: jeune.name, poste: jeune.pos, age: jeune.age, detail: 'Contrat : juin ' + (2026 + jeune.contractEnd) },
        { titre: 'À renforcer', joueur: null, nom: faible.nom, detail: `${faible.rang}e sur ${faible.clubs}. C’est là qu’un renfort change tout.` }] } },
    { type: 'arrivee_vestiaire', expediteur: m.squad.find(p => p.id === chef).name + ', capitaine', sujet: 'Le vestiaire, vu de l’intérieur', ecran: 'Vestiaire', categorie: 'vestiaire', joueur: chef, arrivee: { capitaine: chef, mot: joue ? 'On sort d’un mauvais début. Personne ne lâche, mais les gars veulent savoir où on va. Parle aux anciens d’abord, le reste suivra.' : 'Les gars reprennent et ils parlent déjà de toi. Commence par les anciens : ici, c’est eux qui donnent le ton.',
      cadres, relais, moral: l.relationships.morale, moralCause: l.relationships.moraleCause?.texte || 'Le groupe t’attend', mecontents: rel.filter(r => r.score < 40).length, mecontentsDetail: 'Aucune demande de départ', cadresFin: finC, cadresFinDetail: finC ? 'À voir avant l’hiver' : 'Rien ne presse' } },
    { type: 'arrivee_visite', expediteur: guide.name + ', intendant', sujet: 'Le tour de la maison', ecran: 'Club', categorie: 'moments', arrivee: { stade: { nom: m.club.stadium, places: supp.capacity }, ville: l.enfantsPays?.bassins?.find(b => b.id === l.enfantsPays.bassin)?.nom || l.enfantsPays?.bassins?.find(b => b.id === l.enfantsPays.bassin)?.name || 'Notre ville', installations: P.finance.facility.level,
      guide: { id: guide.id, name: guide.name, age: guide.age, appearanceId: guide.appearanceId }, mot: 'Ta clé ouvre tout, sauf la machine à café : celle-là a son caractère. Passe me voir pour ta tenue, je l’ai préparée à ta taille.', blesses: m.squad.filter(p => p.injury > 0).length, jeunes: l.academyFollowUp.total } },
    { type: 'arrivee_promesse', expediteur: pres.name, sujet: 'Ta première parole', ecran: 'Club', categorie: 'direction', status: 'nouveau', arrivee: { president: { id: pres.id, nom: pres.name }, mot: 'Les supporters vont me demander ce qui change avec toi. Donne-moi une chose, une seule, que je puisse leur répéter. On en reparle dans trente jours.', options: [{ id: 'ecoute', titre: 'Voir les cadres', mesure: 'Un tête-à-tête avec chacun', joueurs: cadres.slice(0, 3).map(c => c.joueur), tenue: 'moral +2', rompue: '−2' }, { id: 'jeunes', titre: 'Lancer un jeune', mesure: 'Un joueur du centre sur le terrain', joueurs: [...l.academyPathways.players].sort((a, b) => b.rating - a.rating).slice(0, 3).map(p => p.id), tenue: 'supporters +2', rompue: '−2' }, { id: 'garder', titre: 'Garder nos meilleurs', mesure: 'Aucun des trois ne part', joueurs: parNiveau.slice(0, 3).map(p => p.id), tenue: 'confiance +2', rompue: '−2' }] },
      reponses: [{ id: 'ecoute', libelle: 'Je verrai chaque cadre', effets: 'Tenue : moral +2 · sinon −2', genre: 'accepter', disponible: true, raison: '', ouvrir: false }, { id: 'jeunes', libelle: 'Un jeune du centre jouera', effets: 'Tenue : supporters +2 · sinon −2', genre: 'accepter', disponible: true, raison: '', ouvrir: false }, { id: 'garder', libelle: 'Je garde nos meilleurs', effets: 'Tenue : confiance +2 · sinon −2', genre: 'accepter', disponible: true, raison: '', ouvrir: false }] },
  ].map(x => ({ ...base, ...x }));
  groupe(m, vm, nom);
  fs.writeFileSync(path.join(sortie, 'mails-' + nom + '.json'), JSON.stringify(out, null, 1));
}
const essai = (nom, f) => { if (!veut.includes(nom)) return; const t = Date.now(); try { f(nom); console.log('ARRIVEE cas', nom, Math.round((Date.now() - t) / 1000) + ' s'); } catch (e) { console.log('ARRIVEE-ECHEC', nom, e.stack); } };
const avec = f => { const jeu = M.ouvrir({ testVm: true, renvoiManager: true, jugementSaison: true, presseArrivee: true }); try { f(jeu, c => jeu.bridge.vm.run(c)); } finally { jeu.fermer(); } };
const garder = (jeu, nom) => fs.writeFileSync(path.join(dossier, nom + '.json'), jeu.call('export').meta.exportText);
const jours = (jeu, n) => { for (let j = 0; j < n; j++) { jeu.regler(jeu.call('snapshot')); const d = jeu.call('snapshot').meta.calendarToday; const r = jeu.brut('advance_day', { fromDate: d }); if (!r.ok) { console.log('ARRIVEE arrêt', d, r.error); break; } } };
essai('ete', n => avec((jeu, vm) => { jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }); garder(jeu, n + '-j0'); donnees(jeu, vm, n + '-j0'); }));
essai('veille', n => avec(jeu => { jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille' }); garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7'); }));
essai('poste-ete', n => avec((jeu, vm) => {
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 18, start: 'veille', detailedLeagues: [] }));
  preparerFin(jeu, { derniereSemaine: true, dernierClub: 18 });
  vm('delete S.national'); jeu.regler(jeu.call('import', { text: jeu.call('export').meta.exportText }));
  vm('S.trust=50;0');
  let m; for (let j = 0; j < 9 && vm('S.phase') !== 'ended'; j++) m = jeu.regler(jeu.call('advance_day', { fromDate: vm('CDWorldCareer.calendarToday(S)') }));
  const cible = m.clubLife.managerCareer.opportunities.find(o => o.accepted);
  m = jeu.call('manager_career_apply', { context: m.clubLife.managerCareer.context, clubId: cible.clubId });
  jeu.call('manager_career_accept', { context: m.clubLife.managerCareer.context, offerId: 'job-1-' + cible.clubId, confirmed: true });
  for (let i = 0; i < 80 && vm('S.season') === 1; i++) { const s = jeu.call('snapshot'); const r = s.meta.canAdvanceSeason ? jeu.brut('next_season', { confirmed: true }) : jeu.brut('advance_day', { fromDate: s.meta.calendarToday }); if (!r.ok) { console.log('ARRIVEE bascule', r.error); break; } }
  garder(jeu, n + '-j0'); jours(jeu, 7); garder(jeu, n + '-j7');
}));
essai('renvoi', n => avec((jeu, vm) => {
  const D = "nativeSystems.domain('renvoiManager')";
  const reunir = trust => vm(`(()=>{const j=S.worldMode.day,p=nativeRenvoiReglages.delais.protection;S.worldMode.day=0;nativeRenvoiReglages.delais.protection=0;S.trust=${trust};S.renvoi.semaine=null;
    if(S.renvoi.lettre!==null)S.renvoi.lettre=0;S.careerManagement.boardHistory.unshift({season:1,round:S.worldMode.week-1,previous:50,after:${trust},results:20,finances:50,youth:50,score:30});
    ${D}.observe();S.worldMode.day=j;for(const x of S.clubMail.mails)x.date=CDWorldCareer.calendarToday(S);nativeRenvoiReglages.delais.protection=p;return S.renvoi.etape;})()`);
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29, start: 'veille', detailedLeagues: [] }));
  jours(jeu, 3); reunir(29); reunir(29); reunir(5);
  vm('nativeRenvoiReglages.postes.chance=100');
  let id; for (let j = 0; j < 9 && !(id = vm("S.clubMail.mails.find(x=>x.type==='renvoi_poste')?.id")); j++) jeu.regler(jeu.call('advance_day', { fromDate: jeu.call('snapshot').meta.calendarToday }));
  jeu.call('club_mail_reply', { id, choice: 'prendre_poste' });
  garder(jeu, n + '-j0'); donnees(jeu, vm, n + '-j0');
}));
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'etude-arrivee.gd')], {
  env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_ACCUEIL_GABI: '0',
    CD_GODOT_DATA_DIR: path.join(profil, 'jeu'), CD_ARRIVEE_OUTPUT: sortie, CD_ARRIVEE_MOMENTS: dossier },
  encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 28,
});
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^ARRIVEE|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 200).join('\n'));
fs.rmSync(profil, { recursive: true, force: true });
process.exit(!r.error && /ARRIVEE : [1-9]/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
