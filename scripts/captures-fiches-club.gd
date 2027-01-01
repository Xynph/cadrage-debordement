extends SceneTree
const Flow = preload("../tests/helpers/contextual_flow.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_FC_OUTPUT")
var textes := OS.get_environment("CD_FC_TEXTES")
var prises := 0

func _initialize() -> void: call_deferred("run")
func dire(ok: bool, m: String) -> void: print("FC-OK : " if ok else "FC-ALERTE : ", m)
func discret(ok: bool, m: String) -> void:
	if not ok: dire(false, m)
func settle(n := 10) -> void:
	for i in n: await process_frame
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 8 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)
func noeud(motif: String) -> Control:
	for n: Node in app.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null
func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
func relever(nom: String, racine: Node) -> void:
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).strip_edges().is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.7: dire(false, "%s %s petit « %s » %.1f" % [nom, root.size, c.text, reel])
		var style := c.get_theme_stylebox("normal")
		var large := c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x + (style.get_minimum_size().x if c is Button else 0.0)
		if large > c.size.x + 1.5: print("FC-COUPE [%s %s] %s « %s » %.0f > %.0f" % [nom, root.size, c.name, c.text, large, c.size.x])
func planche(nom: String, ouvrir: Callable, motif: String) -> void:
	for t: Vector2i in TAILLES:
		DisplayServer.window_set_size(t)
		root.size = t
		await settle(12)
		await ouvrir.call()
		await attendre()
		gabi()
		await settle(40)
		var page: Node = app.get_node_or_null(motif)
		if page == null: page = noeud(motif)
		dire(page != null, "%s %s" % [nom, t])
		if page != null: relever(nom, page)
		await create_timer(.4).timeout
		for passe in 2: RenderingServer.force_draw(false)
		if root.get_texture().get_image().save_jpg(sortie.path_join("beau3-%s-%d.jpg" % [nom, t.y]), .92) == OK: prises += 1
		if page is Window:
			if t.y == 720:
				var e := InputEventKey.new(); e.keycode = KEY_ESCAPE; e.pressed = true
				(page as Window).push_input(e)
			else: (page.find_child(str(page.name) + "Fermer", true, false) as Button).pressed.emit()
			await settle(6)
			dire(app.get_node_or_null(motif) == null, "%s %s : fermée" % [nom, t])
			dire(app.find_child("PetiteConfirmationVoile", false, false) == null, "voile levé")
func fiche(id: int, bouton: String) -> void:
	ClubSheet.open(app, id)
	await attendre()
	await settle(20)
	if bouton == "kit":
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true
		noeud("ClubSheetKit").gui_input.emit(e)
	else: (noeud(bouton) as Button).pressed.emit()
func importer(f: String) -> void:
	await Flow.command_wait(app, self, discret, "import", {"text": FileAccess.get_file_as_string(textes.path_join(f))})
	await attendre()
	await Flow.settle_club_meetings(app, self, discret)
	gabi()
func prete(id: String, tab: int) -> void:
	if noeud("ImmersivePlayerFull") == null:
		load("res://ui/immersive08/prets_page.gd").demander(app)
		await settle(4)
		await attendre()
		app.navigation_controller.open_entity({"kind": "player", "id": id})
		await attendre()
	app.management_ui.immersive_player_tab = tab
	app._render()
func emprunte(id: String) -> void:
	app.selected_player = id
	app.set_meta("immersive08_full_player", true)
	app.management_ui.immersive_player_tab = 3
	app._navigate("Effectif")
func conseil() -> void:
	var v := app.get_node_or_null("ConseilFenetreLettre")
	if v != null: v.free()
	app._navigate("Club")
	await attendre()
	(noeud("ConseilLettre") as Button).pressed.emit()
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	var infos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(textes.path_join("infos.json")))
	RenderingServer.render_loop_enabled = false
	await importer("juillet.txt")
	var autre := int(infos.accueil)
	await planche("comparer-juillet", fiche.bind(autre, "ClubSheetCompare"), "ClubSheetComparison")
	await planche("calendrier-juillet", fiche.bind(autre, "ClubSheetCalendar"), "ClubCalendarDialog")
	await planche("tenue", fiche.bind(autre, "kit"), "ClubKitDialog")
	await planche("conseil-avant-bilan", conseil, "ConseilFenetreLettre")
	app.get_node("ConseilFenetreLettre").free()
	if str(infos.emprunte) != "": await planche("emprunte-contrat", emprunte.bind(str(infos.emprunte)), "PlayerContractTerms")
	await importer("pret0.txt")
	await planche("prete-performances-debut", prete.bind(str(infos.prete), 2), "PlayerPretChez")
	await planche("prete-contrat-debut", prete.bind(str(infos.prete), 3), "PlayerPretContrat")
	await importer("pret1.txt")
	app._navigate("Bureau")
	await attendre()
	await planche("prete-performances-saison", prete.bind(str(infos.prete), 2), "PlayerPretChez")
	await planche("prete-contrat-saison", prete.bind(str(infos.prete), 3), "PlayerPretContrat")
	await planche("comparer-saison", fiche.bind(autre, "ClubSheetCompare"), "ClubSheetComparison")
	await planche("calendrier-saison", fiche.bind(autre, "ClubSheetCalendar"), "ClubCalendarDialog")
	await planche("conseil-avec-bilans", conseil, "ConseilFenetreLettre")
	app.get_node("ConseilFenetreLettre").free()
	print("FC : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
