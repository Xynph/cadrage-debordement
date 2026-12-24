extends SceneTree
## Fiches dans la coque du jeu, avec un prêt et un import traités par le worker d'une carrière Monde.
const Fiche = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Flow = preload("helpers/contextual_flow.gd")

var _app: Control
var _echecs := 0
var _controles := 0

func _initialize() -> void: call_deferred("_executer")

func _expect(condition: bool, message: String) -> void:
	_controles += 1
	if condition: return
	_echecs += 1
	printerr("FAIL: ", message)

func _terminer() -> void:
	print("FICHES LIMITES : ", _controles, " contrôles, ", _echecs, " échec(s)")
	quit(0 if _echecs == 0 else 1)

func _commande(id: String, payload: Dictionary = {}, destination: String = "") -> bool:
	var accepted: bool = _app._command(id, payload, destination)
	while _app.waiting: await process_frame
	_app.timer.stop()
	var ok: bool = accepted and _app.bridge.last_response_ok
	_expect(ok, "%s · %s" % [id, _app.last_error])
	return ok

func _page() -> Control:
	return _app.root_content.find_child("FicheClub", true, false) as Control

func _ouvrir(id: int) -> Dictionary:
	var ouvert: bool = Fiche.open(_app, id)
	_expect(ouvert, "Ouverture de la fiche du club %d" % id)
	if not ouvert: return {}
	# Une première construction peut demander la fiche au moteur par appel différé.
	await process_frame
	while _app.waiting: await process_frame
	var page := _page()
	_expect(page != null and int(page.get("club_id")) == id, "Fiche affichée du club %d" % id)
	var data: Dictionary = page.get("data") if page != null else {}
	_expect(not data.is_empty(), "Fiche chargée pour le club %d" % id)
	return data

func _executer() -> void:
	root.size = Vector2i(1920, 1080)
	_app = load("res://main.tscn").instantiate()
	root.add_child(_app)
	while _app.waiting or _app.model.is_empty(): await process_frame
	_app.timer.stop()
	if not await _commande("new_career", {"mode":"world-champ", "club":0}):
		_terminer()
		return
	if not await Flow.settle_club_meetings(_app, self, _expect):
		_terminer()
		return
	if _app.coach != null: _app.coach.close()
	var adversaire: Dictionary = await _ouvrir(1)
	if not adversaire.is_empty():
		_comparaison()
		_finale_neutre(adversaire)
	_courrier_precontrat()
	_frise_histoire()
	await _pret_et_import()
	await _fiche_apres_confirmation()
	_terminer()

func _valeurs_comparaison() -> Array[String]:
	var bouton := _page().find_child("ClubSheetCompare", true, false) as Button
	_expect(bouton != null, "Bouton Comparer")
	if bouton == null: return []
	bouton.pressed.emit()
	var dialogue := _app.get_node_or_null("ClubSheetComparison") as AcceptDialog
	_expect(dialogue != null, "Comparaison ouverte")
	if dialogue == null: return []
	# Les libellés natifs de la fenêtre ne font pas partie des cellules du tableau.
	var grilles := dialogue.find_children("*", "GridContainer", false, false)
	var valeurs: Array[String] = []
	if grilles.size() == 1:
		var labels := grilles[0].find_children("*", "Label", false, false)
		for i in [4, 5, 10]:
			if i < labels.size(): valeurs.append((labels[i] as Label).text)
	dialogue.free()
	return valeurs

func _comparaison() -> void:
	_expect(_valeurs_comparaison() == ["—", "—", "0 / 0"], "En juillet, les deux clubs attendent leur classement")
	var ligne: Dictionary = {}
	for division: Dictionary in _app.model.leagues:
		if division.id != _app.model.meta.leagueId: continue
		for club: Dictionary in division.rows:
			if club.id == _app.model.club.id: ligne = club
	_expect(not ligne.is_empty(), "Ligne de classement du club du manager")
	if ligne.is_empty(): return
	var original := ligne.duplicate()
	ligne.merge({"rank":2, "standingsOpen":true, "played":1, "pf":31, "pa":17}, true)
	var valeurs := _valeurs_comparaison()
	_expect(valeurs.size() == 3 and valeurs[0] == "2" and valeurs[2] == "31 / 17", "Après J1, rang et points pour/contre viennent de la ligne du championnat")
	ligne.merge(original, true)

