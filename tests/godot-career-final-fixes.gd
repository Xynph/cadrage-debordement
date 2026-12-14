extends SceneTree

var app: Control
var fixtures: Dictionary
var parcours: String = OS.get_environment("CD_GODOT_FINAL_CASE")
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	if parcours not in ["repli", "standard", "office"] or OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or OS.get_environment("CD_GODOT_FIXTURES").is_empty():
		quit(2)
		return
	fixtures = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_GODOT_FIXTURES")))
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func _wait() -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	_check(not app.waiting, "Native command completes")

func _command(command: String, payload: Dictionary = {}) -> void:
	print("SDK_COMMAND godot-career-final-fixes ",command)
	app._command(command, payload)
	await _wait()
	_check(app.last_error.is_empty(), "Native command accepted: " + command)

func _buttons(node: Node) -> Array[Button]:
	var result: Array[Button] = []
	if node is Button: result.append(node)
	for child in node.get_children(): result.append_array(_buttons(child))
	return result

func _button(node: Node, text: String) -> Button:
	for button in _buttons(node):
		if button.text == text: return button
	return null

func _labels(node: Node) -> Array[Label]:
	var result: Array[Label] = []
	if node is Label: result.append(node)
	for child in node.get_children(): result.append_array(_labels(child))
	return result

## Banc : la fenêtre Équipe du direct (médaillons du XV, tuiles du banc ; choix de Léo du 18/11/2026).
func _pick_slot(slot: int) -> bool:
	var surface: Control = app.match_screen
	if not surface.equipe.visible: surface.ouvrir_equipe()
	_check(surface.equipe.medaillons.size() == 15, "Les quinze postes réels restent sélectionnables, y compris les postes vacants")
	var present: bool = surface.equipe.medaillons.has(slot)
	_check(present, "Le médaillon du poste %d est présent" % slot)
	if not present: return false
	if surface.equipe.poste_choisi != slot: surface.equipe.choisir_poste(slot)
	var choisi: bool = surface.equipe.poste_choisi == slot
	_check(choisi, "Le médaillon du poste %d est sélectionné" % slot)
	return choisi

func _tuile(id: String) -> Button:
	return app.match_screen.equipe.tuiles.get(id)

func _eligible(id: String) -> bool:
	var tuile := _tuile(id)
	return tuile != null and bool(tuile.get_meta("eligible", false))

func _incoming_permissions(slot: int, avant_delai: bool = false) -> void:
	var live: Dictionary = app.model.live
	var allowed: Array = live.substitutions[slot].inIds
	var entrants := 0
	if avant_delai: _check(allowed.is_empty(), "Le poste vacant ne propose aucun entrant avant 20 minutes")
	for player in live.reserves:
		if not player is Dictionary: continue
		entrants += 1
		_check(_tuile(str(player.id)) != null and _eligible(str(player.id)) == (player.id in allowed), "Entrant permission follows native slot: " + player.name)
	_check(entrants > 0, "Des entrants du banc ont bien été contrôlés au poste %d" % slot)

func _import_bench_fixture(file: String) -> void:
	# Chaque témoin est une reprise indépendante, même si les sauvegardes décrivent la même rencontre.
	if parcours == "standard": app.management_ui.erase("match_temps_forts_rencontre")
	await _command("import", {"text":FileAccess.get_file_as_string(file)})

func _check_standard(panel: Node) -> void:
	_check(panel != null and panel.temps_forts_actifs() and panel.regie.niveau == str(app.user_preferences.data.match_highlights), "Le vrai direct utilise les temps forts au réglage du jeu")

