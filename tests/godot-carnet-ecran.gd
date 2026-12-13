extends SceneTree
## « Mon carnet » à deux volets (maquette A choisie par Léo le 08/12/2026) dans le vrai jeu, carrière Monde :
## notes à gauche, page à droite, filtres, recherche, « + Joueur », Ctrl + Entrée, noms reconnus, brouillon gardé.
## CD_CARNET_CAPTURES=<dossier> (+ CD_CARNET_TAILLE=LxH).
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
var app: Control
var popup: AcceptDialog
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_CARNET_CAPTURES")
var taille := Vector2i(1920, 1080)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 10) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	await settle(2)
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func trouve(id: String) -> Node: return popup.find_child(id, true, false)
func lignes() -> Array:
	return popup.find_children("CoachNoteRow_*", "Button", true, false).filter(func(b: Node): return not b.is_queued_for_deletion())
func cibles() -> Array: return lignes().map(func(b: Button): return str(b.get_meta("target")))
func noter(cible: String, texte: String) -> void:
	app._command("coach_note_save", {"context": app.model.clubLife.coachNotebook.context, "target": cible, "text": texte})
	await wait_worker()
	check(app.bridge.last_response_ok, "Note enregistrée · " + cible)
func presser(id: String) -> void:
	var b := trouve(id) as Button
	check(b != null and not b.disabled, "Bouton disponible · " + id)
	if b != null: b.pressed.emit()
	await settle()

func echap(fenetre: Window) -> void:
	var touche := InputEventKey.new()
	touche.keycode = KEY_ESCAPE
	touche.physical_keycode = KEY_ESCAPE
	touche.pressed = true
	fenetre.window_input.emit(touche)
	await settle()

## Clic et touche réels, par la fenêtre du jeu (pas par signal).
func cliquer(point: Vector2) -> void:
	for appuye in [true, false]:
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appuye
		clic.position = point
		clic.global_position = point
		root.push_input(clic, true)
		await settle(3)

func taper(code: Key) -> void:
	var touche := InputEventKey.new()
	touche.keycode = code
	touche.physical_keycode = code
	touche.pressed = true
	root.push_input(touche, true)
	await settle()

func ouvert() -> bool: return is_instance_valid(popup) and popup.visible and not popup.is_queued_for_deletion()

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(30)
	await create_timer(1.5).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, taille.x]))

## Fenêtre du carnet entière, au milieu de l'écran, boutons dedans.
func verifier_place(etape: String) -> void:
	var ecran := root.get_visible_rect().size
	var cadre := Rect2(Vector2(popup.position), Vector2(popup.size))
	check(ouvert() and Rect2(Vector2.ZERO, ecran).encloses(cadre), "%s : carnet entier dans l’écran %s : %s" % [etape, ecran, cadre])
	check(cadre.get_center().distance_to(ecran / 2.0) <= 2.0, "%s : carnet au milieu : %s pour %s" % [etape, cadre.get_center(), ecran / 2.0])
	for id: String in ["CoachNoteClose", "CoachNoteSave", "CoachNoteRemove", "CoachNoteSearch", "CoachNoteText"]:
		var piece := trouve(id) as Control
		check(piece != null and Rect2(Vector2.ZERO, cadre.size).encloses(piece.get_global_rect()), "%s : %s dans la fenêtre : %s" % [etape, id, piece.get_global_rect() if piece != null else Rect2()])

func redimensionner(neuve: Vector2i) -> void:
	taille = neuve
	await appliquer_taille()
	await settle(30)

