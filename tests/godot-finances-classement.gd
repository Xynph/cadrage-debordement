extends SceneTree
## Finances > Classement (profil préparé par tests/godot-finances-classement.cjs).
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_CLASSEMENT_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	if app.timer: app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func capture(nom: String) -> void:
	await settle(14)
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, image.get_width()]))

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(10)

func ouvrir() -> void:
	app.management_ui["immersive08_finance_tab"] = "clubs"
	app._navigate("Finances")
	await settle(14)

func textes(noeud: Node) -> String:
	var t := ""
	for n in noeud.find_children("*", "", true, false):
		if n is Label: t += (n as Label).text + "\n"
		elif n is Button: t += (n as Button).text + "\n"
	return t

func controler(clubs: Array, largeur: int) -> void:
	var liste := found("FinanceClubsHealth")
	var carte := found("FinanceClubsMap")
	var plot := found("FinanceClubsPlot")
	check(liste != null and carte != null and plot != null, "%d : liste et carte" % largeur)
	if plot == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	check(ecran.encloses(liste.get_global_rect()) and ecran.encloses(carte.get_global_rect()), "%d : panneaux entiers à l'écran" % largeur)
	check(liste.find_children("*", "ScrollContainer", true, false).is_empty() and carte.find_children("*", "ScrollContainer", true, false).is_empty(), "%d : aucun défilement" % largeur)
	var lu := textes(liste) + textes(carte)
	check(not lu.contains("€"), "%d : aucun montant" % largeur)
	var centres: Array[Vector2] = []
	var cote := 0.0
	for i in clubs.size():
		var ligne := found("FinanceClubRow%d" % i)
		var point := found("FinanceClubPoint%d" % i)
		check(ligne != null and point != null and found("FinanceClubPower%d" % i) != null and found("FinanceClubHealth%d" % i) != null, "%d : ligne %d complète" % [largeur, i])
		if ligne == null or point == null: continue
		check(liste.get_global_rect().grow(1).encloses(ligne.get_global_rect()), "%d : ligne %d dans la liste" % [largeur, i])
		check(plot.get_global_rect().grow(2).encloses(point.get_global_rect()), "%d : écusson %d dans la carte" % [largeur, i])
		var nom := found("FinanceClubName%d" % i)
		var sante := found("FinanceClubHealth%d" % i)
		check(nom != null and nom.get_global_rect().end.x <= sante.get_global_rect().position.x + 1, "%d : nom %d sans chevauchement" % [largeur, i])
		centres.append(point.get_global_rect().get_center())
		cote = point.get_global_rect().size.x
	var serres := 0
	for i in centres.size():
		for j in range(i + 1, centres.size()):
			if centres[i].distance_to(centres[j]) < cote * .6: serres += 1
	check(serres == 0, "%d : écussons distincts (%d recouverts)" % [largeur, serres])