func _texte(parent: Node, debut: String) -> bool:
	return parent != null and parent.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.begins_with(debut))

func _finale_neutre(fiche: Dictionary) -> void:
	var original := fiche.duplicate()
	var finale := {"fixtureId":"finale", "date":"2027-06-26", "competitionId":"elite", "phase":"final", "kickoffLocal":"19:05", "home":false, "neutral":true, "opponent":0, "venue":"Terrain désigné"}
	fiche.next = finale
	fiche.headToHead = {"played":0, "upcoming":{"neutral":true, "stadium":"Terrain désigné", "date":finale.date, "kickoffLocal":finale.kickoffLocal, "competitionId":"elite"}}
	_app._render(false)
	_expect(_texte(_page().find_child("ClubSheetSeason", true, false), "Terrain neutre · 26 juin 2027 · 19:05"), "La finale à venir est sur terrain neutre")
	_expect(_texte(_page().find_child("ClubSheetHeadToHead", true, false), "Terrain neutre · Terrain désigné"), "Lieu de la confrontation annoncé")
	fiche.headToHead.merge({"played":1, "won":1, "drawn":0, "lost":0}, true)
	_app._render(false)
	var bilan := _page().find_child("ClubSheetHeadToHead", true, false)
	_expect(bilan != null and bilan.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.text == "26 juin 2027 · 19:05 · Terrain désigné"), "Bilan rempli · date, heure et stade du prochain rendez-vous")
	var resultat := finale.merged({"played":true, "for":24, "against":12, "outcome":"V"})
	fiche.next = null
	fiche.results = [resultat]
	fiche.fixtures = [resultat]
	_app._render(false)
	_expect(_texte(_page().find_child("ClubSheetResult0", true, false), "Neutre"), "Résultat sur terrain neutre")
	var bouton := _page().find_child("ClubSheetCalendar", true, false) as Button
	if bouton != null: bouton.pressed.emit()
	var calendrier := _app.get_node_or_null("ClubCalendarDialog") as AcceptDialog
	_expect(calendrier != null and _texte(calendrier.find_child("ClubCalendarRow0", true, false), "Neutre"), "Calendrier du club · résultat sur terrain neutre")
	if calendrier != null: calendrier.free()
	fiche.merge(original, true)
	_app._render(false)

func _academie() -> Dictionary:
	return _app.model.get("clubLife", {}).get("academyPathways", {})

