extends SceneTree
## Récap de la saison passée filmé dans le VRAI jeu : importe une carrière arrêtée en fin de saison
## (tools/ecrans-filmes/preparer-fin-saison.cjs), clique « Continuer » de la barre (vrai bouton ImmersiveContinue),
## capture les 7 écrans du récap (Suivant entre chacun) puis la confirmation « Commencer la saison suivante ? »,
## à chaque taille demandée. Rien n'est modifié dans le jeu. CD_GODOT_DATA_DIR (profil jetable) obligatoire.
##
##   godot --path native/godot --audio-driver Dummy --script tools/ecrans-filmes/recap-saison.gd -- \
##     --sortie <dossier> --export <carriere.json> --prefixe club40 [--tailles 2560x1440,1920x1080]

var app: Control
var sortie := ""
var prefixe := "recap"
var notes: Array = []

func echouer(message: String, code := 2) -> void:
	printerr("RECAP_ECHEC ", message)
	if app != null:
		app.closing = true
		app.bridge.stop()
	quit(code)

func _initialize() -> void:
	run.call_deferred()

func stabiliser(n := 10) -> void:
	await create_timer(0.3).timeout
	for k in n: await process_frame
	var limite := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame

func fermer_aide() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func appliquer_taille(t: Vector2i) -> Array:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = t
	DisplayServer.window_set_size(t)
	await stabiliser()
	var r := Vector2i(root.get_texture().get_size())
	return [r.x, r.y]

func photo(nom: String) -> void:
	fermer_aide()
	await stabiliser(6)
	var precedente: Image = null
	var image: Image = null
	for essai in 8:
		await RenderingServer.frame_post_draw
		image = root.get_texture().get_image()
		if precedente != null and image.get_data() == precedente.get_data(): break
		precedente = image
		await create_timer(0.3).timeout
	var chemin := sortie.path_join(nom + ".png")
	var ok := image.save_png(chemin) == OK
	notes.append({"fichier": nom + ".png", "ok": ok, "taille": [image.get_width(), image.get_height()]})
	print("RECAP_PHOTO ", nom, " ", ok, " ", image.get_width(), "x", image.get_height())

func vue() -> Control:
	var d: Node = app.contextual_director
	if d == null or not d.recap_ouvert(): return null
	return d.get("view") if d.get("view") != null else null