func _bench() -> void:
	await _import_bench_fixture(fixtures.before20)
	app._navigate("Match")
	var panel: Node = app.match_screen
	if parcours == "standard": _check_standard(panel)
	else: _check(panel != null and panel.regie == null, "Le vrai direct utilise le repli sans régie")
	if panel == null: return
	_check(panel.has_method("_toggle_drawer"), "Le banc appartient au direct contextuel actuel")
	if _pick_slot(8): _incoming_permissions(8, true)
	await _import_bench_fixture(fixtures.after20)
	panel = app.match_screen
	if parcours == "standard": _check_standard(panel)
	if _pick_slot(8):
		_incoming_permissions(8)
		var autorises: Array = app.model.live.substitutions[8].inIds
		_check(not autorises.is_empty(), "Le poste vacant propose des entrants après 20 minutes")
		if autorises.is_empty(): return
		var incoming: String = autorises[0]
		var name: String = ""
		for player in app.model.live.reserves:
			if player is Dictionary and player.id == incoming: name = player.name
		var button := _tuile(incoming)
		if button == null: return # Son absence est déjà signalée par _incoming_permissions.
		button.grab_focus()
		await _command("snapshot")
		if parcours == "standard": _check_standard(app.match_screen)
		_check(_tuile(incoming) == button and button.has_focus(), "Unchanged bench keeps actual controls and focus · " + name)
		await _command("pause", {"paused":false})
		_check(app.model.live.get("paused") == false and app.model.live.get("finished") == false, "La reprise remet effectivement le match en jeu")
		_check(_tuile(incoming) != null and not _eligible(incoming), "Running match disables selected vacant entrant · minute=" + str(app.model.live.get("minute")))
		await _command("pause", {"paused":true})
		_check(_eligible(incoming) and panel.equipe.visible and panel.equipe.poste_choisi == 8, "Pause restores selected vacant slot permission and window")
		_tuile(incoming).pressed.emit()
		await _wait()
		_check(app.last_error.is_empty() and app.model.live.lineup[8] is Dictionary and app.model.live.lineup[8].id == incoming, "Vacant bench button sends a successful real native change")
	await _import_bench_fixture(fixtures.twoVacancies)
	panel = app.match_screen
	if parcours == "standard": _check_standard(panel)
	if _pick_slot(6):
		_incoming_permissions(6)
		var autorises: Array = app.model.live.substitutions[6].inIds
		_check(not autorises.is_empty(), "La seconde vacance propose des entrants après 20 minutes")
		if autorises.is_empty(): return
		var incoming: String = autorises[0]
		var name: String = ""
		for player in app.model.live.reserves:
			if player is Dictionary and player.id == incoming: name = player.name
		_tuile(incoming).pressed.emit()
		await _wait()
		_check(app.last_error.is_empty() and app.model.live.lineup[5] == null and app.model.live.lineup[6] is Dictionary and app.model.live.lineup[6].id == incoming, "Second vacancy is filled through the UI without changing the first")

func _clocks() -> void:
	var model: Dictionary = app.model.duplicate(false)
	for pair: Array in [["halftime","MI-TEMPS",true],["resumed","65′",false],["tactical","65′",true],["extraStart","80′",false],["extraPause","80′",true],["extraSecond","90′",false],["finished","TERMINÉ",true]]:
		model["live"] = fixtures[pair[0]]
		# Données de rejeu absentes : en direct standard, la régie reste là et doit rendre la main.
		_check(not model.live.has("direct"), "Clock fixture carries no replay data: " + pair[0])
		if parcours == "standard": _check(app.match_screen.regie != null, "Standard clock state keeps its replay director: " + pair[0])
		app.match_screen.update_frame(model)
		_check(app.match_screen.clock.text == pair[1], "Actual native clock state " + pair[0] + " displays " + pair[1])
		_check(app.match_screen.stage._paused == pair[2], "Actual renderer motion follows current pause state: " + pair[0])

func _current_office(model: Dictionary) -> void:
	var hero: Node = app.body.find_child("OfficeFixture", true, false)
	_check(hero != null, "Current immersive office emits actual fixture controls")
	if hero == null: return
	var texts: Array[String] = []
	for label in _labels(hero): texts.append(label.text)
	# Bureau C2 (08/12/2026) : le bloc « Prochain adversaire » dit domicile / extérieur / terrain neutre dans la ligne de
	# la date ; il n'écrit plus le nom du stade ni ne montre de photo (le rendu classique ci-dessous les vérifie toujours).
	var detail := hero.find_child("OfficeFixtureDate", true, false) as Label
	var neutral: bool = model.next.neutral
	var lieu := "terrain neutre" if neutral else ("domicile" if model.next.home.id == model.club.id else ("extérieur" if model.next.away.id == model.club.id else ""))
	# Demi-finale ou finale entre deux autres clubs (témoins de phase finale) : le Bureau C2 ne dit ni domicile ni extérieur
	# pour une rencontre où notre club ne joue pas ; il écrit la date, et jamais un faux lieu.
	var sans_lieu := lieu.is_empty() and detail != null and not detail.text.contains("domicile") and not detail.text.contains("extérieur") and detail.text.begins_with(str(model.next.date).substr(8, 2))
	_check(detail != null and detail.is_visible_in_tree() and (detail.text.ends_with(lieu) if not lieu.is_empty() else sans_lieu), "Current responsive office emits actual fixture location · " + (detail.text if detail != null else "absent") + " · " + str(root.size))
	if neutral:
		var stade := str(model.next.home.presentation.stadium)
		_check(not "\n".join(texts).contains(stade), "Neutral venue never claims the home stadium")

