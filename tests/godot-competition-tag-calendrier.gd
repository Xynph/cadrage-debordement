extends SceneTree
# Compétitions en couleur avec leur logo (lot C1) : la colonne Compétition du calendrier, la carte « Prochain rendez-vous »
# et le nom du championnat en tête portent le logo et la couleur de la source unique (meta.competitionIdentities).
# Carrière Monde réelle. CD_C1_CAPTURES=<dossier> (et un rendu graphique) : captures du résultat à 1280x720 et 2560x1440.
const Flow = preload("helpers/contextual_flow.gd")
const Tag = preload("res://ui/competition_tag.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("COMPETITION TAG : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func resolution(size: Vector2i) -> void:
	root.size = size
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	await settle(8)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_C1_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	if is_instance_valid(app.coach): app.coach.close()
	# Le guide de Gabi (premiers pas) assombrit l'écran : on le masque pour la capture seulement.
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()
	if guidage != null: guidage.queue_free()
	await settle(8)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(dossier.path_join(nom + ".png")) == OK, "Capture : " + nom)

func identites() -> Dictionary:
	return app.model.meta.competitionIdentities

func run() -> void:
	# Composant seul : repli sûr sans modèle, id inconnu, id d'édition avec année, couleur illisible éclaircie.
	var vide := {"meta": {"competitionIdentities": {}}}
	check(not bool(Tag.identite("inconnu", vide).connu) and Tag.logo("inconnu", vide) == null, "Id inconnu : identité non connue, pas de logo")
	check(Tag.couleur("inconnu", vide).is_equal_approx(load("res://ui/charte.gd").IVOIRE), "Id inconnu : texte clair")
	check(Tag.texte("", {}) == "Compétition" and Tag.texte("x-1", {}) == "x-1", "Texte de repli jamais vide")
	var famille := {"meta": {"competitionIdentities": {"six-nations": {"name": "Tournoi des Six Nations", "color": "#7f8ff0", "logo": "six-nations"}}}}
	check(bool(Tag.identite("six-nations-2027", famille).connu) and Tag.logo("six-nations-2027", famille) != null, "Édition d'une année : identité de la famille")
	check(Tag.lisible(Color("#101820")).get_luminance() > Color("#101820").get_luminance(), "Couleur trop sombre éclaircie")

	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	await resolution(Vector2i(2560, 1440))
	app._navigate("Calendrier")
	await settle(12)
	var table := identites()
	check(not table.is_empty() and table.has("amical") and table.has("elite"), "La source publie les identités (clubs et amical)")

	# Colonne Compétition : logo + nom dans la couleur de la source, sur chaque ligne.
	var tags := app.find_children("CalendarCompetitionTag_*", "Control", true, false)
	check(not tags.is_empty(), "Le calendrier pose un composant par ligne de rencontre (" + str(tags.size()) + ")")
	for etiquette: Control in tags:
		var id := str(etiquette.get_meta("competition_id", ""))
		var nom := etiquette.find_child("CompetitionTagName", true, false) as Label
		var logo := etiquette.find_child("CompetitionTagLogo", true, false) as TextureRect
		check(table.has(id) and bool(etiquette.get_meta("connu", false)), "Compétition de la ligne connue de la source : " + id)
		if not table.has(id): continue
		var attendu := Color.html(str(table[id].color))
		check(nom != null and nom.get_theme_color("font_color").is_equal_approx(attendu), "Le nom est écrit dans la couleur de la source : " + id)
		check(str(etiquette.get_meta("logo_id", "")) == str(table[id].logo) and logo != null and logo.texture != null, "Le logo de la source est posé : " + id)
	var premier := tags[0] as Control if not tags.is_empty() else null
	if premier != null:
		check(premier.get_global_rect().size.x > 20 and premier.get_global_rect().size.y > 10, "Composant de la colonne visible")
	# En-tête : nom du championnat dans sa couleur, avec son logo.
	var entete := app.find_child("CompetitionHeaderTag", true, false) as Control
	check(entete != null, "Nom du championnat en tête : composant commun")
	if entete != null:
		var id_tete := str(entete.get_meta("competition_id", ""))
		check(table.has(id_tete) and (entete.find_child("CompetitionSubhead", true, false) as Label).get_theme_color("font_color").is_equal_approx(Color.html(str(table[id_tete].color))), "En-tête : couleur de la source")
		check(entete.find_child("CompetitionTagLogo", true, false) != null, "En-tête : logo")
	await capture("calendrier-2560x1440")
	# Prochain rendez-vous : la carte d'une rencontre à venir (affichage seulement : la première du calendrier) porte la pastille sombre colorée.
	var saved_next: Variant = app.model.get("next")
	app.model.next = app.model.calendar[0]
	app._render(false)
	await settle(12)
	var prochain := app.find_child("CompetitionNextTag", true, false) as Control
	check(prochain != null, "Prochain rendez-vous : composant commun")
	if prochain != null:
		check(prochain.find_child("CompetitionTagPastille", true, false) != null, "Prochain rendez-vous : pastille sombre")
		var id_p := str(prochain.get_meta("competition_id", ""))
		check(table.has(id_p) and (prochain.find_child("CompetitionTagName", true, false) as Label).get_theme_color("font_color").is_equal_approx(Color.html(str(table[id_p].color))), "Prochain rendez-vous : couleur de la source")
	await capture("prochain-rendez-vous-2560x1440")
	app.model.next = saved_next
	app._render(false)
	await resolution(Vector2i(1280, 720))
	app._navigate("Calendrier")
	await settle(12)
	await capture("calendrier-1280x720")
	finish()
