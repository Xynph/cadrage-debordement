extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty(): quit(2); return
	call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for i in 8: await process_frame
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	var until := Time.get_ticks_msec() + 45000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Commande native " + id + " · " + str(app.last_error))
	await settle()
func capture(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("CD_STAFF_CAPTURES").path_join(id + ".png")) == OK, "Capture " + id)
func contains_text(node: Node, needle: String) -> bool:
	if node is Label and node.text.contains(needle): return true
	for child in node.get_children():
		if contains_text(child, needle): return true
	return false
func menu_geometry() -> void:
	for button in app.root_content.find_children("*", "Button", true, false):
		if button.text == "MENU & SAUVEGARDES": check(button.get_global_rect().end.y <= app.size.y + 1, "Menu principal dans la fenêtre avec nouveaux écrans")
func click(button: BaseButton) -> bool:
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	var viewport := button.get_viewport()
	var point := button.get_global_transform() * (button.size * .5)
	if viewport != root and viewport is Window and viewport.is_embedded():
		point += Vector2(viewport.position)
		viewport = root
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	viewport.push_input(move, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		viewport.push_input(event, true)
		await settle()
	return true

func training_option(id: String, step: int, decision: Dictionary) -> bool:
	var compact := app.body.find_child(id, true, false) as OptionButton
	if compact != null: return compact.is_visible_in_tree() and not compact.disabled
	if not await click(app.body.find_child("TrainingStep" + str(step), true, false) as Button): return false
	if not await click(app.body.find_child("TrainingEditSelected", true, false) as Button): return false
	var dialog := app.find_child("TrainingChoices", true, false) as AcceptDialog
	if dialog == null or not dialog.visible: return false
	var option := dialog.find_child(id + "_" + str(decision.get("selected")), true, false) as Button
	var available := option != null and option.is_visible_in_tree() and not option.disabled
	await click(dialog.get_ok_button())
	return available

func run() -> void:
	root.size = Vector2i(1440, 900)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	await command("snapshot")
	await command("new_career", {"mode":"common", "club":1})
	await ContextualFlow.settle_club_meetings(app, self, check)
	var pack := OS.get_environment("CD_STAFF_PACK_QA")
	if not pack.is_empty():
		await command("pack_inspect", {"path":pack})
		var preview: Dictionary = app.model.packs.preview
		check(preview.counts.get("staff", 0) >= 400 and preview.counts.get("staffOfficial", 0) >= 300, "Aperçu du vrai pack staff")
		await command("pack_install", {"path":pack, "digest":preview.digest})
		await command("pack_select", {"id":preview.id, "scope":"career"})
		var decoded := 0
		for team: Dictionary in app.model.staff.teams:
			for person: Dictionary in team.members:
				if str(person.get("portraitPath", "")).is_empty(): continue
				var photo := Image.new()
				check(photo.load(person.portraitPath) == OK, "Portrait staff réellement décodable " + str(person.id))
				decoded += 1
		check(decoded == int(preview.counts.staffOfficial), "Tous les portraits officiels du staff reçus")
	await command("export")
	var before: String = app.model.meta.exportText
	var file: String = str(app.model.meta.dataDir).path_join("donnees.json")
	var bytes := FileAccess.get_file_as_bytes(file)
	for size in [Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		root.size = size; await settle()
		app._navigate("Staff"); await settle(); menu_geometry()
		check(app.body.find_child("CarnetStaff", true, false) != null, "Écran staff natif")
		var choice: OptionButton = app.body.find_child("StaffClub", true, false)
		check(choice != null and choice.item_count == 30, "Les trente staffs sont consultables")
		for club_id in [0, 1, 27, 29]:
			choice = app.body.find_child("StaffClub", true, false)
			choice.select(club_id); choice.item_selected.emit(club_id); await settle()
			check(app.selected_staff_club == club_id, "Choix réel du staff " + str(club_id))
			var expected: int = app.model.staff.teams[club_id].members.size()
			check(expected > 0 and app.body.find_child("StaffCount", true, false).text.begins_with("%d / %d" % [expected, expected]), "Tous les membres documentés apparaissent sans recherche")
			if club_id == 1 and not pack.is_empty():
				check(not app.body.find_children("*", "TextureRect", true, false).is_empty(), "Photographies du vrai staff affichées")
				await capture("staff-portraits-" + str(size.x))
		await capture("staff-" + str(size.x))
		app._navigate("Formation"); await settle(); menu_geometry()
		check(app.body.find_child("CarnetDevelopment", true, false) != null or app.body.find_child("ImmersiveAcademy", true, false) != null, "Écran formation natif")
		# Le centre n'a plus un effectif fixe de quinze : l'écran doit afficher le nombre réel d'espoirs du modèle.
		var academy_count: int = app.model.decisions.development.academy.size()
		check(academy_count > 0 and contains_text(app.body, str(academy_count)), "Espoirs réels au centre de simulation (%d)" % academy_count)
		await capture("formation-" + str(size.x))
		app._navigate("Préparation"); await settle()
		check(await click(app.body.find_child("PreparationTabConsignes", true, false) as Button), "Ouvrir les consignes")
		var tactic_lists := {}
		for button: Button in app.body.find_children("*", "Button", true, false):
			if not button.is_visible_in_tree() or not button.has_meta("tactic_id"): continue
			var ancestor: Node = button.get_parent()
			while ancestor != null and not ancestor is ScrollContainer: ancestor = ancestor.get_parent()
			if ancestor is ScrollContainer: tactic_lists[ancestor.get_instance_id()] = ancestor
		check(tactic_lists.size() == 2, "Deux cahiers tactiques contiennent les vrais choix")
		for scroll: ScrollContainer in tactic_lists.values():
			check(scroll.size.y >= 150 and scroll.get_global_rect().intersects(app.body_scroll.get_global_rect()), "Choix tactiques lisibles dans leur zone de défilement")
		check(await click(app.body.find_child("PreparationTabDossier", true, false) as Button), "Revenir au dossier")
		var dossier: Button = app.body.find_child("OpenOppositionDossier", true, false)
		check(dossier != null and not dossier.disabled, "Accès au dossier adverse")
		if not await click(dossier): quit(1); return
		var dialog: AcceptDialog = null
		var advice_page: Control = app.find_child("PreparationAdvice", true, false)
		check(advice_page != null and advice_page.is_visible_in_tree() and contains_text(app.body, "JOUEURS PRESSENTIS"), "Vrai dossier avec menaces et limites, en sous-page")
		if advice_page == null or not advice_page.is_visible_in_tree(): quit(1); return
		await capture("dossier-" + str(size.x))
		check(await click(app.body.find_child("PreparationSubBack", true, false) as Button), "Retour au dossier adverse")
		check(await click(app.body.find_child("PreparationTabEntrainement", true, false) as Button), "Ouvrir l’entraînement")
		check(await training_option("CollectiveFocus", 1, app.model.decisions.training.collective), "Préparation spécifique disponible")
		check(await training_option("OpponentLevel", 9, app.model.decisions.difficulty), "Choix du comportement adverse")
		app._navigate("Recrutement"); await settle()
		var needs: Button = app.body.find_child("OpenScoutMission", true, false)
		check(needs != null, "Besoins et missions accessibles (« Lancer une mission »)")
		needs.pressed.emit(); await settle()
		# Accord de Léo via le directeur, 30/11 : la sous-page « Missions et besoins » (RecrutementSubpage_missions, CreateScoutMission)
		# est supprimée ; « Lancer une mission » ouvre la Recherche ciblée (RechercheCibleeFenetre, action RechercheLancer), toujours
		# sans fenêtre d'ancien style (RecruitmentNeeds absente).
		dialog = app.find_child("RecruitmentNeeds", true, false)
		var recherche_staff := app.find_child("RechercheCibleeFenetre", true, false) as Control
		check(dialog == null and recherche_staff != null and recherche_staff.is_visible_in_tree() and app.find_child("RecrutementSubpage_missions", true, false) == null and app.find_child("RechercheLancer", true, false) != null, "Missions et besoins réels dans le carnet")
		app._clear_dialogs(); await settle()
	await command("export")
	check(app.model.meta.exportText == before and bytes == FileAccess.get_file_as_bytes(file), "Navigation des quatre nouveaux parcours sans mutation état/RNG/disque")
	app._navigate("Staff"); await settle()
	var delegated: CheckBox = app.body.find_child("DelegateLineup", true, false)
	check(delegated != null and not delegated.disabled, "Délégation sélection active")
	delegated.button_pressed = true; await settle()
	while app.waiting: await process_frame
	check(app.model.decisions.delegation.lineup, "Contrôle UI réellement transmis au moteur")
	app._navigate("Formation"); await settle()
	var promotion_scope: Node = app.body
	# Formation (DA du 20/11/2026) : « Promouvoir » est dans la bande de décision du jeune choisi, sans fenêtre.
	var promote: Button
	if promotion_scope != null:
		for button: Button in promotion_scope.find_children("*", "Button", true, false):
			if button.has_meta("promote_id"): promote = button; break
	check(promote != null and not promote.disabled, "Promotion disponible au centre")
	var old_count: int = app.model.squad.size()
	var old_wage: float = app.model.finance.wage
	if not await click(promote): quit(1); return
	var confirmation := app.body.find_child("AcademyPromoteConfirmOk", true, false) as Button
	var fenetre_ouverte := app.get_children().any(func(child: Node): return child is ConfirmationDialog and child.visible)
	check(confirmation != null and not fenetre_ouverte, "Promotion exige une confirmation du salaire, en place et sans fenêtre")
	if confirmation != null: await click(confirmation)
	await settle()
	while app.waiting: await process_frame
	check(app.model.squad.size() == old_count + 1 and app.model.finance.wage == old_wage + 2000, "Promotion UI : identité, groupe et salaire effectifs")
	await capture("formation-promue")
	await command("auto_lineup")
	if not app.model.selection.valid: await command("promote_cover", {"confirmed":true})
	# Calendrier quotidien : le coup d'envoi n'est ouvert que le jour du match, après les rendez-vous du club.
	if not await ContextualFlow.prepare_match_day(app, self, check): quit(1); return
	await command("begin_match"); await ContextualFlow.skip_talk(app, self, "pre", check)
	await command("delegate")
	var previous_week: int = app.model.get("meta", {}).get("week", -1)
	await command("finish_round"); await ContextualFlow.finish_match_week(app, self, check, previous_week)
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(app.model.decisions.report is Dictionary and not app.model.decisions.report.notes.is_empty(), "Rapport réel conservé après validation")
	# Le bilan « tes choix, les faits » vit dans le carnet latéral de l'écran Match compact. Depuis l'avant-match en tableau de bord
	# (fenêtre ≥ 1280×720, #880), ce carnet est masqué : on lit donc le bilan à la taille compacte.
	root.size = Vector2i(1100, 700); await settle()
	app._navigate("Match"); await settle()
	check(contains_text(app.match_screen.side, "Dernière rencontre"), "Bilan du dernier match accessible après validation")
	for note in app.model.decisions.report.notes:
		check(contains_text(app.match_screen.side, str(note)), "Observation réelle visible après validation")
	await capture("bilan-apres-validation")
	var output := {"checks":checks, "failures":failures, "privatePack":not pack.is_empty()}
	var report := FileAccess.open(OS.get_environment("CD_STAFF_CAPTURES").path_join("report.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(output, "  ")); report.close()
	app.closing = true; app.timer.stop(); app.bridge.stop()
	var deadline := Time.get_ticks_msec() + 5000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < deadline: await process_frame
	check(app.bridge.child_pid <= 0, "Moteur de réception arrêté sans orphelin")
	app.queue_free(); await settle()
	print("STAFF/DÉCISIONS : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)
