extends SceneTree
## Club › Direction › Projet sportif en « Feuille de route » (profil préparé par tests/godot-projet-sportif.cjs, vrai moteur).
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
var app: Control
var sortie := OS.get_environment("CD_PROJET_OUTPUT")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func trouver(nom: String) -> Control:
	return app.body.find_child(nom, true, false) as Control

func ouvrir() -> void:
	app.management_ui.immersive08_strategy_tab = 1
	app._navigate("Stratégie")
	await poser(30)

func clic(point: Vector2) -> void:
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
	await poser(4)

func cliquer(nom: String) -> void:
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	await clic(bouton.get_global_rect().get_center())

## Rien ne défile, tout tient dans la fenêtre, aucun texte coupé ni élément recouvert par son voisin.
func mise_en_page(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await ouvrir()
	var suffixe := " à %d" % taille.x
	var page := trouver("CarnetStrategie")
	verifier(page != null, "Stratégie rendue" + suffixe)
	if page == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	var noeud: Node = trouver("ProjetBas")
	while noeud != null and noeud != app:
		if noeud is ScrollContainer:
			var s := noeud as ScrollContainer
			verifier(not s.get_v_scroll_bar().visible and not s.get_h_scroll_bar().visible, "aucun défilement (%s)%s : %s / %s" % [s.name, suffixe, str(s.get_child(0).size), str(s.size)])
		noeud = noeud.get_parent()
	for nom in ["ProjetPlan", "ProjetCap", "ProjetStructure", "ProjetBarreCouts", "BoardObjectiveDraft", "DirectionLien_Jauge", "ClubDirectionFinance", "StrategyTab_2"]:
		var c := trouver(nom)
		verifier(c != null and ecran.encloses(c.get_global_rect()), "%s dans la fenêtre%s : %s" % [nom, suffixe, str(c.get_global_rect()) if c != null else "absent"])
		if c != null and nom.begins_with("Projet") and c is PanelContainer:
			var decoupe: Node = c.get_parent()
			while decoupe != null and not (decoupe is Control and (decoupe as Control).clip_contents): decoupe = decoupe.get_parent()
			if decoupe != null: verifier((decoupe as Control).get_global_rect().grow(1.0).encloses(c.get_global_rect()), "%s entier dans sa zone%s : %s / %s" % [nom, suffixe, str(c.get_global_rect()), str((decoupe as Control).get_global_rect())])
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
	var echeances: Array = page.find_children("BoardObjectiveWeek_*", "Button", true, false)
	for i in range(1, echeances.size()):
		verifier(not (echeances[i - 1] as Control).get_global_rect().intersects((echeances[i] as Control).get_global_rect()), "échéances distinctes" + suffixe)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		verifier(root.get_texture().get_image().save_png(sortie.path_join("projet-%d.png" % taille.x)) == OK, "capture" + suffixe)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	for taille in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]: await mise_en_page(taille)
	verifier(trouver("PlanCinqAns") != null, "frise sur 5 ans")
	for genre in ["rank", "cash", "youth"]: verifier(trouver("PlanObjectif_" + genre) is Button, "ligne du plan : " + genre)
	# Cap : un clic choisit.
	await cliquer("BoardPriority_finances")
	await attendre_moteur()
	verifier(app.model.clubLife.clubStrategy.board.priority == "finances", "cap appliqué au clic")
	# Jalon : type, puis échéance sur la règle, puis un clic sur la cible.
	await ouvrir()
	await cliquer("BoardObjectiveType_points")
	var echeances: Array = app.body.find_children("BoardObjectiveWeek_*", "Button", true, false)
	verifier(echeances.size() == 3, "trois échéances sur la règle (%d)" % echeances.size())
	var semaine := int(str((echeances[0] as Node).name).get_slice("_", 1))
	await cliquer("BoardObjectiveWeek_%d" % semaine)
	await cliquer("BoardObjectiveTarget_1")
	await attendre_moteur()
	var objectifs: Array = app.model.clubLife.clubStrategy.board.objectives
	verifier(objectifs.any(func(o): return o.type == "points" and int(o.target) == 40 and int(o.deadline) == semaine), "jalon posé : " + str(objectifs))
	await ouvrir()
	verifier(trouver("PlanObjectif_points") != null, "le jalon rejoint la frise")
	# Les liens des chiffres.
	for lien: Array in [["DirectionLien_Disponibles", "Effectif"], ["DirectionLien_Condition", "Effectif"], ["DirectionLien_Jauge", "Effectif"], ["ProjetBarreCouts", "Finances"]]:
		await ouvrir()
		await clic(trouver(lien[0]).get_global_rect().get_center())
		verifier(app.route == lien[1], "%s ouvre %s (écran : %s)" % [lien[0], lien[1], app.route])
	await ouvrir()
	await clic(trouver("DirectionLien_Organisation").get_global_rect().get_center())
	verifier(PetiteFenetre.ouverte(self) != null, "organisation : petite fenêtre")
	PetiteFenetre.fermer_derniere(self)
	await poser()
	# Projet : un clic sur « Engager » débite une fois, la ligne passe à « Engagé ».
	await ouvrir()
	var avant: float = app.model.finance.cash
	var cout := 0.0
	for option: Dictionary in app.model.clubLife.clubStrategy.board.projectOptions:
		if str(option.id) == "video": cout = float(option.cost)
	await cliquer("club_board_project_video")
	await attendre_moteur()
	verifier(cout > 0 and app.model.finance.cash == avant - cout, "projet débité une fois : %s -> %s" % [avant, app.model.finance.cash])
	await ouvrir()
	verifier((trouver("club_board_project_video") as Button).disabled, "projet engagé : bouton grisé")
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		root.get_texture().get_image().save_png(sortie.path_join("projet-apres-decisions.png"))
	print("PROJET ", JSON.stringify({"controles": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
