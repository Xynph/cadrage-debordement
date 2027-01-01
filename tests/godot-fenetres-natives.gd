extends SceneTree
## Fenêtres d'alerte et de confirmation natives, profil préparé par tests/godot-fenetres-natives.cjs (parcours du centre
## activés). F2 : taille (650 x 180 / 590 x 180 en 1280 x 720, puis proportionnelle), contenu à l'échelle, centrage,
## recadrage quand la fenêtre change de taille. F1 : un clic sur un club d'accueil prête le jeune du centre sans
## aucune fenêtre de confirmation.
var app: Control
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func taille_fenetre(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(10)

func ouvertes() -> Array:
	return app.get_children().filter(func(n: Node): return n is AcceptDialog and (n as Window).visible and n != app.file_dialog)

func attendu(ecran: Vector2, base: Vector2i) -> Vector2i:
	var k := maxf(1.0, minf(ecran.x / 1920.0, ecran.y / 1080.0))
	return Vector2i((Vector2(base) * k).round())

func controler_fenetre(fenetre: AcceptDialog, base: Vector2i, cle: String) -> void:
	var ecran := Vector2(root.size)
	var voulu := attendu(ecran, base)
	verifier(fenetre.size == voulu, "%s : taille %s attendue %s" % [cle, fenetre.size, voulu])
	verifier(is_equal_approx(fenetre.content_scale_factor, maxf(1.0, minf(ecran.x / 1920.0, ecran.y / 1080.0))), "%s : contenu à l'échelle %s" % [cle, fenetre.content_scale_factor])
	var centre := Vector2(fenetre.position) + Vector2(fenetre.size) / 2.0
	verifier(absf(centre.x - ecran.x / 2.0) <= 4.0 and absf(centre.y - ecran.y / 2.0) <= 40.0, "%s : centrée (%s pour un écran de %s)" % [cle, centre, ecran])
	verifier(Rect2(Vector2.ZERO, ecran).encloses(Rect2(fenetre.position, fenetre.size)), "%s : entièrement dans la fenêtre du jeu" % cle)
	if base.x == 650: verifier(fenetre.get_label().get_theme_font_size("font_size") > 0, "%s : texte présent" % cle)

## Petite fenêtre du jeu (01/01/2027) : plus de barre de titre grise, titre et visage dedans, texte à droite du visage,
## boutons dans la fenêtre, voile derrière.
func controler_habillage(fenetre: AcceptDialog, titre: String, cle: String) -> void:
	verifier(fenetre.borderless, cle + " : sans barre de titre")
	var decor: Control = null
	for i in fenetre.get_child_count(true):
		if fenetre.get_child(i, true).name == "PetiteConfirmationDecor": decor = fenetre.get_child(i, true)
	verifier(decor != null, cle + " : habillage présent")
	if decor == null: return
	var mot := decor.get_node("PetiteConfirmationTitre") as Label
	var visage := decor.get_node("PetiteConfirmationVisage") as Control
	var interieur := Rect2(Vector2.ZERO, Vector2(fenetre.size) / fenetre.content_scale_factor)
	verifier(mot.text == titre and mot.get_visible_line_count() == mot.get_line_count(), cle + " : titre entier")
	verifier(interieur.encloses(visage.get_global_rect()) and interieur.encloses(mot.get_global_rect()) and interieur.encloses(fenetre.get_ok_button().get_global_rect()), cle + " : visage, titre et bouton dans la fenêtre")
	verifier(not visage.get_global_rect().intersects(mot.get_global_rect()) and not visage.get_global_rect().intersects(fenetre.get_ok_button().get_global_rect()), cle + " : rien ne recouvre le visage")
	verifier(app.find_child("PetiteConfirmationVoile", true, false) != null, cle + " : voile derrière la fenêtre")

func fermer_tout() -> void:
	for d: Node in ouvertes(): (d as AcceptDialog).hide(); d.queue_free()
	await poser(4)

func controler_f2() -> void:
	var tailles := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
	for taille: Vector2i in tailles:
		await taille_fenetre(taille)
		var cle := "%dx%d" % [taille.x, taille.y]
		app.confirm("Confirmer le test", "Confirmer cette décision ?", func(): pass)
		await poser(10)
		var l := ouvertes()
		verifier(l.size() == 1 and l[0] is ConfirmationDialog, cle + " : une fenêtre de confirmation ouverte")
		if l.size() == 1: controler_fenetre(l[0], Vector2i(650, 180), cle + " confirmation")
		if l.size() == 1: controler_habillage(l[0], "Confirmer le test", cle + " confirmation")
		await fermer_tout()
		app.notice("Ta décision n'a pas été appliquée", "Essai.")
		await poser(10)
		l = ouvertes()
		verifier(l.size() == 1, cle + " : une alerte ouverte")
		if l.size() == 1: controler_fenetre(l[0], Vector2i(620, 190), cle + " alerte")
		if l.size() == 1: controler_habillage(l[0], "Ta décision n'a pas été appliquée", cle + " alerte")
		await fermer_tout()
	# La fenêtre du jeu change de taille alors qu'une confirmation est ouverte : elle suit (taille, échelle, centre).
	await taille_fenetre(Vector2i(1280, 720))
	app.confirm("Confirmer le test", "Confirmer cette décision ?", func(): pass)
	await poser(10)
	await taille_fenetre(Vector2i(3840, 2160))
	await poser(10)
	var l := ouvertes()
	verifier(l.size() == 1, "agrandissement : fenêtre toujours ouverte")
	if l.size() == 1: controler_fenetre(l[0], Vector2i(650, 180), "agrandissement 1280 -> 3840")
	await fermer_tout()
	await taille_fenetre(Vector2i(1280, 720))

func confirmations_visibles() -> int:
	var n := 0
	for d: Node in ouvertes(): if d is ConfirmationDialog: n += 1
	for nom in ["AdoptedConfirmation", "ClubConfirmation"]:
		var c := app.find_child(nom, true, false) as Control
		if c != null and c.is_visible_in_tree(): n += 1
	return n

func controler_f1() -> void:
	await taille_fenetre(Vector2i(1280, 720))
	for i in 4:
		var ap: Dictionary = app.model.clubLife.academyPathways
		var espoirs: Array = ap.get("players", [])
		if espoirs.is_empty() or not ap.get("promotionAvailable", false): break
		espoirs.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.age) > int(b.age))
		app._command("academy_promote", (ap.context as Dictionary).merged({"playerId": espoirs[0].id, "years": 1, "confirmed": true}))
		await attendre_moteur()
	var ap: Dictionary = app.model.clubLife.academyPathways
	var pretables: Array = ap.get("seniors", []).filter(func(s: Dictionary): return s.get("loanEligible", false))
	verifier(not pretables.is_empty(), "espoirs promus : au moins un prêtable")
	if pretables.is_empty(): return
	var avant: int = ap.get("loans", []).size()
	app.management_ui.immersive_centre.erase("pro_choisi")
	app._navigate("Centre"); await poser(20)
	var onglet := app.find_child("CentreOnglet_Passerelle pro", true, false) as Button
	verifier(onglet != null, "onglet Passerelle pro")
	if onglet == null: return
	onglet.pressed.emit(); await poser(12)
	var visage: Button = null
	for b: Node in app.find_children("PasserelleVisage_*", "Button", true, false):
		if str(b.get_meta("marche", "")) == "P": visage = b
	verifier(visage != null, "visage d'un prêtable")
	if visage == null: return
	visage.pressed.emit(); await poser(14)
	var preter := app.find_child("PasserellePreter", true, false) as Button
	verifier(preter != null, "bouton Prêter de la ligne ouverte")
	if preter == null: return
	preter.pressed.emit(); await poser(14)
	var club := app.find_child("PasserellePretFenetreLigne0", true, false) as Button
	verifier(club != null, "fenêtre des clubs d'accueil : une ligne")
	if club == null: return
	club.pressed.emit()
	await poser(4)
	await attendre_moteur()
	verifier(confirmations_visibles() == 0, "aucune fenêtre « Confirmer le prêt » après le clic sur le club")
	var apres: int = app.model.clubLife.academyPathways.get("loans", []).size()
	verifier(apres == avant + 1, "prêt enregistré au clic (%d -> %d)" % [avant, apres])

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	app._navigate("Centre"); await poser(12)
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	verifier(app.model.clubLife.academyPathways.get("active", false), "parcours activés")
	await controler_f2()
	await controler_f1()
	print("FENETRES ", JSON.stringify({"controles": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