func _offices() -> void:
	for dimensions in [Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size = dimensions
		var finale_sans_nom: Dictionary = {}
		var neutre_sans_nom := false
		for model in fixtures.offices:
			app.model = model
			app._navigate("Bureau")
			for i in 5: await process_frame
			_current_office(model)
			# Exercise the retained classic renderer separately from the immersive route.
			var classic := VBoxContainer.new()
			root.add_child(classic)
			classic.size = Vector2(dimensions.x, 600)
			preload("res://ui/office_view.gd")._fixture(classic, app)
			for i in 5: await process_frame
			var texts: Array[String] = []
			for label in _labels(classic): texts.append(label.text)
			var text := "\n".join(texts)
			var neutral: bool = model.next.neutral
			var stadium: String = model.next.home.presentation.stadium
			if neutral:
				if model.next.get("venue") == "Stade des Deux Fleuves · Lyon":
					finale_sans_nom = model.next.duplicate(false)
					finale_sans_nom.erase("venue")
				elif not finale_sans_nom.is_empty() and model.next == finale_sans_nom:
					neutre_sans_nom = true
			_check(text.contains("Terrain neutre") if neutral else text.contains(stadium), "Office identifies actual venue for " + model.next.phase + " " + model.next.leagueId)
			if neutral:
				_check(not text.contains(stadium) and text.contains("Territoire du club"), "Neutral venue does not claim the home club stadium and identifies the photo")
			var found := false
			for art in classic.find_children("*", "Control", true, false):
				if art.get_meta("photo_kind", "") == "generated": found = true
			_check(found, "The base-game venue preview uses generated territory art")
			var client := Rect2(Vector2.ZERO, root.get_visible_rect().size)
			var affiche := classic.get_node_or_null("OfficeFixture")
			var contenu: VBoxContainer = affiche.get_meta("content") if affiche != null else null
			# La légende est juste au-dessus de l’action principale, même si son texte est altéré.
			var legende: Label = contenu.get_child(-2) as Label if contenu != null and contenu.get_child_count() >= 2 else null
			_check(legende != null, "La légende du stade est présente au-dessus de l’action principale")
			if legende != null:
				var texte_attendu: String = "Terrain neutre · enceinte générique\nTerritoire du club · " + str(model.club.presentation.get("city", "")) if neutral else stadium
				_check(legende.text == texte_attendu, "La légende de la photo conserve le texte du stade et du territoire")
				_check(legende.is_visible_in_tree() and client.encloses(legende.get_global_rect()) and legende.get_minimum_size().x <= legende.size.x + 1, "Venue caption remains visible at " + str(dimensions))
			classic.queue_free()
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var suffixe := "-nomme" if model.next.has("venue") else ""
				root.get_texture().get_image().save_png(OS.get_environment("CD_GODOT_DATA_DIR").path_join("office-%s-%s-%d%s.png" % [model.next.leagueId,model.next.phase,dimensions.x,suffixe]))
		_check(not finale_sans_nom.is_empty() and neutre_sans_nom, "La même finale neutre passe avec et sans nom à %s" % str(dimensions))

func _run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	var deadline := Time.get_ticks_msec() + 15000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	await _wait()
	if parcours == "office":
		await _offices()
	else:
		await _bench()
		_clocks()
	var pid: int = app.bridge.child_pid
	var stop_ms := Time.get_ticks_msec()
	app.bridge.stop()
	# Contrat d'arrêt du pont (engine_bridge.gd) : le moteur écrit d'abord la décision en attente (≈ 2,5 s après un gros
	# import), répond, puis sort seul ; le pont ne le tue qu'au bout de STOP_GRACE_MS. Même attente que la fermeture du jeu.
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() - stop_ms < NativeEngineBridge.STOP_GRACE_MS + 300: await process_frame
	var released_ms := Time.get_ticks_msec()
	# Le pont tue le moteur à l'échéance (20 s sans réponse, ou réponse + STOP_AFTER_REPLY_MS sans sortie) : parti seul = libéré avant elle.
	var left_alone: bool = released_ms < app.bridge._stop_deadline_ms
	print("Fermeture du moteur : %d ms (parti seul : %s)" % [released_ms - stop_ms, left_alone])
	# Sous Unix, interroger un enfant déjà récolté fait journaliser une ERREUR au moteur : on lit /proc.
	var worker_gone: bool = not DirAccess.dir_exists_absolute("/proc/%d" % pid) if OS.has_feature("linux") else not OS.is_process_running(pid)
	_check(app.bridge.child_pid <= 0 and worker_gone and left_alone, "Owned worker closes")
	print(JSON.stringify({"checks":checks,"failures":failures,"passed":failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)
