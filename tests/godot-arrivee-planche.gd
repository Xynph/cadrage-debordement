extends SceneTree
## Réception, direction A (choix de Léo du 05/12/2026), lot « haut de la lettre », carrière Monde world-champ :
## 1) en-tête : visage de l'expéditeur (staff identifié ou joueur qui écrit) et pastille de sa famille dans sa couleur ;
## 2) objet en Anton ;
## 3) dans la lettre, bandeau du joueur concerné (visage, poste, note, nom en lien) et faits en pastilles colorées
##    (blessure, durée, retour) ; la rangée « Concerné » du pied ne le répète pas ;
## 4) sous le texte, « À SON POSTE » : joueurs disponibles au même poste, du mieux noté au moins bien noté.
## Imprime une ligne LETTREA {checks, failures}. Captures : CD_RECEPTION_CAPTURE=<dossier> (affichage réel).
const Flow = preload("helpers/contextual_flow.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_RECEPTION_CAPTURE")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func open_mail(id: String) -> void:
	app._reset_reception(id)
	app._navigate("Réception", false)
	await settle(8)
	app._render()
	await settle(8)

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join(name + ".png")) == OK, "Capture " + name)

func inside(child: Node, parent_name: String) -> bool:
	var n := child
	while n != null:
		if str(n.name) == parent_name: return true
		n = n.get_parent()
	return false

func medical_staff() -> Dictionary:
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		if str(team.get("id", "")) != str(app.model.club.id): continue
		for member: Dictionary in team.get("members", []):
			var role := str(member.get("role", "")).to_lower()
			for token in ["medical", "médical", "médec", "medec", "kiné", "kine", "physio", "doctor"]:
				if token in role: return member
	return {}

func run() -> void:
	capture_dir = OS.get_environment("CD_RECEPTION_CAPTURE")
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 29, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	for n in 2:
		await command("advance_day", {"fromDate": str(app.model.meta.calendarToday)})
		await Flow.settle_club_meetings(app, self, check)
	var vus: Array[String] = []
	for m: Dictionary in app.model.clubLife.clubMail.mails:
		if str(m.type) in ["arrivee_club", "arrivee_effectif", "arrivee_vestiaire", "arrivee_promesse"]: vus.append(str(m.id) + "|" + str(m.type))
	print("ARRIVEE ", vus)
	var joueur: Dictionary = app.model.squad[3]
	var lot: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_LOT")).replace("JOUEURX", str(joueur.name)))
	for m: Dictionary in lot:
		m.date = str(app.model.meta.calendarToday)
		if str(m.type) in ["blessure", "commotion", "temps_de_jeu", "offre_transfert", "anniversaire", "cap_joueur"]: m.joueur = str(joueur.id)
		if str(m.type) == "temps_de_jeu": m.expediteur = str(joueur.name)
	app.model.clubLife.clubMail.mails = lot + (app.model.clubLife.clubMail.mails as Array)
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		DisplayServer.window_set_size(size)
		for cle in vus: 
			await open_mail(cle.get_slice("|", 0))
			await shot("%d-%s" % [size.y, cle.get_slice("|", 1)])
		var k := 0
		for m: Dictionary in lot:
			await open_mail(str(m.id))
			await shot("%d-%02d-%s" % [size.y, k, str(m.type)])
			k += 1
	print("PLANCHE ", checks, " ", failures)
	quit(0)