## Zones nommées par la taille (jamais les mots de la santé), initiales gardées, pointillés coupés devant les noms.
func controler_carte(largeur: int) -> void:
	var plot := found("FinanceClubsPlot")
	if plot == null: return
	var mots: Array = plot.get("mots") if plot.get("mots") is Array else []
	check(mots.map(func(m: Dictionary): return m.texte) == ["ÉCONOMES", "GROS BUDGETS", "PETITS BUDGETS", "DÉPENSIERS"], "%d : mots des zones %s" % [largeur, str(mots.map(func(m: Dictionary): return m.texte))])
	var sans := 0
	for point: Node in plot.find_children("FinanceClubPoint*", "Button", true, false):
		for blason: Node in point.find_children("ClubCrestRecolored*", "", true, false):
			var initiales := blason.get_children().filter(func(n: Node): return n is Label)
			if initiales.is_empty() or not (initiales[0] as Label).visible or (initiales[0] as Label).text.length() > 2: sans += 1
	check(sans == 0, "%d : initiales dans les écussons (%d sans)" % [largeur, sans])
	var etiquettes: Array = plot.get("etiquettes") if plot.get("etiquettes") is Array else []
	var traits: Array = plot.get("traits") if plot.get("traits") is Array else []
	check(not etiquettes.is_empty() and not traits.is_empty(), "%d : noms et pointillés posés" % largeur)
	var barres := 0
	for t: Array in traits:
		var trait_zone := Rect2(t[0], (t[1] as Vector2) - (t[0] as Vector2)).grow(.5)
		for e: Dictionary in etiquettes + mots:
			if trait_zone.intersects(e.zone): barres += 1
	check(barres == 0, "%d : pointillés hors des noms (%d traversés)" % [largeur, barres])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_worker()
	var clubs: Array = app.model.get("finance", {}).get("clubs", [])
	check(clubs.size() == 16 and clubs.all(func(c: Dictionary): return c.get("estimation") is Dictionary), "16 clubs estimés : %d" % clubs.size())
	if DisplayServer.get_name() != "headless": await taille(TAILLES[0])
	for v: Vector2i in TAILLES:
		await taille(v)
		app.management_ui.erase("finance_clubs_selection")
		await ouvrir()
		controler(clubs, v.x)
		controler_carte(v.x)
		await capture("classement")

	# Liste et carte liées : survol, clic (choisit), second clic (fiche).
	var autre := -1
	for i in clubs.size():
		if not bool(clubs[i].get("own", false)):
			autre = i
			break
	var id := int(clubs[autre].id)
	var plot := found("FinanceClubsPlot")
	var ligne := found("FinanceClubRow%d" % autre) as Button
	var mien := int(plot.get("choisi"))
	check(mien != id, "notre club choisi d'abord")
	ligne.mouse_entered.emit()
	await settle(3)
	check(int(plot.get("montre")) == id and int(plot.get("choisi")) == mien, "survol d'une ligne : montré sur la carte")
	ligne.mouse_exited.emit()
	await settle(3)
	ligne.pressed.emit()
	await settle(6)
	check(is_instance_valid(plot) and int(plot.get("choisi")) == id and int(app.management_ui.get("finance_clubs_selection", -1)) == id, "clic d'une ligne : club choisi sans quitter l'écran")
	var cartouche := found("FinanceClubsFocus") as Button
	if cartouche != null: check(cartouche.text == str(clubs[autre].name).to_upper(), "nom du club choisi en tête de carte : " + cartouche.text)
	await capture("classement-choisi")
	var point := found("FinanceClubPoint%d" % ((autre + 1) % clubs.size())) as Button
	point.pressed.emit()
	await settle(6)
	check(int(plot.get("choisi")) == int(point.get_meta("club_id")), "clic sur la carte : la liste suit")
	# B choisi sur la carte, fiche de A par son nom, retour : A reste choisi.
	(found("FinanceClubName%d" % autre) as Button).pressed.emit()
	await settle(4)
	await wait_worker()
	await settle(10)
	app.navigation_controller._travel(-1)
	await settle(4)
	await wait_worker()
	await settle(10)
	plot = found("FinanceClubsPlot")
	check(plot != null and int(plot.get("choisi")) == id, "retour après le nom d'un club : il reste choisi")
	for commande: String in ["FinanceClubSheet%d" % autre, "FinanceClubCrest%d" % autre, "FinanceClubName%d" % autre, "FinanceClubRow%d deux fois" % autre]:
		await ouvrir()
		var nom := commande.trim_suffix(" deux fois")
		var bouton := found(nom) as Button
		bouton.pressed.emit()
		await settle(4)
		if commande.ends_with("deux fois") and is_instance_valid(bouton) and found("ClubSheetHealth") == null:
			bouton.pressed.emit()
		await settle(4)
		await wait_worker()
		await settle(10)
		check(found("ClubSheetHealth") != null, "fiche du club depuis " + commande)

	# Ancienne carrière : le moteur ne suit aucun compte.
	await ouvrir()
	app.model.finance.erase("clubs")
	app._render(false)
	await settle(10)
	check(found("FinanceClubsEmpty") != null and found("FinanceClubsMap") == null, "état sans comptes")
	await capture("classement-sans-comptes")
	print("FINANCES_CLASSEMENT %d controles, %d echec" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
