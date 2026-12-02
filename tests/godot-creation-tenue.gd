extends SceneTree
## Création de carrière, PREMIÈRE carrière (aucune carrière ouverte, « Défis de départ » visibles), 1280 × 720, Monde :
## - étape 1 : pour chaque club de chaque division (et chaque défi de départ choisi), la ligne des défis tient sur un rang,
##   le panneau du club ne défile pas, le médaillon et la bulle de Gabi sont entiers ;
## - étape 2 : pour un club de chaque division et les 3 départs, la page ne défile pas, aucun championnat n'est coupé
##   ni caché sous la barre d'actions.
## Imprime une ligne CREATION_TENUE {checks, failures}. Captures (rendu graphique) : CD_CREATION_TENUE_CAPTURES=<dossier>
## (avec CD_CREATION_TENUE_TAILLE=1920x1080 ou 2560x1440 pour une autre taille ; une division seulement en captures).
const Entry = preload("res://ui/entry_screens.gd")
const Defis = preload("res://ui/creation_options/defis.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_CREATION_TENUE_CAPTURES")
var taille := Vector2i(1280, 720)

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.2).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	var calm := 0
	while calm < 12 and Time.get_ticks_msec() < until:
		calm = 0 if app.waiting or not app.queued_action.is_empty() else calm + 1
		await process_frame
	app.timer.stop()
	await settle()

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

func press(name: String) -> bool:
	var button := node(name) as BaseButton
	if button == null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	await settle()
	await wait_engine()
	return true