func _pret_et_import() -> void:
	if not _academie().get("active", false):
		if not await _commande("academy_activate", _academie().context.merged({"confirmed":true})): return
	var eligibles: Array = _academie().seniors.filter(func(p: Dictionary) -> bool: return p.loanEligible)
	if eligibles.is_empty():
		var jeunes: Array = _academie().players
		_expect(not jeunes.is_empty() and bool(_academie().promotionAvailable), "Un espoir peut rejoindre l’effectif pro")
		if jeunes.is_empty() or not _academie().promotionAvailable: return
		if not await _commande("academy_promote", _academie().context.merged({"playerId":jeunes[0].id, "years":1, "confirmed":true})): return
		eligibles = _academie().seniors.filter(func(p: Dictionary) -> bool: return p.loanEligible)
	var clubs: Array = _academie().loanClubs
	_expect(not eligibles.is_empty() and not clubs.is_empty(), "Un jeune hors feuille et un club d’accueil disponibles")
	if eligibles.is_empty() or clubs.is_empty(): return
	var joueur := str(eligibles[0].id)
	var origine := int(_app.model.club.id)
	var accueil := int(clubs[0].id)
	if not await _commande("export"): return
	var exporte: String = _app.model.meta.get("exportText", "")
	_expect(not exporte.is_empty(), "Carrière exportée juste avant le prêt")
	if exporte.is_empty(): return
	var stamp := Fiche.stamp(_app)
	if not await _commande("club_sheet", {"club":origine}): return
	_expect(_a_joueur(Fiche.cached(_app, origine), joueur), "Fiche d’origine mise en mémoire avec le jeune")
	var avant := await _ouvrir(accueil)
	if avant.is_empty(): return
	var compte := int(avant.squadSize)
	_expect(not _a_joueur(avant, joueur), "Fiche d’accueil mise en mémoire avant le prêt")
	_app._navigate("Bureau", false)
	if not await _commande("academy_loan", _academie().context.merged({"playerId":joueur, "to":accueil, "confirmed":true})): return
	_expect(Fiche.stamp(_app) == stamp, "Le prêt et sa lecture ont lieu le même jour")
	_expect(Fiche.cached(_app, origine).is_empty(), "La fiche du club prêteur a expiré")
	var apres := await _ouvrir(accueil)
	_expect(_a_joueur(apres, joueur) and int(apres.get("squadSize", 0)) == compte + 1, "Le club d’accueil affiche le jeune et compte un joueur de plus")
	# Réchauffe la fiche avec l'état après le prêt, même si le contrôle précédent a échoué.
	if not _a_joueur(apres, joueur):
		if not await _commande("club_sheet", {"club":accueil}): return
		Fiche.cached(_app, accueil)
	# La confirmation d'import du jeu ramène à la Réception avant de consulter à nouveau la fiche.
	if not await _commande("import", {"text":exporte}, "Réception"): return
	_expect(Fiche.stamp(_app) == stamp, "L’import a la même date, semaine et saison")
	var repris := await _ouvrir(accueil)
	_expect(not _a_joueur(repris, joueur) and int(repris.get("squadSize", 0)) == compte, "L’import relit la fiche de la carrière reprise")

func _a_joueur(fiche: Dictionary, joueur: String) -> bool:
	return fiche.get("squad", []).any(func(p: Dictionary) -> bool: return str(p.id) == joueur)

func _fiche_apres_confirmation() -> void:
	if not await _commande("new_career", {"mode":"world-champ", "club":102, "start":"veille"}): return
	if not await Flow.prepare_match_day(_app, self, _expect): return
	if not await _commande("train"): return
	if not await Flow.settle_club_meetings(_app, self, _expect): return
	if not await _commande("auto_lineup"): return
	var paire: Array = _app.model.next.pair
	var club_id := int(paire[1] if paire[0] == _app.model.club.id else paire[0])
	var avant := await _ouvrir(club_id)
	if avant.is_empty(): return
	var stamp := Fiche.stamp(_app)
	var confrontation: Variant = avant.get("headToHead", {}).get("upcoming")
	var rencontre := _id_rencontre(confrontation)
	_expect(not rencontre.is_empty() and confrontation.get("date") == _app.model.meta.calendarToday, "La fiche chargée annonce la confrontation du jour")
	_expect(_id_rencontre(avant.get("next")) == rencontre, "Le prochain rendez-vous de la fiche est le match du jour")
	if rencontre.is_empty(): return
	_app._navigate("Bureau", false)
	if not await _commande("begin_match"): return
	# Les lots de pas s’arrêtent sur une causerie réelle du moteur.
	for phase: String in ["pre", "half", "post"]:
		var scene: Variant = _app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		for _lot in 40:
			if scene is Dictionary: break
			# Blessure ou saignement chez nous : le direct attend le choix du remplaçant ; on garde celui du staff.
			var choix: Variant = _app._live().get("incidentChoix")
			if choix is Dictionary:
				var garde: Array = choix.get("options", []).filter(func(o: Dictionary) -> bool: return o.get("actuel", false))
				if not garde.is_empty() and not await _commande("match_incident_choice", {"cle":choix.cle, "id":garde[0].id}): return
				if not await _commande("pause", {"paused":false}): return
			if not await _commande("tick", {"steps":120}): return
			scene = _app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		var phase_atteinte: bool = scene is Dictionary and scene.get("phase") == phase
		_expect(phase_atteinte, "Causerie réelle du match · " + phase)
		if not phase_atteinte: return
		if phase == "post":
			_expect(not _resultat_confirme() and is_same(Fiche.cached(_app, club_id), avant), "Le résultat attend sa validation et la fiche d’avant-match est encore en cache")
		if not await _commande("match_talk_continue", {"key":scene.key, "phase":phase, "skip":true}): return
	# Selon le parcours, la causerie laisse la validation au bouton de l’après-match.
	if not _resultat_confirme():
		if not await _commande("finish_round"): return
	_expect(_resultat_confirme() and Fiche.stamp(_app) == stamp, "Résultat confirmé au même instant de la carrière")
	_app._navigate("Réception", false)
	var apres := await _ouvrir(club_id)
	_expect(_id_rencontre(apres.get("next")) != rencontre, "La fiche rouverte retire le match du prochain rendez-vous")
	_expect(_id_rencontre(apres.get("headToHead", {}).get("upcoming")) != rencontre, "La fiche rouverte retire le match des confrontations à venir")
	_expect(apres.get("results", []).any(func(r: Dictionary) -> bool: return _id_rencontre(r) == rencontre), "La fiche rouverte affiche le résultat confirmé")