## Carnet ouvert, la fenêtre du jeu change de taille : il reste au milieu, à la mesure de l'écran, sans rien perdre.
func suivre_la_fenetre() -> void:
	var depart := taille
	var autre := Vector2i(1280, 720) if depart.x >= 1600 else Vector2i(1920, 1080)
	var page := trouve("CoachNoteText") as TextEdit
	page.text = "Brouillon pendant le changement de taille."
	page.text_changed.emit()
	page.grab_focus()
	page.set_caret_column(9)
	await presser("CoachNoteFilter1")
	var liste := cibles()
	for etape: Vector2i in [autre, depart, Vector2i(1600, 900), Vector2i(1920, 1009), Vector2i(2560, 1440), autre]:
		await redimensionner(etape)
		var nom := "%dx%d" % [etape.x, etape.y]
		verifier_place(nom)
		page = trouve("CoachNoteText") as TextEdit
		check(page != null and page.text == "Brouillon pendant le changement de taille." and page.get_caret_column() == 9, "%s : brouillon et curseur gardés" % nom)
		check((trouve("CoachNoteDirty") as Control).visible and cibles() == liste, "%s : filtre et pastille gardés : %s" % [nom, cibles()])
		verifier_mesure(nom, etape)
		await capture("carnet-apres-%d" % etape.y)
	await redimensionner(depart)
	verifier_place("retour")
	await capture("carnet-retour")
	await presser("CoachNoteCancel")
	await presser("CoachNoteFilter0")
	# La confirmation suit aussi.
	await presser("CoachNoteRemove")
	await settle(20)
	await redimensionner(autre)
	var confirmation := popup.get_node_or_null("CoachNoteDeleteConfirm") as ConfirmationDialog
	if confirmation != null:
		var milieu := Vector2(confirmation.position) + Vector2(confirmation.size) / 2.0
		check(milieu.distance_to(root.get_visible_rect().size / 2.0) < 60.0, "Confirmation au milieu après redimensionnement : %s" % milieu)
	check(confirmation != null and confirmation.visible, "Confirmation encore là après redimensionnement")
	await capture("carnet-supprimer-redimensionne")
	if confirmation != null: confirmation.get_cancel_button().pressed.emit()
	await settle(10) # la fenêtre fermée d'abord : redimensionner dans la même image plante le moteur
	await redimensionner(depart)
	verifier_place("après confirmation")

	# Ouvert en grand puis rétréci : le cas qui sortait le carnet de l'écran (godot-immersive08).
	for paire: Array in [[Vector2i(2560, 1440), Vector2i(1280, 720)], [Vector2i(1280, 720), Vector2i(2560, 1440)]]:
		await presser("CoachNoteClose")
		await redimensionner(paire[0])
		popup = load("res://ui/coach_notes_view.gd").open(app, "career")
		await settle(30)
		page = trouve("CoachNoteText") as TextEdit
		page.grab_focus()
		await redimensionner(paire[1])
		var passage := "ouvert en %d, passé en %d" % [paire[0].x, paire[1].x]
		verifier_place(passage)
		verifier_mesure(passage, paire[1])
		check((trouve("CoachNoteText") as TextEdit).has_focus(), passage + " : la page garde le clavier")
		await capture("carnet-ouvert-%d-passe" % paire[0].x)
	await redimensionner(depart)

## La taille d'une ouverture neuve dans cette fenêtre, pas celle de l'ancienne.
func verifier_mesure(etape: String, ecran: Vector2i) -> void:
	var hauteur := int(minf(800.0 * clampf(ecran.y / 1080.0, .74, 1.35), ecran.y - 80.0))
	check(absi(popup.size.y - hauteur) <= 4, "%s : carnet à la mesure de la fenêtre : %s (hauteur attendue %d)" % [etape, popup.size, hauteur])

## Liste de gauche : poste, club et date de chaque note se lisent en entier (vérificateur du lot A, 10/12/2026 :
## « Troisième ligne · Mon club · S1 · se… » à 1280). Seul l'extrait de la note s'abrège.
func lignes_lisibles() -> void:
	var longs: Array = app.model.squad.duplicate()
	longs.sort_custom(func(a: Dictionary, b: Dictionary): return str(a.get("pos", "")).length() > str(b.get("pos", "")).length())
	for i in 3: await noter(str(longs[i].id), "Poste long à relire.")
	for ecran: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080)]:
		await redimensionner(ecran)
		popup = load("res://ui/coach_notes_view.gd").open(app, "career")
		await settle(20)
		var coupes: Array = []
		var dehors: Array = []
		var lues := 0
		for b: Button in lignes():
			var cible := str(b.get_meta("target"))
			var extraits: Array = app.model.clubLife.coachNotebook.entries.filter(func(e: Dictionary): return e.target == cible).map(func(e: Dictionary): return str(e.text).replace("\n", " "))
			for l: Label in b.find_children("*", "Label", true, false):
				if not l.is_visible_in_tree() or l.text == str(b.get_meta("caption")) or l.text in extraits or l.get_parent() is not BoxContainer: continue
				lues += 1
				if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 0.5: coupes.append(l.text)
				if not b.get_global_rect().grow(1.0).encloses(l.get_global_rect()): dehors.append(l.text)
		check(lues >= lignes().size() and coupes.is_empty(), "%d : détail des notes entier (%d lus, coupés : %s)" % [ecran.x, lues, coupes.slice(0, 4)])
		check(dehors.is_empty(), "%d : détail dans sa ligne (%s)" % [ecran.x, dehors.slice(0, 4)])
		await capture("carnet-lignes")
		await presser("CoachNoteClose")

