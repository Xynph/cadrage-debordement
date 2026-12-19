extends SceneTree
## Courrier replié (19/12/2026) : les courriers « à savoir » derrière une seule ligne, carrière Monde world-champ.
## Contrôle : une seule ligne, rien de supprimé ni marqué lu, décisions en vue. Capture facultative des trois mises en
## page (CD_COURRIER_CAPTURE = dossier, avec --windowed). Imprime une ligne REPLIE {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id + " · " + app.last_error + " · " + str(app.model.get("meta", {}).get("calendarToday", "")))
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func reception() -> Variant: return app.Immersive.Reception

func run() -> void:
	var taille := OS.get_environment("CD_COURRIER_TAILLE")
	var parts := (taille if not taille.is_empty() else "2560x1440").split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	var jours := int(OS.get_environment("CD_COURRIER_JOURS")) if not OS.get_environment("CD_COURRIER_JOURS").is_empty() else 12
	for day in jours:
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): break
		else:
			await Flow.settle_mandatory_actions(app, self, check)
			await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	app._reset_reception()
	app._navigate("Réception", false)
	await settle()
	await replis()
	finish()

func messages() -> Array: return reception()._messages(app)

func lignes() -> Array:
	return app.root_content.find_children("*", "Button", true, false).filter(func(node: Button): return node.has_meta("message_id") and node.is_visible_in_tree())

func piles() -> Array:
	return app.root_content.find_children("InboxInfosPile*", "Button", true, false).filter(func(node: Button): return node.is_visible_in_tree() and node.has_meta("pile_cle"))

func ouvert_id() -> String: return str(reception()._state(app).selected)

func ids_visibles() -> Array:
	return lignes().map(func(node: Button): return str(node.get_meta("message_id")))

func rafraichir(variante: String) -> void:
	OS.set_environment("CD_COURRIER_REPLIE", variante)
	var state: Dictionary = reception()._state(app)
	state.infos_ouvertes = {}
	state.folder = 0
	state.category = "Tous"
	state.activity_filter = "all"
	app._render()
	await settle(10)

## États de la boîte pour les captures : on ne garde que `decisions` courriers à décider et `infos` informations du club
## dans l'état affiché (le moteur n'est pas touché). -1 : tout garder.
func reduire(decisions: int, infos: int) -> void:
	var boite: Array = app.model.clubLife.clubMail.mails
	var gardees := 0
	var gardes_infos := 0
	var restant: Array = []
	for mail: Dictionary in boite:
		if str(mail.get("classe", "")) == "decision":
			gardees += 1
			if decisions >= 0 and gardees > decisions: mail.status = "classe"; mail.classe = "savoir"; mail.reponses = []
			else: restant.append(mail); continue
		if str(mail.get("classe", "")) != "decision" or decisions >= 0 and gardees > decisions:
			gardes_infos += 1
			if infos >= 0 and gardes_infos > infos: continue
		restant.append(mail)
	app.model.clubLife.clubMail.mails = restant
	if decisions == 0:
		for invitation: Dictionary in app.model.get("clubLife", {}).get("press", {}).get("invitations", []):
			if invitation.get("status") == "pending": invitation.status = "expired"
		for notice: Dictionary in app.model.get("calendarMail", []):
			if notice.get("status") == "pending": notice.status = "expired"

func replis() -> void:
	var Reading: Script = load("res://ui/immersive08/reception_reading.gd")
	var tous := messages()
	var savoir := tous.filter(func(message: Dictionary): return Reading.status(message, app.model).key == "info")
	var ids_savoir := savoir.map(func(message: Dictionary): return str(message.id))
	print("COURRIER total=", tous.size(), " savoir=", savoir.size(), " decisions=", tous.size() - savoir.size())
	check(savoir.size() >= 3, "Assez de courrier à savoir pour replier (%d)" % savoir.size())
	var lus_avant: Variant = reception()._state(app).marks.duplicate(true)
	# A : groupes repliables par catégorie.
	await rafraichir("A")
	var groupes := piles()
	check(groupes.size() >= 2, "A : une ligne-groupe par catégorie (%d)" % groupes.size())
	check(not ids_visibles().any(func(id: String): return id in ids_savoir and id != ouvert_id()), "A : aucune information en ligne tant que repliée")
	await capture("A-plein")
	var defilement := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
	if defilement != null and not groupes.is_empty():
		defilement.scroll_vertical = maxi(0, int(groupes[0].position.y) - 300)
		await capture("A-plein-defile")
	var avant := ids_visibles().size()
	groupes[0].pressed.emit()
	await settle(10)
	check(ids_visibles().size() > avant, "A : un groupe ouvert rend ses informations")
	await capture("A-groupe-ouvert")
	# B : onglets « À décider » / « À savoir ».
	await rafraichir("B")
	check(not ids_visibles().any(func(id: String): return id in ids_savoir and id != ouvert_id()), "B : « À décider » sans information")
	check(piles().is_empty(), "B : pas de ligne-groupe")
	var onglet := app.root_content.find_child("InboxActivity_info", true, false) as Button
	check(onglet != null and onglet.text.begins_with("À savoir"), "B : onglet « À savoir »")
	check(app.root_content.find_child("InboxFolder0", true, false).text.begins_with("À décider"), "B : onglet « À décider »")
	await capture("B-plein")
	if onglet != null:
		onglet.pressed.emit()
		await settle(10)
		check(ids_visibles().any(func(id: String): return id in ids_savoir), "B : « À savoir » montre les informations")
		await capture("B-a-savoir")
	# C : liste unique, informations en lignes courtes en fin de liste.
	await rafraichir("C")
	var ordre := ids_visibles()
	var premiere_info := ordre.find_custom(func(id: String): return id in ids_savoir)
	check(premiere_info > 0 and not ordre.slice(0, premiere_info).any(func(id: String): return id in ids_savoir), "C : décisions d'abord, informations ensuite")
	await capture("C-plein")
	if defilement != null:
		var liste := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
		if liste != null: liste.scroll_vertical = 100000
		await capture("C-plein-fin")
	check(reception()._state(app).marks == lus_avant, "Rien n'est marqué lu")
	check(messages().size() == tous.size(), "Rien n'est supprimé")
	# États normal et vide, pour chaque variante.
	var copie: Dictionary = app.model.clubLife.duplicate(true)
	for etat: Array in [["normal", 3, 8], ["vide", 0, 8]]:
		app.model.clubLife = copie.duplicate(true)
		reduire(int(etat[1]), int(etat[2]))
		for variante: String in ["A", "B", "C"]:
			await rafraichir(variante)
			await capture("%s-%s" % [variante, etat[0]])
	app.model.clubLife = copie
	OS.set_environment("CD_COURRIER_REPLIE", "")

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_COURRIER_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await settle(15)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func finish() -> void:
	print("REPLIE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
