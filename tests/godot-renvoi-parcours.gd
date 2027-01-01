extends SceneTree
## Manager renvoyé dans le vrai jeu (tests/godot-renvoi-parcours.cjs) : lettres du conseil, vie sans club, nouveau poste.
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_RENVOI_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control:
	for n: Node in app.find_children(id, "Control", true, false):
		if (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

func attendre() -> void:
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	await settle(10)

func commande(id: String, payload: Dictionary) -> void:
	check(app._command(id, payload), "Commande acceptée : " + id)
	await attendre()
	check(app.bridge.last_response_ok, "%s : %s" % [id, app.last_error])

func taille(v: Vector2i) -> void:
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.4).timeout
	await settle(12)

func image(nom: String, v: Vector2i) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(captures.path_join("%s-%dx%d.png" % [nom, v.x, v.y])) == OK, "Capture " + nom)

func degager() -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.queue_free()
	await settle(4)

func textes(racine: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in racine.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree(): continue
		if n is Label: out.append((n as Label).text)
		elif n is Button: out.append((n as Button).text)
		elif n is RichTextLabel: out.append((n as RichTextLabel).get_parsed_text())
	return out

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func courrier(type: String) -> Dictionary:
	for mail: Dictionary in app.model.clubLife.clubMail.mails:
		if str(mail.get("type", "")) == type: return mail
	return {}

## Chaque chargement laisse une copie de sécurité dans le profil d'essai ; leur quota (8) n'est pas le sujet.
func vider_copies() -> void:
	var copies := OS.get_environment("CD_GODOT_DATA_DIR").path_join("PrototypeGodot/Copies-securite")
	for copie: String in DirAccess.get_directories_at(copies):
		var dossier := copies.path_join(copie)
		for nom: String in DirAccess.get_files_at(dossier): DirAccess.remove_absolute(dossier.path_join(nom))
		DirAccess.remove_absolute(dossier)

func charger(moment: String) -> void:
	vider_copies()
	await commande("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RENVOI_MOMENTS").path_join(moment + ".json"))})
	await degager()

func aller(route: String) -> void:
	app._navigate(route, false)
	await settle(10)
	app._render()
	await settle(12)
	await degager()

## La lettre ouverte en Réception, entière, aux trois tailles, avec ses réponses.
func lettre(type: String, nom: String, reponses: Array) -> void:
	var mail := courrier(type)
	check(not mail.is_empty(), nom + " : lettre reçue")
	if mail.is_empty(): return
	for v: Vector2i in TAILLES:
		await taille(v)
		app._reset_reception(str(mail.id))
		await aller("Réception")
		var bloc := found("InboxLetter")
		check(bloc != null, "%s %d : lettre affichée" % [nom, v.x])
		if bloc == null: continue
		check(textes(bloc).any(func(t: String): return t.begins_with(str(mail.corps).left(20))), "%s %d : la bonne lettre" % [nom, v.x])
		check(coupes(bloc).is_empty(), "%s %d : rien de coupé %s" % [nom, v.x, coupes(bloc)])
		for id: String in reponses:
			var tuile := found("InboxClubMailReply_" + id) as Button
			check(tuile != null and not tuile.disabled, "%s %d : réponse %s au clic" % [nom, v.x, id])
			if tuile != null: check(coupes(tuile).is_empty(), "%s %d : réponse %s entière %s" % [nom, v.x, id, coupes(tuile)])
		await image("renvoi-" + nom, v)