func appliquer_taille() -> void:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = taille
	DisplayServer.window_set_size(taille)
	await create_timer(0.5).timeout

func run() -> void:
	var voulu := OS.get_environment("CD_CARNET_TAILLE").split("x")
	if voulu.size() == 2: taille = Vector2i(int(voulu[0]), int(voulu[1]))
	await appliquer_taille()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	await wait_worker()
	# Hors rendu muet, le jeu remaximise toute fenêtre : le test choisit lui-même les tailles.
	var remaximiser := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(remaximiser): root.size_changed.disconnect(remaximiser)
	if root.focus_entered.is_connected(remaximiser): root.focus_entered.disconnect(remaximiser)
	# Le jeu règle sa fenêtre au démarrage : on la remet à la taille demandée.
	await appliquer_taille()
	app._command("new_career", {"mode": "world-champ", "club": 0})
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	app._navigate("Bureau")
	await settle()
	var effectif: Array = app.model.squad
	var autre := ""
	var autre_nom := ""
	for row: Dictionary in app.model.clubLife.coachNotebook.targets:
		if row.target != "career" and Selection.player(app.model, str(row.target)).is_empty():
			autre = str(row.target)
			autre_nom = str(row.name)
			break
	var prenom_nom := str(effectif[1].name)
	var famille := prenom_nom.substr(prenom_nom.find(" ") + 1)
	await noter(str(effectif[0].id), "Le relancer au pied, il hésite encore sous pression.\nLui faire travailler la touche avec " + prenom_nom + ".")
	await noter(str(effectif[1].id), "Capitaine naturel. Prolonger avant Noël, il en parle aux autres.")
	await noter(str(effectif[2].id), "Inquiet pour son contrat. Ne pas le laisser filer sans une offre.")
	await noter(autre, "À suivre pour l’été.")
	await noter("career", "Monter en deux saisons. Bâtir autour des jeunes du centre, garder %s coûte que coûte.\nSaison 1 : finir dans les six premiers sans dépasser la masse salariale.\nÉté 2027 : un ouvreur de métier (piste : %s), un 2e ligne puissant." % [famille, autre_nom])

	popup = load("res://ui/coach_notes_view.gd").open(app, "career")
	await settle(20)
	check(popup.visible and popup.size.x <= taille.x and popup.size.y <= taille.y, "Carnet dans l’écran : %s" % popup.size)
	check(cibles().size() == 5 and cibles()[0] == "career", "Cinq notes, l’intention en tête : %s" % [cibles()])
	check((trouve("CoachNoteTotal") as Label).text == "5 / 100", "Compteur de notes")
	var page := trouve("CoachNoteText") as TextEdit
	var reconnus: Array = []
	for spans: Array in (page.syntax_highlighter.spans as Dictionary).values():
		for s: Array in spans: reconnus.append(s[2])
	check(str(effectif[1].id) in reconnus and autre in reconnus, "Noms cités reconnus : %s" % [reconnus])
	var fermer := trouve("CoachNoteClose") as Button
	check(fermer != null and fermer.get_global_rect().end.x <= popup.size.x, "Croix dans la fenêtre")
	var supprimer := trouve("CoachNoteRemove") as Button
	check(supprimer.get_global_rect().end.x <= popup.size.x and supprimer.get_global_rect().end.y <= popup.size.y, "Boutons du bas dans la fenêtre : %s" % supprimer.get_global_rect())
	verifier_place("ouverture")
	await capture("carnet")
	await suivre_la_fenetre()
	page = trouve("CoachNoteText") as TextEdit

	await presser("CoachNoteFilter1")
	check(cibles().size() == 3 and not autre in cibles(), "Filtre Mon club : %s" % [cibles()])
	await presser("CoachNoteFilter2")
	check(cibles() == [autre], "Filtre Ailleurs : %s" % [cibles()])
	await presser("CoachNoteFilter0")
	var cherche := trouve("CoachNoteSearch") as LineEdit
	cherche.text = "Prolonger"
	cherche.text_changed.emit(cherche.text)
	await settle()
	check(cibles() == [str(effectif[1].id)], "Recherche dans le texte : %s" % [cibles()])
	cherche.text = ""
	cherche.text_changed.emit("")
	await settle()

	await presser("CoachNoteAdd")
	check(cibles().size() > 5, "« + Joueur » liste l’effectif")
	var neuf := str(effectif[5].id)
	for b: Button in lignes():
		if str(b.get_meta("target")) == neuf:
			b.pressed.emit()
			break
	await settle()
	check(popup._target == neuf and page.text.is_empty(), "Page neuve du joueur choisi")
	page.text = "À revoir après la reprise."
	page.text_changed.emit()
	check((trouve("CoachNoteDirty") as Control).visible, "Pastille « modifiée »")
	await capture("carnet-brouillon")
	for b: Button in lignes():
		if str(b.get_meta("target")) == "career":
			b.pressed.emit()
			break
	await settle()
	check(popup._target == neuf and page.text == "À revoir après la reprise.", "Le brouillon n’est pas perdu")
	await presser("CoachNoteClose")
	check(ouvert() and page.text == "À revoir après la reprise.", "La croix garde le brouillon")
	await echap(popup)
	check(ouvert() and page.text == "À revoir après la reprise.", "Échap garde le brouillon")
	check((trouve("CoachNoteStatus") as Label).text.begins_with("Enregistre ou annule"), "Le carnet dit pourquoi il reste ouvert")
	await capture("carnet-retenu")
	cherche.grab_focus()
	cherche.text = "abc"
	cherche.text_changed.emit("abc")
	await echap(popup)
	check(ouvert() and cherche.text.is_empty(), "Échap dans la recherche vide la recherche seulement")
	var entree := InputEventKey.new()
	entree.keycode = KEY_ENTER
	entree.ctrl_pressed = true
	entree.pressed = true
	page.gui_input.emit(entree)
	await wait_worker()
	check(app.model.clubLife.coachNotebook.entries.any(func(e: Dictionary): return e.target == neuf), "Ctrl + Entrée enregistre")
	check(cibles().size() == 6, "La note neuve rejoint la liste")

	await presser("CoachNoteRemove")
	await settle(10)
	var confirmation := popup.get_node_or_null("CoachNoteDeleteConfirm") as ConfirmationDialog
	if confirmation != null:
		var milieu := Vector2(confirmation.position) + Vector2(confirmation.size) / 2.0
		check(milieu.distance_to(root.get_visible_rect().size / 2.0) < 60.0, "Confirmation au milieu de l’écran : %s" % milieu)
	check(confirmation != null and confirmation.get_cancel_button().text == "Annuler" and confirmation.get_ok_button().text == "Supprimer", "Confirmation en français")
	await capture("carnet-supprimer")
	if confirmation != null: confirmation.get_cancel_button().pressed.emit()
	await settle()
	check(cibles().size() == 6, "Annuler garde la note")

	await presser("CoachNoteClose")
	check(app.get_node_or_null("CoachNotebook") == null and app.get_node_or_null("CoachNoteVeil") == null, "La croix ferme le carnet et son voile")
	popup = load("res://ui/coach_notes_view.gd").open(app, "career")
	await settle(20)
	await cliquer(Vector2(8, 8))
	await taper(KEY_ESCAPE)
	await settle(10)
	check(app.get_node_or_null("CoachNotebook") == null and app.get_node_or_null("CoachNoteVeil") == null, "Sans brouillon, Échap ferme le carnet")
	await lignes_lisibles()
	print("CARNET ECRAN %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(1 if not failures.is_empty() else 0)