## Petites fenêtres au clic : le nom d'un joueur (écran Joueurs, écran Le club) et la liste complète des contrats (« +N »).
func fenetres(v: Control, suf: String) -> void:
	var cles: Array = v.etapes.map(func(e: Dictionary) -> String: return e.cle)
	var plan := [["jou", "RecapJoueurNom_", "fenetre-joueur"], ["con", "RecapContratNom_", "fenetre-contrat"], ["con", "RecapContratsPlus", "liste-contrats"]]
	for etape: Array in plan:
		var idx := cles.find(etape[0])
		if idx < 0: continue
		v.aller(idx)
		await stabiliser()
		var cibles := v.find_children(str(etape[1]) + "*", "BaseButton", true, false)
		if cibles.is_empty():
			print("RECAP_FENETRE_ABSENTE ", etape[2])
			continue
		(cibles[0] as BaseButton).pressed.emit()
		await stabiliser()
		await photo("%s-%s-%s" % [prefixe, etape[2], suf])
		v.fermer_fenetre()
		await stabiliser()
	v.aller(cles.size() - 1)
	await stabiliser()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var export_chemin := ""
	var tailles: Array = [Vector2i(2560, 1440), Vector2i(1920, 1080)]
	var i := 0
	while i + 1 < args.size():
		match args[i]:
			"--sortie": sortie = args[i + 1]
			"--export": export_chemin = args[i + 1]
			"--prefixe": prefixe = args[i + 1]
			"--tailles":
				tailles = []
				for t in args[i + 1].split(","):
					var p := t.split("x")
					tailles.append(Vector2i(int(p[0]), int(p[1])))
		i += 2
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or not OS.get_environment("CD_GODOT_DATA_DIR").is_absolute_path():
		echouer("CD_GODOT_DATA_DIR (profil jetable) obligatoire.")
		return
	if sortie.is_empty() or not FileAccess.file_exists(export_chemin):
		echouer("--sortie et --export valides requis.")
		return
	DirAccess.make_dir_recursive_absolute(sortie)
	for bus in AudioServer.bus_count: AudioServer.set_bus_mute(bus, true)
	var data := OS.get_environment("CD_GODOT_DATA_DIR").replace("\\", "/").trim_suffix("/")
	if data.get_file() != "PrototypeGodot": data = data.path_join("PrototypeGodot")
	DirAccess.make_dir_recursive_absolute(data)
	var reglages := FileAccess.open(data.path_join("interface.json"), FileAccess.WRITE)
	reglages.store_string(JSON.stringify({"version": 1, "volume": 0, "reduced_motion": false, "quality": "balanced", "camera": "tv"}))
	reglages.close()
	Engine.max_fps = 30
	app = load("res://main.tscn").instantiate()
	app.closing = true
	root.add_child(app)
	for s: Signal in [root.size_changed, root.focus_entered]:
		if s.is_connected(app._keep_filled_display): s.disconnect(app._keep_filled_display)
	await process_frame
	app.closing = false
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	if not app._command("import", {"text": FileAccess.get_file_as_string(export_chemin)}):
		echouer("Import refusé : " + str(app.last_error))
		return
	limite = Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	if not app._has_career():
		echouer("Pas de carrière après import : " + str(app.last_error))
		return
	await stabiliser()
	var meta: Dictionary = app.model.get("meta", {})
	print("RECAP_ETAT phase=", meta.get("phase"), " canAdvance=", meta.get("canAdvanceSeason"), " recap=", app.model.get("seasonRecap") is Dictionary, " club=", app.model.get("club", {}).get("name"))
	if app.model.get("seasonRecap") is Dictionary:
		var f := FileAccess.open(sortie.path_join(prefixe + "-recap-modele.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(app.model.seasonRecap, " "))
		f.close()
	for taille: Vector2i in tailles:
		var obtenue: Array = await appliquer_taille(taille)
		var suf := str(taille.x)
		print("RECAP_TAILLE ", taille, " rendu=", obtenue)
		# Si un récap est déjà ouvert d'une taille précédente, on revient à la page 1 ; sinon clic réel sur « Continuer ».
		var d: Node = app.contextual_director
		if not d.recap_ouvert():
			app._navigate("Bureau")
			await stabiliser()
			var bouton: Node = app.find_child("ImmersiveContinue", true, false)
			if bouton == null or not (bouton is BaseButton):
				echouer("Bouton Continuer introuvable.")
				return
			print("RECAP_CONTINUER texte=", (bouton as Button).text, " desactive=", (bouton as Button).disabled)
			(bouton as BaseButton).pressed.emit()
			await stabiliser(20)
		if not d.recap_ouvert():
			echouer("Le récap ne s'est pas ouvert après Continuer.")
			return
		var v: Control = d.get("view")
		v.aller(0)
		await stabiliser()
		var n: int = v.etapes.size()
		print("RECAP_ECRANS ", n)
		for k in n:
			await photo("%s-ecran%d-%s" % [prefixe, k + 1, suf])
			if k < n - 1:
				var s: Node = v.find_child("RecapSuivant", true, false)
				(s as BaseButton).pressed.emit()
				await stabiliser()
		await fenetres(v, suf)
		# Dernier écran : « Nouvelle saison → » ouvre la confirmation de la coque.
		var dernier: Node = v.find_child("RecapSuivant", true, false)
		(dernier as BaseButton).pressed.emit()
		await stabiliser(20)
		await photo("%s-confirmation-%s" % [prefixe, suf])
		# Annule la confirmation (le récap reste ouvert) pour la taille suivante.
		var confirmations := app.get_children().filter(func(c: Node) -> bool: return c is AcceptDialog and (c as Window).visible)
		for c: Node in confirmations:
			(c as Window).hide()
			var cancel: Button = (c as ConfirmationDialog).get_cancel_button() if c is ConfirmationDialog else null
			if cancel != null: cancel.pressed.emit()
		await stabiliser()
	var rapport := FileAccess.open(sortie.path_join(prefixe + "-rapport.json"), FileAccess.WRITE)
	rapport.store_string(JSON.stringify(notes, " "))
	rapport.close()
	app.closing = true
	app.bridge.stop()
	for k in 10: await process_frame
	quit(0)