func _resultat_confirme() -> bool:
	var cadence: Variant = _app.model.get("meta", {}).get("calendarCadence")
	return cadence is Dictionary and cadence.get("resultConfirmed", false) == true

func _id_rencontre(rencontre: Variant) -> String:
	return str(rencontre.get("fixtureId", "")) if rencontre is Dictionary else ""

func _courrier_precontrat() -> void:
	var life: Dictionary = _app.model.clubLife
	var boite: Dictionary = life.clubMail
	var interclubs: Dictionary = life.interclubMarket
	var candidats: Array = interclubs.get("candidates", [])
	_expect(not candidats.is_empty(), "Monde · un acheteur est disponible pour le précontrat")
	if candidats.is_empty(): return
	var joueur := "test-ancien-joueur"
	var personne: Dictionary = candidats[0].duplicate(true)
	personne.id = joueur
	personne.playerId = joueur
	personne.knowledge = {"exact":true}
	personne.attributesV2 = {}
	for famille: Array in load("res://ui/player_attributes.gd").GROUPS:
		for qualite: Array in famille[1]: personne.attributesV2[qualite[0]] = 60
	var mail := {"id":"mail-9999", "type":"precontrat_signe", "date":"2027-06-30", "categorie":"transferts", "ecran":"fiche", "joueur":joueur, "club":personne.clubId, "status":"nouveau", "sujet":"Précontrat signé", "corps":"Départ le 1er juillet", "expediteur":"Le directeur sportif", "reponses":[]}
	life.clubMail = {"mails":[mail]}
	life.interclubMarket = {"candidates":[]}
	_app._reset_reception(str(mail.id))
	_app._navigate("Réception", false)
	var action := _app.root_content.find_child("InboxClubMailOpen", true, false) as Button
	_expect(action != null and action.disabled and action.text == "Joueur parti du club", "Courrier · départ indiqué quand le dossier est inaccessible")
	life.interclubMarket = {"candidates":[personne]}
	_clic_precontrat(mail, personne, "Joueur parti chez l’acheteur")
	var acheteurs: Array = candidats.filter(func(candidat: Dictionary) -> bool: return candidat.clubId != personne.clubId)
	_expect(not acheteurs.is_empty(), "Monde · un acheteur distinct du club d’accueil est disponible")
	if not acheteurs.is_empty():
		personne.loanFromClubId = _app.model.club.id
		mail.club = acheteurs[0].clubId
		_clic_precontrat(mail, personne, "Joueur prêté, acheteur distinct du club d’accueil")
		mail.erase("club")
		_clic_precontrat(mail, personne, "Joueur prêté, acheteur absent du courrier")
		personne.erase("loanFromClubId")
		_clic_precontrat(mail, personne, "Joueur parti, acheteur absent du courrier")
	life.clubMail = boite
	life.interclubMarket = interclubs
	_app._navigate("Bureau", false)