func shot(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	await settle(10)
	check(root.get_texture().get_image().save_png(capture_dir.path_join("%s-%d.png" % [name, taille.x])) == OK, "Capture " + name)

func names(pattern: String) -> Array:
	if not is_instance_valid(app.root_content): return []
	return app.root_content.find_children(pattern, "Button", true, false).filter(func(b: Node) -> bool: return (b as Control).is_visible_in_tree()).map(func(b: Node) -> String: return str(b.name))

func page_fixe(contexte: String) -> void:
	check(app.entry_scroll == null or not (app.entry_scroll as ScrollContainer).get_v_scroll_bar().visible, "La page ne défile pas · " + contexte)

func sans_defilement(scroll: ScrollContainer, contexte: String) -> void:
	if scroll == null or scroll.get_child_count() == 0:
		check(false, "Zone absente · " + contexte)
		return
	var interieur := scroll.get_child(0) as Control
	var contenu := interieur.get_combined_minimum_size().y
	# Détail utile en cas d'échec : hauteur de chaque colonne (étape 2) ou de chaque élément.
	var parts: Array = []
	var niveau: Node = interieur.get_child(0) if interieur.get_child_count() == 1 else interieur
	for enfant: Node in niveau.get_children():
		if not (enfant is Control and (enfant as Control).visible): continue
		var blocs: Array = []
		if enfant is VBoxContainer:
			for bloc: Node in enfant.get_children():
				if bloc is Control and (bloc as Control).visible: blocs.append("%s %d" % [bloc.name, roundi((bloc as Control).get_combined_minimum_size().y)])
		parts.append("%d [%s]" % [roundi((enfant as Control).get_combined_minimum_size().y), " ".join(blocs)])
	check(contenu <= scroll.size.y + 1.0, "Sans défilement (%d px pour %d ; %s) · %s" % [roundi(contenu), roundi(scroll.size.y), ", ".join(parts), contexte])

func dedans(cadre: Control, element: Control, quoi: String, contexte: String) -> void:
	if element == null or not element.is_visible_in_tree():
		check(false, "%s absent · %s" % [quoi, contexte])
		return
	check(cadre.get_global_rect().grow(1).encloses(element.get_global_rect()), "%s entier · %s" % [quoi, contexte])

func etape1(contexte: String) -> void:
	page_fixe(contexte)
	var defis := node("CreationDefis") as Container
	check(defis != null, "Défis de départ visibles (première carrière) · " + contexte)
	if defis != null:
		# Un seul rang : la ligne n'est pas plus haute que son plus haut lien.
		var haut := 0.0
		for enfant: Control in defis.get_children():
			if enfant.visible: haut = maxf(haut, enfant.get_combined_minimum_size().y)
		check(defis.size.y <= haut + 1.0, "Défis de départ sur un seul rang (%d px pour %d) · %s" % [roundi(defis.size.y), roundi(haut), contexte])
		for enfant: Control in defis.get_children():
			if enfant.visible: check(defis.get_global_rect().grow(1).encloses(enfant.get_global_rect()) and root.get_visible_rect().grow(1).encloses(enfant.get_global_rect()), "Défi « %s » entier · %s" % [str(enfant.get("text") if enfant.get("text") != null else enfant.name).left(30), contexte])
	var plus := node("CreationDossierMore") as ScrollContainer
	sans_defilement(plus, "panneau du club · " + contexte)
	if plus != null:
		dedans(plus, node("CreationGabiPortrait"), "Médaillon de Gabi", contexte)
		dedans(plus, node("CreationGabiAdviceTextBubble"), "Bulle de Gabi", contexte)
	var suite := node("CreationNext")
	check(suite != null and root.get_visible_rect().grow(1).encloses(suite.get_global_rect()), "« Continuer » dans la fenêtre · " + contexte)

func etape2(contexte: String) -> void:
	page_fixe(contexte)
	var scroll := node("CreationCareerOptionsScroll") as ScrollContainer
	sans_defilement(scroll, contexte)
	if scroll == null: return
	var cartes: Array = app.root_content.find_children("CreationLeagueCard_*", "Button", true, false)
	check(not cartes.is_empty(), "Championnats suivis présents · " + contexte)
	for carte: Control in cartes: dedans(scroll, carte, "Championnat " + str(carte.name).trim_prefix("CreationLeagueCard_"), contexte)
	# Pastilles de choix : la coche n'est portée que par le choix actif (jamais la couleur seule, jamais deux coches).
	for groupe: String in ["CreationStart_*", "CreationQualites_*"]:
		var choix: Array = app.root_content.find_children(groupe, "Button", true, false)
		var coches := choix.filter(func(b: Button) -> bool: return bool(b.get_meta("coche", false)) and b.icon != null)
		var actifs := choix.filter(func(b: Button) -> bool: return b.button_pressed)
		check(actifs.size() == 1 and coches == actifs, "Une seule coche, sur le choix actif · %s · %s" % [groupe, contexte])
	var pied := node("CreationOptionsFoot")
	if pied != null and not cartes.is_empty():
		var bas := (cartes[-1] as Control).get_global_rect().end.y
		check(bas <= pied.get_global_rect().position.y + 1.0, "Dernier championnat au-dessus des actions · " + contexte)

func run() -> void:
	var demande := OS.get_environment("CD_CREATION_TENUE_TAILLE")
	if "x" in demande: taille = Vector2i(int(demande.get_slice("x", 0)), int(demande.get_slice("x", 1)))
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(), "Application et catalogue réels prêts")
	Entry.begin_creation(app)
	await settle()
	await wait_engine()
	# Les défis viennent du moteur : on attend qu'il réponde.
	until = Time.get_ticks_msec() + 60000
	while Defis.liste(app).is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	app._render()
	await wait_engine()
	var rapide := not capture_dir.is_empty()
	var divisions := 0
	var clubs := 0
	for pays: String in names("CreationCountry_*"):
		await press(pays)
		for division: String in names("CreationDivision_*"):
			if not (node(division) as Button).button_pressed: await press(division)
			divisions += 1
			var cartes := names("CreationClub*").filter(func(n: String) -> bool: return n.trim_prefix("CreationClub").is_valid_int())
			for i in cartes.size():
				if not await press(cartes[i]): continue
				clubs += 1
				etape1("%s · %s" % [division.trim_prefix("CreationDivision_"), cartes[i]])
				if rapide: break
			if cartes.is_empty(): continue
			if rapide: await shot("etape1-club")
			if await press("CreationNext"):
				for depart: String in ["premiers-clubs", "club", "veille"]:
					app.management_ui["creation_start"] = depart
					app._render(false)
					await settle()
					await wait_engine()
					etape2("%s · départ %s" % [division.trim_prefix("CreationDivision_"), depart])
					if rapide: await shot("etape2-" + depart)
				if rapide and await press("CreationQualites_fourchette"):
					etape2("qualités en fourchette")
					await shot("etape2-fourchette")
				app.management_ui[Entry.CREATION_STEP] = "club"
				app._render()
				await wait_engine()
			if rapide: break
		if rapide: break
	# Chaque défi de départ choisi (le défi retenu propose ses autres clubs à la suite).
	for defi: String in names("CreationDefi_*"):
		if not defi.begins_with("CreationDefi_") or defi.begins_with("CreationDefiAutre_"): continue
		if await press(defi):
			etape1("défi " + defi.trim_prefix("CreationDefi_"))
			if rapide:
				await shot("etape1-defi")
				break
	# Recherche sans résultat.
	if rapide:
		var champ := node("CreationSearch") as LineEdit
		if champ != null:
			champ.text = "zzzz"
			champ.text_changed.emit("zzzz")
			await settle()
			await shot("etape1-recherche-vide")
	check(rapide or (divisions >= 2 and clubs >= divisions), "Parcours complet (%d divisions, %d clubs)" % [divisions, clubs])
	print("CREATION_TENUE ", JSON.stringify({"checks": checks, "failures": failures, "divisions": divisions, "clubs": clubs}))
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
