extends SceneTree
## Fiche d'un autre club (profil préparé par tests/godot-fiche-club-identite.cjs) : colonnes Nationalité et Sél. de
## l'onglet Effectif renseignées pour chaque joueur, puis dossier d'un joueur ouvert depuis la fiche club (capture).
## Taille : CD_FICHE_SIZE.
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var sortie := OS.get_environment("CD_FICHE_OUTPUT")
var capturer := OS.get_environment("CD_FICHE_CAPTURE") == "1"
var taille_nom := OS.get_environment("CD_FICHE_SIZE")
var echecs: Array[String] = []
var controles := 0
var mesures: Dictionary = {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)

func capture(nom: String) -> void:
	await poser(16)
	if DisplayServer.get_name() == "headless" or not capturer: return
	verifier(root.get_texture().get_image().save_png(sortie.path_join("fiche-club-identite-%s-%s.png" % [taille_nom, nom])) == OK, "capture " + nom)

func fiche() -> Control:
	return app.find_child("FicheClub", true, false) as Control

## Textes de l'Effectif posés dans une colonne (abscisse gauche du gabarit, comme club_sheet_canvas.gd).
func colonne(body: Node, gauche: float) -> Array[String]:
	var textes: Array[String] = []
	for n: Node in body.get_children():
		if n is Label and absf((n as Label).position.x - C.px(gauche)) <= 2.0: textes.append((n as Label).text)
	return textes

func executer() -> void:
	create_timer(420.0).timeout.connect(func():
		echecs.append("délai dépassé (420 s)")
		fin())
	var taille := taille_nom.split("x")
	root.size = Vector2i(int(taille[0]), int(taille[1])) if taille.size() == 2 else Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	var own := int(app.model.club.id)
	# Un autre club depuis le classement.
	app._navigate("Classements"); await poser(30)
	var lien: BaseButton = null
	for n: Node in app.root_content.find_children("*", "BaseButton", true, false):
		if n.get_meta("entity_kind", "") == "club" and (n as Control).is_visible_in_tree() and int(n.get_meta("entity_id", "-1")) != own: lien = n; break
	verifier(lien != null, "un autre club cliquable dans le classement")
	if lien == null:
		fin()
		return
	lien.pressed.emit()
	await poser(4)
	await attendre_moteur()
	var page := fiche()
	verifier(page != null and app.route == ClubSheet.ROUTE, "fiche du club affichée (route %s)" % app.route)
	if page == null:
		fin()
		return
	(page.find_child("ClubSheetTab1", true, false) as Button).pressed.emit()
	await poser(10)
	page = fiche()
	var ligne := page.find_child("ClubSheetRow0", true, false)
	verifier(ligne != null, "effectif : lignes")
	if ligne == null:
		fin()
		return
	var body := ligne.get_parent()
	var lignes := body.find_children("ClubSheetRow*", "", false, false).size()
	var nations := colonne(body, 1110)
	var selections := colonne(body, 1360)
	mesures.lignes = lignes
	mesures.nationalites = nations.size()
	mesures.selections = selections.size()
	verifier(lignes >= 25 and nations.size() == lignes and selections.size() == lignes, "effectif : une nationalité et un nombre de sélections par ligne (%d / %d / %d)" % [lignes, nations.size(), selections.size()])
	verifier(nations.all(func(t: String): return t != "—" and not t.strip_edges().is_empty()), "effectif : aucune nationalité vide (%s)" % ", ".join(nations.slice(0, 6)))
	verifier(selections.all(func(t: String): return t != "—" and t.is_valid_int()), "effectif : aucun nombre de sélections vide (%s)" % ", ".join(selections.slice(0, 6)))
	await capture("effectif")
	# Fiche complète d'un joueur de ce club, ouverte depuis la fiche club.
	var nom := page.find_child("ClubSheetPlayer0", true, false) as BaseButton
	verifier(nom != null, "nom du joueur cliquable")
	if nom == null:
		fin()
		return
	nom.pressed.emit()
	await poser(6)
	await attendre_moteur()
	# Joueur d'un autre club : son dossier (Recrutement). Sa ligne d'identité relève de ce dossier, hors de la fiche club.
	verifier(fiche() == null, "fiche du joueur ouverte (route %s)" % app.route)
	mesures.route_joueur = app.route
	mesures.identite = app.find_child("PlayerIdentityFacts", true, false) != null
	await capture("joueur")
	fin()

func fin() -> void:
	var rapport := {"affichage": DisplayServer.get_name(), "taille": str(root.size), "controles": controles, "failures": echecs, "mesures": mesures}
	print("FICHE_CLUB_IDENTITE ", JSON.stringify(rapport))
	quit(0 if echecs.is_empty() else 1)