func ecran(route: String, nom: String) -> void:
	for v: Vector2i in TAILLES:
		await taille(v)
		await aller(route)
		check(app.route == route, "%s %d : écran ouvert (%s)" % [nom, v.x, app.route])
		await image("renvoi-" + nom, v)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	if is_instance_valid(app.coach) and app.coach.profile != null: app.coach.profile.data.enabled = false
	var Regle = load("res://ui/regle_courrier.gd")
	# Mi-saison : la lettre du conseil est vue comme un avertissement, dans tous les rythmes.
	await charger("mi-saison")
	app.user_preferences.data["continue_rythme"] = "express"
	await aller("Bureau")
	check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")) == "renvoi_mi_saison"), "Express : la lettre de la mi-saison retient « Continuer »")
	await lettre("renvoi_mi_saison", "mi-saison", [])
	# Zone de relégation, une place de retard : sa propre lettre, qui retient elle aussi « Continuer ».
	await charger("zone")
	await aller("Bureau")
	check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")) == "renvoi_zone"), "Express : la lettre de la zone de relégation retient « Continuer »")
	await lettre("renvoi_zone", "zone-relegation", [])
	# Cinq journées avant la fin : le président dit ce que le conseil fera, et la lettre retient « Continuer ».
	await charger("annonce")
	await aller("Bureau")
	check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")) == "renvoi_fin_saison"), "Express : la lettre d'avant la fin retient « Continuer »")
	await lettre("renvoi_fin_saison", "avant-la-fin", [])
	# Sursis de remontée à l'échéance de l'ultimatum : sa lettre retient aussi « Continuer ».
	await charger("sursis")
	await aller("Bureau")
	check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")) == "renvoi_remontee"), "Express : la lettre du sursis retient « Continuer »")
	await lettre("renvoi_remontee", "sursis", ["compris"])
	# Express : l'avertissement non lu retient « Continuer » et s'ouvre, sans que le temps avance.
	await charger("avertissement")
	app.user_preferences.data["continue_rythme"] = "express"
	await aller("Bureau")
	var jour := str(app.model.meta.calendarToday)
	var types: Array = Regle.non_lus(app).map(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")))
	check(Regle.rythme(app) == "express" and types.has("renvoi_avertissement"), "Express : l'avertissement non lu retient « Continuer » (%s)" % [types])
	check(Regle.ouvrir_plus_ancien(app), "Express : une lettre à ouvrir")
	await attendre()
	check(app.route == "Réception" and str(app.model.meta.calendarToday) == jour, "Express : la Réception s'ouvre, le temps n'avance pas (%s)" % app.route)
	await lettre("renvoi_avertissement", "avertissement", [])
	types = Regle.non_lus(app).map(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")))
	check(not types.has("renvoi_avertissement"), "Express : une fois lu, il ne retient plus rien")
	await charger("ultimatum")
	await lettre("renvoi_ultimatum", "ultimatum", ["engager", "temps"])
	# Renvoyé : lettre, vie sans club.
	await charger("renvoi")
	check(str(app.model.clubLife.renvoiManager.etape) == "sans_club", "Sans club")
	await lettre("renvoi_conseil", "lettre", [])
	await ecran("Carrière", "carriere")
	await ecran("Calendrier", "calendrier")
	check(found("AgendaSansClub") != null and found("AgendaPostesOuverts") != null, "Calendrier sans club : la page le dit et mène aux postes ouverts")
	# Renvoyé après la dernière journée : sa lettre retient « Continuer », l'été se passe sans club, les postes sont ouverts.
	await charger("fin-saison")
	check(str(app.model.meta.phase) == "ended" and str(app.model.clubLife.renvoiManager.etape) == "sans_club", "Fin de saison : sans club")
	await aller("Bureau")
	check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.get("club_mail", {}).get("type", "")) == "renvoi_saison"), "Fin de saison : la lettre du conseil retient « Continuer »")
	await lettre("renvoi_saison", "fin-saison", [])
	await ecran("Carrière", "fin-saison-carriere")
	check(bool(app.model.clubLife.managerCareer.window), "Fin de saison : candidatures ouvertes")
	await ecran("Calendrier", "fin-saison-calendrier")
	await charger("poste-ete")
	await ecran("Carrière", "fin-saison-poste")
	# Lettre d'un club, un lundi : le texte dit « aujourd'hui », et le poste est pris au clic.
	await charger("poste")
	await lettre("renvoi_poste", "poste", ["prendre_poste", "decliner"])
	var mail := courrier("renvoi_poste")
	check(bool(app.model.clubLife.renvoiManager.get("immediat", false)), "Un lundi : prise de poste immédiate")
	var tuile_poste := found("InboxClubMailReply_prendre_poste")
	check(tuile_poste != null and textes(tuile_poste).has("Prise de poste aujourd’hui"), "« Prendre le poste » : le jour est écrit sur le bouton")
	var page := found("InboxDetail")
	check(page == null or not textes(page).any(func(t: String): return t.to_lower().contains("lundi")), "Lettre du lundi : « lundi » n'est écrit nulle part")
	await ecran("Calendrier", "calendrier-lettre")
	# Fenêtre « Prise de poste » d'une candidature (Carrière › Mobilité).
	var mc: Dictionary = app.model.clubLife.managerCareer
	for v: Vector2i in TAILLES:
		await taille(v)
		await aller("Carrière")
		load("res://ui/manager_career_view.gd")._confirm(app, mc.context, {"id": "essai", "clubId": int(mail.club)})
		await settle(12)
		var tuile := found("CareerOfferSaison")
		check(tuile != null and (textes(tuile) + ([(tuile as Label).text] if tuile is Label else [])).any(func(t: String): return t.to_upper().contains("AUJOURD")), "Prise de poste %d : « Aujourd'hui »" % v.x)
		await image("renvoi-fenetre", v)
	await taille(Vector2i(1920, 1080))
	app._reset_reception(str(mail.id))
	await aller("Réception")
	var prendre := found("InboxClubMailReply_prendre_poste") as Button
	check(prendre != null, "Bouton « Prendre le poste »")
	if prendre != null:
		prendre.pressed.emit()
		await attendre()
	check(int(app.model.club.id) == int(mail.club) and str(app.model.clubLife.renvoiManager.etape) == "serein", "Nouveau club tout de suite (%s)" % app.last_error)
	for m: Dictionary in load("res://ui/club_mail.gd").messages(app.model):
		if str(m.club_mail.get("nature", "")) != "action": check(not str(m.text).contains("Sans réponse de ta part"), "Courrier d'info classé au départ : aucun reproche (%s)" % m.subject)
	await image("renvoi-poste-pris", Vector2i(1920, 1080))
	await degager()
	await ecran("Bureau", "nouveau-bureau")
	finish()

func finish() -> void:
	print("RENVOI_PARCOURS %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
