extends SceneTree

const Flow = preload("helpers/contextual_flow.gd")
const TRI := "SelectionsTri_nation"
const PREMIER_COURRIER := "international:national-jobs"

var app: Control
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok

func settle() -> void:
	for frame in 6: await process_frame

func wait_engine() -> bool:
	var deadline := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	app.timer.stop()
	await settle()
	return check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok,
		"Réponse du moteur : " + str(app.last_command) + " " + str(app.last_error))

func button(id: String) -> Button:
	return app.root_content.find_child(id, true, false) as Button

func activate(id: String) -> bool:
	var control := button(id)
	if not check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton disponible : " + id):
		return false
	control.pressed.emit()
	await settle()
	return true

func key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if await wait_engine():
		root.size = Vector2i(1280, 720)
		if check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Créer la carrière Monde"):
			if await wait_engine() and await Flow.settle_club_meetings(app, self, check):
				await offres()
				await convocations()
				await rencontres()
	print("SELECTIONS_ROBUSTESSE ", JSON.stringify({"failures": failures}))
	await app._close(0 if failures.is_empty() else 1)

func courrier(id: String) -> bool:
	app._reset_reception(id)
	app._navigate("Réception", false)
	await settle()
	return await activate("InboxOpenInternational")

func offres() -> void:
	if not await courrier(PREMIER_COURRIER): return
	if not await activate("InternationalTab_callups"): return
	# Format B (05/12/2026) : la liste des sélections est derrière la bascule « Sélections » quand il y a des convoqués.
	if button("ConvocMode_selections") != null and not await activate("ConvocMode_selections"): return
	if not await activate("SelectionLigne_FRA"): return
	check(str(app.management_ui.international.get("navigation_id", "")) == "FRA", "Fiche France ouverte avant de relire le courrier")
	if not await courrier(PREMIER_COURRIER): return
	var tabs := app.root_content.find_child("InternationalTabs", true, false) as TabContainer
	check(app.route == "Sélections" and tabs != null and tabs.get_current_tab_control().name == "Offres",
		"Le courrier général rouvre les Offres à la place de la fiche France")
	# Deux statuts contrastés dans le modèle de cette carrière pour contrôler précisément le filtre.
	var international: Dictionary = app.model.international
	international.jobs = [
		{"nation": "FRA", "name": "France", "status": "offre"},
		{"nation": "ENG", "name": "Angleterre", "status": "vacant"},
	]
	var cible := {"id": "national-offer/qa/FRA", "kind": "international_job", "title": "Offre de la France",
		"body": "Poste de sélectionneur.", "date": app.model.meta.calendarToday, "action": "national_job", "nation": "FRA"}
	international.mail.push_front(cible)
	app.management_ui.international = {}
	app._render(false)
	await settle()
	if not await activate("OffresTuile_vacant"): return
	check(button("OffrePays_FRA") == null and button("OffrePays_ENG") != null, "Le filtre courant masque la France")
	if not await courrier("international:" + str(cible.id)): return
	var ligne := app.root_content.find_child("OffreLigneCible", true, false) as Control
	check(ligne != null and ligne.is_visible_in_tree() and ligne.find_child("OffrePays_FRA", true, false) != null,
		"Le courrier ciblé affiche l’offre France masquée par le filtre")
	if not await activate("OffresTuile_vacant"): return
	check(button("OffrePays_FRA") == null, "Le filtre reste utilisable après l’arrivée depuis le courrier")

func convocations() -> void:
	app.management_ui.international = {}
	app.management_ui.international_section = "callups"
	app._navigate("Sélections", false)
	await settle()
	if button("ConvocMode_selections") != null and not await activate("ConvocMode_selections"): return
	var tri := button(TRI)
	if not check(tri != null and tri.is_visible_in_tree(), "Tri de Convocations disponible"): return
	tri.grab_focus()
	key(KEY_ENTER)
	await settle()
	var nouveau := button(TRI)
	if not check(nouveau != null and not is_instance_valid(tri), "Entrée a reconstruit le tri"):
		return
	check(nouveau.has_focus(), "Le tri conserve son focus après la reconstruction")
	var liste: Node = app.root_content.find_child("InternationalSelectionsListe", true, false)
	if check(liste != null, "Table des sélections disponible"):
		await defilement_clavier(liste.find_child("SelectionsListeDefile", true, false) as ScrollContainer, "SelectionLigne_*", "Convocations")
	var asc: bool = app.management_ui.selections_liste.asc
	nouveau.grab_focus()
	key(KEY_ENTER)
	key(KEY_2)
	await settle()
	check(app.route == "Réception" and app.management_ui.selections_liste.asc != asc,
		"Un tri suivi du raccourci Réception dans la même trame applique les deux actions")

func rencontres() -> void:
	var fixtures: Array = []
	for jour in range(1, 21):
		fixtures.append({"id": "qa-clavier-%d" % jour, "date": "2099-09-%02d" % jour, "homeId": "FRA", "awayId": "ENG",
			"phase": "league", "round": jour, "kickoffLocal": "21:00", "result": null})
	app.model.international.editions.append({"id": "qa-clavier", "name": "Édition de recette", "year": 2099, "fixtures": fixtures})
	app.management_ui.international_section = "editions"
	app.management_ui.international_editions = {"year": 2099, "edition": "qa-clavier", "mode": 1}
	app._navigate("Sélections", false)
	await settle()
	var defile := app.root_content.find_child("InternationalFixtureScroll", true, false) as ScrollContainer
	await defilement_clavier(defile, "InternationalFixture_*", "Rencontres")

func defilement_clavier(defile: ScrollContainer, pattern: String, ecran: String) -> void:
	check(root.size == Vector2i(1280, 720), ecran + " : fenêtre de 1280 × 720")
	if not check(defile != null and defile.is_visible_in_tree(), ecran + " : liste défilante visible"): return
	var lignes := defile.find_children(pattern, "Button", true, false)
	if not check(lignes.size() > 1, ecran + " : plusieurs lignes à parcourir"): return
	defile.scroll_vertical = 0
	(lignes[0] as Button).grab_focus()
	for index in range(1, lignes.size()):
		key(KEY_TAB)
		await process_frame
		var focus := root.gui_get_focus_owner()
		if not check(focus == lignes[index], ecran + " : Tab atteint la ligne %d" % index): return
		var centre := focus.get_global_rect().get_center()
		if not check(defile.get_global_rect().has_point(centre) and root.get_visible_rect().has_point(centre),
			ecran + " : la ligne %d focalisée reste à l’écran" % index): return
	check(defile.scroll_vertical > 0, ecran + " : le focus a fait défiler la liste intérieure")
