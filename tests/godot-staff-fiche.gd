extends SceneTree
## Fiche d'un membre du staff (profil préparé par tests/godot-staff-fiche.cjs, vrai moteur) : barre, bandeau, onglets et
## cartes de la fiche joueur ; à 1280, 1920 et 2560 sans défilement ni texte coupé ; retour, voisins et contrat en un clic.
var app: Control
var sortie := OS.get_environment("CD_STAFF_FICHE_OUTPUT")
var membre := OS.get_environment("CD_STAFF_FICHE_MEMBRE")
var candidat := OS.get_environment("CD_STAFF_FICHE_CANDIDAT")
var mentor := OS.get_environment("CD_STAFF_FICHE_MENTOR")
var medecin := OS.get_environment("CD_STAFF_FICHE_MEDECIN")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void:
	create_timer(420.0).timeout.connect(func(): quit(2))
	call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)

func trouver(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func cliquer(nom: String) -> void:
	print("clic ", nom)
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	var point := bouton.get_global_transform_with_canvas() * (bouton.size / 2.0)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
		await process_frame
	await poser(10)

func redimensionner(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(6)
	app._render(false)
	await poser(30)

func capturer(nom: String) -> void:
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await poser(40)
	verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

func rectangle(c: Control) -> Rect2:
	var t := c.get_global_transform_with_canvas()
	return Rect2(t.origin, c.size * t.get_scale())

## La fiche tient dans la fenêtre : aucun défilement, rien hors de l'écran, aucun texte coupé.
func mise_en_page(taille: Vector2i, nom: String) -> void:
	print("page ", nom, " ", taille.x)
	await redimensionner(taille)
	var suffixe := " (%s à %d)" % [nom, taille.x]
	var page := trouver("StaffProfile")
	verifier(page != null, "fiche rendue" + suffixe)
	if page == null: return
	verifier(not app.body_scroll.get_v_scroll_bar().visible and not app.body_scroll.get_h_scroll_bar().visible, "aucun défilement" + suffixe)
	verifier(page.find_children("*", "ScrollContainer", true, false).is_empty(), "aucune zone à défilement" + suffixe)
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	for enfant: Node in page.find_children("*", "Control", true, false):
		var c := enfant as Control
		if not c.is_visible_in_tree() or not (c is Button or c is Label or c is Panel): continue
		verifier(ecran.encloses(rectangle(c)), "hors de l’écran%s : %s %s" % [suffixe, c.name, str(rectangle(c))])
		var carte := c.get_parent() as Control
		# Lettres des pastilles et ligne de verdict : géométrie commune avec la fiche joueur.
		if carte is Panel and not carte.has_meta("lettre") and not str(c.name).begins_with("StaffVerdict"): verifier(Rect2(Vector2.ZERO, carte.size).grow(3.0).encloses(Rect2(c.position, c.size)), "sort de %s%s : %s %s" % [carte.name, suffixe, c.name, str(Rect2(c.position, c.size))])
		var valeur := ""
		if c is Label: valeur = (c as Label).text
		elif c is Button: valeur = (c as Button).text
		if valeur.is_empty() or (c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF): continue
		if c is Label and (c as Label).uppercase: valeur = valeur.to_upper()
		var voulu: float = c.get_theme_font("font").get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		verifier(c.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, valeur, int(c.size.x), int(voulu)])
	await capturer("%s-%dx%d" % [nom, taille.x, taille.y])

func trois_tailles(nom: String) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await mise_en_page(taille, nom)

func ouvrir(genre: String, id: String) -> void:
	app.navigation_controller.open_entity({"kind": genre, "id": id})
	await poser(20)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()

	await ouvrir("staff", membre)
	for nom in ["StaffProfile", "StaffProfileHero", "StaffProfileName", "StaffProfileDirectory", "FicheSuivant", "StaffProfileTab0", "StaffProfileTab3", "StaffProfileTab4", "StaffQualitiesCard", "StaffGroupCard", "StaffSameServiceCard", "StaffTalksCard", "StaffTalk0", "StaffHistoryCard", "StaffContractCard", "StaffRenew"]:
		verifier(trouver(nom) != null, "élément de la fiche : " + nom)
	await trois_tailles("staff-fiche")
	for onglet in [3, 4]:
		await cliquer("StaffProfileTab%d" % onglet)
		await trois_tailles("staff-fiche-onglet%d" % onglet)
	await cliquer("StaffProfileTab0")

	# Voisin de la liste, retour par Échap.
	await cliquer("FicheSuivant")
	var suivant := str(trouver("StaffProfile").get_meta("staff_id", "")) if trouver("StaffProfile") != null else ""
	verifier(not suivant.is_empty() and suivant != membre, "membre suivant : " + suivant)
	var touche := InputEventKey.new()
	touche.keycode = KEY_ESCAPE
	touche.physical_keycode = KEY_ESCAPE
	touche.pressed = true
	root.push_input(touche, true)
	await poser(20)
	verifier(trouver("StaffProfile") == null, "Échap revient à l’annuaire")

	# Contrat en un clic : le fil de négociation, puis « Fiche → » et « ← Staff » ramènent à la fiche.
	await ouvrir("staff", membre)
	await cliquer("StaffRenew")
	verifier(trouver("StaffNego") != null, "la prolongation ouvre la négociation")
	await cliquer("StaffNegoFiche")
	verifier(trouver("StaffNego") == null and trouver("StaffProfile") != null, "« Fiche → » ramène à la fiche")

	# Un mentor de terrain : carte Mentorat à la place du parcours.
	await ouvrir("staff", mentor)
	verifier(trouver("StaffMentoringCard") != null and trouver("StaffProfileMentor") != null, "mentor : carte Mentorat")
	await mise_en_page(Vector2i(1280, 720), "staff-mentor")
	# Un médecin à recevoir : « Discuter » sur sa fiche.
	await ouvrir("staff", medecin)
	verifier(trouver("StaffProfileDiscuter") != null, "médecin : « Discuter »")
	await mise_en_page(Vector2i(1280, 720), "staff-medecin")

	await ouvrir("staff", candidat)
	verifier(trouver("StaffHire") != null and trouver("StaffStatusCard") != null, "candidat : situation et contrat à proposer")
	await mise_en_page(Vector2i(1280, 720), "staff-candidat")
	# Intitulés les plus longs du jeu et des registres : entiers sur la vue d'ensemble et le contrat ; nationalité écrite.
	for personne: Dictionary in app.model.clubLife.staffCareer.candidates:
		if str(personne.get("id", "")) != candidat: continue
		var avant := str(personne.get("roleLabel", ""))
		for intitule in ["Entraîneur des avants, mêlée et touche", "Entraîneur des arrières, attaque et jeu au pied", "Entraîneur adjoint – Responsable des rucks et attitudes au contact"]:
			personne.roleLabel = intitule
			for onglet in [0, 3]:
				await cliquer("StaffProfileTab%d" % onglet)
				for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
					await mise_en_page(taille, "staff-intitule-long-onglet%d" % onglet)
		personne.roleLabel = avant
		if personne.get("generation") is Dictionary and personne.generation.has("nation"):
			await cliquer("StaffProfileTab0")
			verifier(trouver("PlayerOriginFact") != null, "candidat : nationalité écrite")

	# Fiche joueur de la même partie, pour comparer.
	await redimensionner(Vector2i(1920, 1080))
	await ouvrir("player", str(app.model.squad[0].id))
	verifier(trouver("ImmersivePlayerFull") != null and trouver("FullPlayerHero") != null, "fiche joueur ouverte")
	await capturer("joueur-fiche-1920x1080")

	print("STAFF_FICHE " + JSON.stringify({"controls": controles, "failures": echecs}))
	app._close(0 if echecs.is_empty() else 1)