func _clic_precontrat(mail: Dictionary, personne: Dictionary, cas: String) -> void:
	_app._reset_reception(str(mail.id))
	_app._navigate("Réception", false)
	var action := _app.root_content.find_child("InboxClubMailOpen", true, false) as Button
	_expect(action != null and not action.disabled and action.text == "Ouvrir · Fiche du joueur", cas + " · bouton de courrier actif")
	if action == null or action.disabled: return
	action.pressed.emit()
	var page: Dictionary = _app.management_ui.get("recrutement_page", {})
	var nom := _app.root_content.find_child("ProspectProfileName", true, false) as Label
	_expect(_app.route == "Recrutement" and page.get("kind") == "dossier" and page.get("source") == "interclub"
		and page.get("id") == personne.id and nom != null and nom.text == personne.name, cas + " · ouvre le dossier exact")

func _frise_histoire() -> void:
	var club: Dictionary = _app.model.club
	var club_id := int(club.id)
	var autre := club_id + 1
	var annee: int = _app.model.meta.season
	var palmares: Dictionary = club.palmares
	var archives: Dictionary = _app.model.archives
	_app.model.meta.season = 5
	club.palmares = {"recent":[
		{"year":2030,"season":"2029-30","competition":"elite","kind":"titre","text":"Champion"},
		{"year":2028,"season":"2027-28","competition":"elite","kind":"rang","text":"2e place"},
		{"year":2027,"season":"2026-27","competition":"elite","kind":"rang","text":"2e place"},
		{"year":2027,"season":"2026-27","competition":"elite","kind":"final","text":"Finaliste"},
		{"year":2027,"season":"2026-27","competition":"challenge","kind":"titre","text":"Champion"},
		{"year":2026,"season":"2025-26","competition":"challenge","kind":"titre","text":"Champion"},
	]}
	_app.model.archives = {"seasons":[
		{"season":1,"standings":{"elite":[autre,club_id]},"europe":{"challenge":{"champion":club_id}}},
		{"season":2,"standings":{"elite":[autre,club_id]}},
		{"season":3,"standings":{"elite":[club_id,autre]}},
		{"season":4,"standings":{"elite":[club_id,autre]},"champions":[{"leagueId":"elite","clubId":club_id}]},
	]}
	# Frise lue de la projection `histoireClub` (une colonne par saison) ; les faits de chaque saison sont dans son ruban.
	var histoire: Variant = _app.model.get("histoireClub")
	var colonnes: Array = []
	for saison: String in ["2030-31","2025-26","2026-27","2027-28","2028-29","2029-30"]:
		colonnes.append({"saison":saison,"division":{"id":"elite","nom":"Élite","court":"Élite"},"rang":null,"nbClubs":null,"titre":false,"finale":false,"enCours":saison=="2030-31","objectif":null,"bilan":null,"capitaine":null,"marqueur":null,"affluence":null})
	_app.model.histoireClub = {"compteurs":{"titres":0,"finales":0,"saisons":0,"meilleurRang":null,"recordAffluence":null},"coupes":[],"saisons":colonnes}
	_app.management_ui.immersive08_club_tab = "history"
	_app.management_ui.erase("club_history_season")
	_app.management_ui.erase("club_history_compare")
	_app._navigate("Club", false)
	var saisons: Array[String] = []
	var faits: Array[String] = []
	for etape: Node in _app.root_content.find_children("ClubHistoryStep_*", "Button", true, false):
		(etape as Button).pressed.emit()
		var ruban: Node = _app.root_content.find_child("ClubHistoryRibbon", true, false)
		for fait: Node in ruban.find_children("ClubHistoryFact*", "PanelContainer", true, false):
			var textes := fait.find_children("*", "Label", true, false)
			if textes.is_empty(): continue
			saisons.append(str(etape.get_meta("saison")))
			faits.append((textes[0] as Label).text.get_slice(" · ", 0))
	_expect(saisons == ["2025-26","2026-27","2026-27","2026-27","2027-28","2028-29","2029-30","2030-31"], "Histoire · les étapes uniques sont dans l’ordre des saisons")
	_expect(faits == ["Champion","Champion","Finaliste","2e place","2e place","1re place","Champion","En cours"], "Histoire · titres, rangs et finale distincts sont conservés")
	_app.model.meta.season = annee
	club.palmares = palmares
	_app.model.archives = archives
	_app.model.histoireClub = histoire
	_app.management_ui.erase("club_history_season")
	_app._navigate("Bureau", false)
