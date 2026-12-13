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
	root.size = Vector2i(2560, 1440)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	var today := str(app.model.meta.calendarToday)
	var squad: Array = app.model.squad
	# Un joueur au poste le plus fourni de l'effectif (des remplaçants à montrer).
	var counts := {}
	for p: Dictionary in squad: counts[str(p.pos)] = int(counts.get(str(p.pos), 0)) + 1
	var hurt: Dictionary = {}
	var best := 0
	for p: Dictionary in squad:
		if int(counts[str(p.pos)]) > best: best = int(counts[str(p.pos)]); hurt = p
	var writer: Dictionary = {}
	for p: Dictionary in squad:
		if str(p.id) != str(hurt.id) and float(p.get("injury", 0)) <= 0.0: writer = p; break
	hurt.injury = 3
	hurt.injuryType = "ischios"
	hurt.injuryCause = "match"
	var medical := {"id":"mail-991001", "type":"blessure", "categorie":"infirmerie", "date":today, "expediteur":"Le médecin du club",
		"sujet":str(hurt.name) + " : Lésion des ischio-jambiers", "status":"nouveau", "ecran":"infirmerie", "arret":false, "joueur":str(hurt.id),
		"corps":"Coach, mauvaise nouvelle pour " + str(hurt.name) + ". Il est indisponible 3 semaines.", "reponses":[]}
	var own := {"id":"mail-991002", "type":"moral", "categorie":"vestiaire", "date":today, "expediteur":str(writer.name),
		"sujet":"Un mot du vestiaire", "status":"info", "ecran":"Bureau", "arret":false, "joueur":str(writer.id),
		"corps":"Coach, le groupe va bien.", "reponses":[]}
	if not app.model.clubLife.has("clubMail") or not app.model.clubLife.clubMail is Dictionary: app.model.clubLife.clubMail = {"mails":[], "reponses":{}}
	var box: Dictionary = app.model.clubLife.clubMail
	box.mails = [medical, own] + (box.get("mails", []) as Array)
	for size: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = size
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
		var tag := " · %dx%d" % [size.x, size.y]
		await open_mail("mail-991001")
		# 1) En-tête : visage de l'expéditeur, pastille de famille.
		var face := node("InboxSenderFace")
		var doctor := medical_staff()
		check(face != null, "Visage de l'expéditeur dans l'en-tête" + tag)
		if face != null and not doctor.is_empty(): check(str(face.get_meta("person_id", "")) == str(doctor.get("id", "")), "Le médecin du club : son visage (%s)%s" % [str(doctor.get("name", "")), tag])
		var pill := node("InboxFamilyPill")
		check(pill != null and Color(pill.get_meta("couleur", Color.BLACK)) == Messages.couleur("Médical"), "Pastille de famille « MÉDICAL » dans sa couleur" + tag)
		# 2) Objet en Anton.
		var title := node("InboxTitle") as Label
		check(title != null and title.get_theme_font("font") == Charte.TITRE_FICHE, "Objet en Anton" + tag)
		# 3) Bandeau du joueur dans la lettre.
		var banner := node("InboxPlayerBanner")
		check(banner != null and inside(banner, "InboxLetter") and str(banner.get_meta("player_id", "")) == str(hurt.id), "Bandeau du joueur concerné dans la lettre" + tag)
		check(node("InboxPlayerFace") != null and node("InboxPlayerNote") != null, "Bandeau : visage et note" + tag)
		check(node("InboxPlayerFlag") != null, "Bandeau : drapeau du joueur" + tag)
		var role := node("InboxPlayerRole") as Label
		check(role != null and role.text.contains(str(hurt.pos)), "Bandeau : poste du joueur" + tag)
		var names: Array = app.root_content.find_children("InboxConcernedName", "", true, false)
		check(names.size() == 1 and inside(names[0], "InboxPlayerBanner") and (names[0] is Button) and (names[0] as Button).text == str(hurt.name), "Nom du joueur une seule fois, en lien, dans le bandeau" + tag)
		var avail := node("InboxConcernedAvailability") as Label
		var injury := ClubMail.injury_label(app.model, hurt)
		check(avail != null and inside(avail, "InboxPlayerBanner") and avail.text.contains(injury), "Fait « blessure » : " + injury + tag)
		var avail_pill := node("InboxConcernedAvailabilityPastille")
		check(avail_pill != null and Color(avail_pill.get_meta("couleur", Color.BLACK)) == Charte.PERTE, "Blessure en rouge (perte)" + tag)
		var duree := node("InboxFactDuree") as Label
		check(duree != null and duree.text == "3 semaines", "Fait « durée » : 3 semaines" + tag)
		var retour := node("InboxFactRetour") as Label
		check(retour != null and retour.text.begins_with("Retour ≈ "), "Fait « retour »" + tag)
		for fact: Node in banner.find_children("Inbox*", "Label", true, false) if banner != null else []:
			var label := fact as Label
			if str(label.name) in ["InboxConcernedAvailability", "InboxFactDuree", "InboxFactRetour", "InboxFactAbsent"]:
				check(label.get_minimum_size().x <= label.size.x + 1.0 and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "Pastille sans coupure : " + label.text + tag)
				check(banner.get_global_rect().grow(1).encloses(label.get_global_rect()), "Pastille dans le bandeau : " + label.text + tag)
		# 4) À son poste.
		var row := node("InboxSamePosition")
		check(row != null and inside(row, "InboxLetter"), "« À SON POSTE » sous le texte" + tag)
		var mates: Array = [] if row == null else row.get_children().filter(func(n: Node) -> bool: return n is Button)
		check(not mates.is_empty(), "Au moins un joueur à son poste" + tag)
		var last := INF
		var dernier_nom := ""
		for mate: Button in mates:
			var p: Dictionary = {}
			for s: Dictionary in squad:
				if str(s.id) == str(mate.get_meta("player_id", "")): p = s
			check(not p.is_empty() and str(p.pos) == str(hurt.pos) and str(p.id) != str(hurt.id) and float(p.get("injury", 0)) <= 0.0, "À son poste : même poste, disponible" + tag)
			# Tri sur la lettre affichée, puis sur le nom (jamais sur la note exacte du moteur).
			var rang := Notation.rang_lettre(Notation.resume(app.model, p, true).niveau_note)
			check(rang < last or (rang == last and str(p.name) >= dernier_nom), "À son poste : de la meilleure lettre à la moins bonne, puis par nom" + tag)
			last = rang
			dernier_nom = str(p.name)
			check(mate.find_child("InboxSamePositionNote", true, false) != null, "À son poste : note" + tag)
		shot("lettre-blessure-%dx%d" % [size.x, size.y])
	# Joueur qui écrit lui-même, apte : son visage en en-tête, état « Apte », pas de « À SON POSTE ».
	root.size = Vector2i(2560, 1440)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await open_mail("mail-991002")
	var face2 := node("InboxSenderFace")
	check(face2 != null and str(face2.get_meta("person_id", "")) == str(writer.id), "Joueur qui écrit : son visage en en-tête")
	var avail2 := node("InboxConcernedAvailability") as Label
	check(avail2 != null and (avail2.text == "Apte" or avail2.text.begins_with("Incertain")), "Joueur apte : son état")
	check(node("InboxSamePosition") == null, "Joueur apte : pas de « À SON POSTE »")
	shot("lettre-joueur-2560x1440")
	print("LETTREA " + JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
