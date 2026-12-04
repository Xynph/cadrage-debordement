'use strict';
// Feuille de match de la sélection « comme FM » (04/12/2026), partie 1/2 : sélectionneur seul, « Je fais moi-même ».
// Réglage de feuille propre à la sélection (deux choix : « Je fais moi-même », « Le staff complète » ; décision de Léo du
// 04/12/2026), réglable sans club ; la délégation du club reste fermée au sélectionneur seul. La feuille commence vide, chaque
// choix est enregistré par le moteur (sauvegarde comprise) ; le staff n'écrit rien ; le match refuse une feuille
// incomplète et joue telle quelle une feuille de 23.
const { test } = require('node:test');
const { signerExport } = require('./helpers/signature-export.cjs');
const { assert, lire, VIDE_XV, VIDE_BANC, selectionneur, jusqua, completer, poser, jouee } = require('./helpers/feuille-selection-commun.cjs');

test('Sélectionneur seul, « Je fais moi-même » : feuille vide, choix enregistrés, match refusé jusqu’à 23', () => {
  const { jeu, model: depart, nation } = selectionneur('nation', 'manuel', { deferredCommits: true });
  try {
    assert.equal(depart.meta.feuilleMode, 'manuel');
    // Réglage de la feuille de la sélection : deux choix seulement, commande dédiée ; la délégation du club reste fermée.
    for (const mode of ['vides', 'manuel']) {
      const r = jeu.brut('national_set_feuille_mode', { mode });
      assert.equal(r.ok, true, 'réglage ' + mode + ' : ' + r.error);
      assert.equal(lire(jeu, 'S.national.feuille'), mode);
    }
    assert.equal(jeu.brut('national_set_feuille_mode', { mode: 'staff' }).ok, false, '« Le staff fait la composition » : pas en sélection');
    assert.equal(jeu.brut('set_delegation', { key: 'feuille', mode: 'vides' }).ok, false, 'réglage du club : club seulement');
    assert.equal(jeu.brut('set_delegation', { key: 'training', enabled: true }).ok, false, 'délégation de l’entraînement : club seulement');

    // Rassemblement ouvert : feuille vide visible, compteur 0/23.
    let model = jusqua(jeu, depart, m => !!m.international.choicesBySlot, 'rassemblement');
    let f = model.international.feuille;
    assert.ok(f, 'model.international.feuille exposée');
    assert.deepEqual([f.mode, f.compte, f.requis, f.complete], ['manuel', 0, 23, false]);
    assert.deepEqual(f.lineup, VIDE_XV);
    assert.deepEqual(f.reserves, VIDE_BANC);

    // Niveau des convoqués visible du sélectionneur (comme en club) ; un renfort du vivier non convoqué ni sur la feuille, et
    // un joueur d'un autre club hors du rassemblement, restent sans Niveau (« ? »).
    const camp = new Set(model.international.callups.filter(c => c.nation === nation).flatMap(c => c.playerIds));
    const convoques = model.international.squad.filter(p => camp.has(p.id));
    assert.ok(convoques.length >= 23, 'convoqués projetés');
    assert.ok(convoques.every(p => typeof p.rating === 'number' && p.knowledge?.exact === true && p.knowledge?.selection === true), 'Niveau des convoqués lisible');
    assert.ok(model.international.squad.filter(p => !camp.has(p.id)).every(p => p.rating === null), 'renfort non convoqué : Niveau inconnu');
    assert.ok(!JSON.stringify(model).includes('connuSelection'), 'marque interne retirée du modèle');
    const autres = (model.recruitment?.targets || model.recruitment?.players || []).concat(model.transfers?.market || [])
      .filter(p => p && typeof p.id === 'string' && !camp.has(p.id));
    for (const p of autres.slice(0, 50)) assert.equal(p.rating ?? null, null, 'joueur d’un autre club hors rassemblement : Niveau inconnu (' + p.id + ')');
    const dansVivier = lire(jeu, 'nativeInternationalRoster().filter(p=>p.clubId&&p.clubId!==S.club).slice(0,400).map(p=>p.id)');
    const autreClub = dansVivier.find(id => !camp.has(id));
    assert.ok(autreClub, 'un joueur d’un autre club hors rassemblement');
    const vu = (model.international.availability?.players || []).find(p => p.id === autreClub);
    if (vu) assert.equal(vu.rating ?? null, null, 'joueur hors rassemblement vu ailleurs : Niveau inconnu');
    // Niveau calculé d'un convoqué : une seule source, fournie dès l'ouverture par la projection de la sélection, égale au
    // `niveauCalcule` de sa ligne dans la fiche de son club (commande club_sheet) ; aucune qualité ajoutée à la copie.
    const texteModele = JSON.stringify(model);
    assert.ok(!texteModele.includes('niveauLigne'), 'ligne interne du Niveau retirée du modèle');
    const avecClub = convoques.filter(p => Number.isInteger(p.clubId));
    assert.ok(avecClub.length >= 3, 'convoqués d’un club (' + avecClub.length + ')');
    assert.ok(avecClub.every(p => p.niveauCalcule && typeof p.niveauCalcule.niveau === 'number'), 'Niveau calculé fourni pour chaque convoqué d’un club');
    assert.ok(avecClub.every(p => p.attributesV2 === undefined), 'aucune qualité ajoutée aux copies de la sélection');
    const clubs = [...new Set(avecClub.map(p => p.clubId))];
    let compares = 0;
    for (const club of clubs) {
      const lignes = new Map(jeu.call('club_sheet', { club }).clubSheet.squad.map(l => [l.id, l]));
      for (const p of avecClub.filter(x => x.clubId === club)) {
        assert.ok(lignes.has(p.id), 'convoqué dans la fiche de son club (' + p.id + ')');
        assert.deepEqual(p.niveauCalcule, lignes.get(p.id).niveauCalcule, 'Niveau calculé du convoqué = fiche de son club (' + p.id + ')');
        compares++;
      }
    }
    assert.equal(compares, avecClub.length);

    // Choix validés par le moteur : joueur proposé à la place, une seule fois.
    const choix = model.international.choicesBySlot;
    const pleine = completer(choix);
    assert.ok(pleine.every(Boolean), 'feuille de 23 possible avec les convoqués');
    const doublon = [...pleine]; doublon[1] = doublon[0];
    assert.equal(poser(jeu, doublon).ok, false, 'un joueur deux fois');
    const horsPoste = [...VIDE_XV, ...VIDE_BANC]; horsPoste[0] = choix.lineup[14].find(id => !choix.lineup[0].includes(id));
    assert.ok(horsPoste[0], 'un arrière qui n’est pas pilier');
    assert.equal(poser(jeu, horsPoste).ok, false, 'joueur non proposé à cette place');
    const inconnu = [...VIDE_XV, ...VIDE_BANC]; inconnu[3] = 'inconnu-0';
    assert.equal(poser(jeu, inconnu).ok, false, 'joueur non convoqué');

    // Dix choix : compteur 10/23, gardés dans la carrière et après une reprise de la sauvegarde.
    const dix = pleine.map((id, i) => i < 10 ? id : null);
    let r = poser(jeu, dix);
    assert.equal(r.ok, true, r.error);
    // Décision courante, comme une place de la feuille du club : réponse d'abord, écriture ensuite (écriture différée du jeu),
    // sinon chaque choix attend une sauvegarde complète et un second clic rapide est refusé par l'interface.
    assert.equal(jeu.bridge.handle.pending(), 'national_set_sheet', 'choix de la feuille écrit après la réponse');
    f = r.model.international.feuille;
    assert.deepEqual([f.compte, f.complete], [10, false]);
    assert.deepEqual([...f.lineup, ...f.reserves], dix);
    assert.deepEqual(lire(jeu, '[...S.national.sheet.lineup,...S.national.sheet.reserves]'), dix);
    const texte = jeu.call('export').meta.exportText;
    model = jeu.call('import', { text: texte });
    assert.deepEqual([...model.international.feuille.lineup, ...model.international.feuille.reserves], dix, 'feuille reprise de la sauvegarde');
    // Sauvegarde dont la feuille de sélection est mal formée : refusée.
    const doc = JSON.parse(texte);
    doc.state.national.sheet.lineup = doc.state.national.sheet.lineup.slice(0, 3);
    assert.equal(jeu.brut('import', { text: signerExport(doc, jeu.bridge.vm) }).ok, false, 'feuille de sélection mal formée');

    // Jour du match : le staff n'a rien écrit, le match attend une feuille de 23.
    model = jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'jour du match');
    const match = model.international.currentManagedFixture;
    f = model.international.feuille;
    assert.equal(f.complete, false);
    assert.ok([...f.lineup, ...f.reserves].every((id, i) => id === null || id === dix[i]), 'le staff n’écrit rien en « Je fais moi-même »');
    const courrier = (model.international.mail || []).find(m => m.id === 'match-day/' + match.id);
    assert.ok(courrier, 'courrier du jour de match');
    assert.match(courrier.body, /Compose ta feuille de match\.$/, 'courrier : la feuille est à composer, pas « prête à vérifier »');
    r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, false, 'match refusé avec une feuille incomplète');
    assert.match(r.error, new RegExp('Feuille ' + f.compte + '/23'));
    assert.equal(jeu.brut('advance_until_event', { fromDate: match.date }).ok, false, 'pas d’avance avant le match');

    // Feuille de 23 : jouée telle quelle.
    const finale = completer(model.international.choicesBySlot);
    r = poser(jeu, finale);
    assert.equal(r.ok, true, r.error);
    assert.deepEqual([r.model.international.feuille.compte, r.model.international.feuille.complete], [23, true]);
    r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, true, r.error);
    const entres = jouee(jeu, match.id, nation);
    assert.ok(entres && entres.length > 15, 'apparitions enregistrées');
    assert.deepEqual(entres, finale.slice(0, entres.length), 'feuille du manager jouée telle quelle (XV et remplaçants entrés)');
  } finally { jeu.fermer(); }
});
